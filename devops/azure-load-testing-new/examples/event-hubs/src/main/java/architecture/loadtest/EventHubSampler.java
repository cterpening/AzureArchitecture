package architecture.loadtest;

import com.azure.core.credential.AccessToken;
import com.azure.core.credential.TokenRequestContext;
import com.azure.identity.ManagedIdentityCredential;
import com.azure.identity.ManagedIdentityCredentialBuilder;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import org.apache.jmeter.protocol.java.sampler.AbstractJavaSamplerClient;
import org.apache.jmeter.protocol.java.sampler.JavaSamplerContext;
import org.apache.jmeter.samplers.SampleResult;
import org.apache.jmeter.threads.JMeterContextService;

/** One simulated device per JMeter thread, one Event Hubs REST send per sample. */
public final class EventHubSampler extends AbstractJavaSamplerClient {
    private static final Duration TIMEOUT = Duration.ofSeconds(30);
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(TIMEOUT).build();
    private final TokenRequestContext audience = new TokenRequestContext().addScopes("https://eventhubs.azure.net/.default");
    private final ManagedIdentityCredential credential = new ManagedIdentityCredentialBuilder().build();
    private int sequence;

    private URI destination(JavaSamplerContext context) {
        String hub = System.getenv("EVENTHUB_NAME");
        String namespace = System.getenv("EVENTHUB_NAMESPACE");
        if (hub == null || !hub.matches("[A-Za-z0-9][A-Za-z0-9._-]{0,255}") ||
                namespace == null || !namespace.matches("[A-Za-z][A-Za-z0-9-]{4,48}[A-Za-z0-9]")) {
            throw new IllegalArgumentException("Invalid Event Hubs namespace or entity name");
        }
        String port = context.getParameter("fixturePort", "");
        if (!port.isEmpty()) {
            int loopbackPort = Integer.parseInt(port);
            if (loopbackPort < 1 || loopbackPort > 65535) {
                throw new IllegalArgumentException("Invalid loopback port");
            }
            String loopback = "http://127.0.0.1:" + loopbackPort;
            if (!(loopback + "/identity").equals(System.getenv("IDENTITY_ENDPOINT"))) {
                throw new IllegalArgumentException("Loopback mode requires its matching fixture identity endpoint");
            }
            return URI.create(loopback + "/" + hub + "/messages");
        }
        return URI.create("https://" + namespace + ".servicebus.windows.net/" + hub + "/messages");
    }

    @Override
    public SampleResult runTest(JavaSamplerContext context) {
        SampleResult result = new SampleResult();
        result.setSampleLabel("Device event send");
        result.sampleStart();
        try {
            URI endpoint = destination(context);
            int device = JMeterContextService.getContext().getThreadNum() + 1;
            int reading = ++sequence;
            String payload = "{\"deviceId\":\"device-" + device + "\",\"sequence\":" + reading +
                    ",\"temperatureC\":" + (20 + (device + reading) % 6) + "}";
            AccessToken token = credential.getToken(audience).block(TIMEOUT);
            if (token == null) {
                throw new IllegalStateException("No managed identity token");
            }
            if (endpoint.getScheme().equals("http") && !token.getToken().equals("local-fixture-token")) {
                throw new IllegalStateException("Loopback mode only accepts the synthetic fixture token");
            }
            HttpRequest request = HttpRequest.newBuilder(endpoint)
                    .timeout(TIMEOUT)
                    .header("Authorization", "Bearer " + token.getToken())
                    .header("Content-Type", "application/json; charset=utf-8")
                    .POST(HttpRequest.BodyPublishers.ofString(payload, StandardCharsets.UTF_8))
                    .build();
            HttpResponse<Void> response = http.send(request, HttpResponse.BodyHandlers.discarding());
            result.setResponseCode(Integer.toString(response.statusCode()));
            result.setSuccessful(response.statusCode() == 201);
            result.setResponseMessage(result.isSuccessful() ? "Created" : "Event Hubs rejected the event");
            result.setSentBytes(payload.getBytes(StandardCharsets.UTF_8).length);
        } catch (InterruptedException error) {
            Thread.currentThread().interrupt();
            fail(result, "Interrupted");
        } catch (IOException | RuntimeException error) {
            // Record a failed sample without including endpoints, tokens or SDK exception details in artifacts.
            fail(result, error.getClass().getSimpleName());
        } finally {
            result.sampleEnd();
        }
        return result;
    }

    private void fail(SampleResult result, String reason) {
        result.setSuccessful(false);
        result.setResponseCode("CLIENT_ERROR");
        result.setResponseMessage(reason);
    }
}
