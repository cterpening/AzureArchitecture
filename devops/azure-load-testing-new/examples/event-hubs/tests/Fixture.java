import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.TimeUnit;

/** Runs the actual JMX and packaged plugin against loopback identity and ingestion endpoints. */
public class Fixture {
    public static void main(String[] args) throws Exception {
        Path jmeter = Path.of(args[0]).toAbsolutePath();
        Path bundle = Path.of("target/azure-load-test").toAbsolutePath();
        Path jar = bundle.resolve("event-hubs-sampler.jar");
        Path results = Files.createTempDirectory("eventhub-jmeter-");
        List<String> payloads = new ArrayList<>();
        List<String> identityRequests = new ArrayList<>();
        HttpServer receiver = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        receiver.createContext("/identity", exchange -> {
            String query = URLDecoder.decode(exchange.getRequestURI().getQuery(), StandardCharsets.UTF_8);
            if (!"fixture-header".equals(exchange.getRequestHeaders().getFirst("X-IDENTITY-HEADER")) ||
                    !query.contains("resource=https://eventhubs.azure.net")) {
                reply(exchange, 403, "{}");
                return;
            }
            identityRequests.add(query);
            reply(exchange, 200, "{\"access_token\":\"local-fixture-token\",\"token_type\":\"Bearer\"," +
                    "\"resource\":\"https://eventhubs.azure.net\",\"expires_in\":3600,\"expires_on\":" +
                    (Instant.now().getEpochSecond() + 3600) + "}");
        });
        receiver.createContext("/telemetry/messages", exchange -> {
            if (!"POST".equals(exchange.getRequestMethod()) || !"Bearer local-fixture-token".equals(
                    exchange.getRequestHeaders().getFirst("Authorization"))) {
                reply(exchange, 403, "{}");
                return;
            }
            payloads.add(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            reply(exchange, payloads.size() == 3 ? 503 : 201, "{}");
        });
        receiver.start();
        try {
            int port = receiver.getAddress().getPort();
            Path jtl = results.resolve("events.csv");
            Path log = results.resolve("jmeter.log");
            ProcessBuilder command = new ProcessBuilder("java", "-jar", jmeter.resolve("bin/ApacheJMeter.jar").toString(),
                    "-n", "-d", jmeter.toString(), "-t", bundle.resolve("device-events.jmx").toString(), "-j", log.toString(),
                    "-l", jtl.toString(), "-Juser.classpath=" + jar, "-Jeventhub.fixture.port=" + port);
            command.environment().put("IDENTITY_ENDPOINT", "http://127.0.0.1:" + port + "/identity");
            command.environment().put("IDENTITY_HEADER", "fixture-header");
            command.environment().put("EVENTHUB_NAME", "telemetry");
            command.environment().put("EVENTHUB_NAMESPACE", "fixture-namespace");
            Process process = command.inheritIO().start();
            if (!process.waitFor(2, TimeUnit.MINUTES)) {
                process.destroyForcibly();
                throw new AssertionError("Timed out waiting for JMeter. See " + log);
            }
            int exit = process.exitValue();
            List<String> rows = Files.readAllLines(jtl);
            List<String> expected = List.of(
                    "{\"deviceId\":\"device-1\",\"sequence\":1,\"temperatureC\":22}",
                    "{\"deviceId\":\"device-1\",\"sequence\":2,\"temperatureC\":23}",
                    "{\"deviceId\":\"device-1\",\"sequence\":3,\"temperatureC\":24}");
            if (exit != 0 || identityRequests.isEmpty() || !payloads.equals(expected) || rows.size() != 4) {
                throw new AssertionError("Unexpected fixture result: " + rows + " body count=" + payloads.size() +
                        ". See " + log);
            }
            List<String> columns = List.of(rows.get(0).split(","));
            for (int index = 1; index <= 3; index++) {
                String[] row = rows.get(index).split(",", -1);
                if (!row[columns.indexOf("responseCode")].equals(index == 3 ? "503" : "201") ||
                        !row[columns.indexOf("success")].equals(index == 3 ? "false" : "true")) {
                    throw new AssertionError("Unexpected JMeter result: " + rows.get(index));
                }
            }
            Files.delete(jtl);
            Files.delete(log);
            Files.delete(results);
            System.out.println("Three Event Hubs requests received. Managed identity audience, payload sequence, two successes and one failure verified.");
        } finally {
            receiver.stop(0);
        }
    }

    private static void reply(HttpExchange exchange, int status, String body) throws IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/json");
        exchange.sendResponseHeaders(status, bytes.length);
        try (var output = exchange.getResponseBody()) {
            output.write(bytes);
        }
    }
}
