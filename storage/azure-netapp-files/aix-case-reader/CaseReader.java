import java.io.BufferedInputStream;
import java.io.BufferedWriter;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.security.MessageDigest;
import java.sql.*;
import java.util.Properties;

/** Reconcile private database document links with the bytes a case worker would retrieve. */
public final class CaseReader {
    static Connection connect() throws SQLException {
        String url = System.getenv("CASE_JDBC_URL");
        if (url == null || url.isEmpty()) throw new IllegalArgumentException("Set CASE_JDBC_URL");
        Properties settings = new Properties();
        for (String kind : new String[]{"user", "password"}) {
            String value = System.getenv("CASE_DB_" + kind.toUpperCase(java.util.Locale.ROOT));
            if (value != null) settings.setProperty(kind, value);
        }
        return DriverManager.getConnection(url, settings);
    }

    static String identifier(String value) throws IOException {
        if (value == null || !value.matches("[A-Za-z0-9_-]{1,80}")) throw new IOException("Invalid identifier");
        return value;
    }

    static String describe(Path root, String relative) throws Exception {
        if (relative == null || !relative.matches("[a-zA-Z0-9_./-]{1,240}")) throw new IOException("Invalid document path");
        Path name = Paths.get(relative);
        if (name.isAbsolute() || !name.normalize().toString().equals(relative)) throw new IOException("Invalid relative path");
        Path file = root.resolve(name).toRealPath();
        if (!file.startsWith(root) || !Files.isRegularFile(file)) throw new IOException("Document outside archive");
        MessageDigest sha = MessageDigest.getInstance("SHA-256");
        long length = 0;
        try (InputStream in = new BufferedInputStream(Files.newInputStream(file))) {
            byte[] buffer = new byte[65536];
            int n;
            while ((n = in.read(buffer)) != -1) {
                sha.update(buffer, 0, n);
                length += n;
            }
        }
        StringBuilder digest = new StringBuilder();
        for (byte b : sha.digest()) digest.append(String.format("%02x", b & 255));
        return relative + "\t" + length + "\t" + digest;
    }

    public static void main(String[] args) throws Exception {
        if (args.length != 2) throw new IllegalArgumentException("CaseReader ARCHIVE FRESH_RECEIPT");
        Path root = Paths.get(args[0]).toRealPath();
        Path output = Paths.get(args[1]).toAbsolutePath();
        if (Files.exists(output)) throw new IOException("Receipt already exists");
        Path temp = Files.createTempFile(output.getParent(), "case-", ".pending");
        try {
            try (Connection db = connect(); BufferedWriter receipt = Files.newBufferedWriter(temp, StandardCharsets.UTF_8)) {
                db.setTransactionIsolation(Connection.TRANSACTION_REPEATABLE_READ);
                db.setAutoCommit(false);
                try (Statement query = db.createStatement();
                     ResultSet marker = query.executeQuery("SELECT SNAPSHOT_ID FROM MIGRATION_MARKER")) {
                    if (!marker.next()) throw new IOException("Missing snapshot marker");
                    receipt.write("snapshot\t" + identifier(marker.getString(1)) + "\n");
                    if (marker.next()) throw new IOException("Ambiguous snapshot marker");
                }
                try (Statement query = db.createStatement();
                     ResultSet rows = query.executeQuery("SELECT CASE_ID, DOC_ID, FILE_PATH FROM CASE_DOCUMENT ORDER BY CASE_ID, DOC_ID")) {
                    int count = 0;
                    while (rows.next()) {
                        String client = identifier(rows.getString(1));
                        String document = identifier(rows.getString(2));
                        receipt.write(client + "\t" + document + "\t" + describe(root, rows.getString(3)) + "\n");
                        count++;
                    }
                    if (count == 0) throw new IOException("No documents");
                }
                db.commit();
            }
            Files.move(temp, output);
        } finally {
            Files.deleteIfExists(temp);
        }
    }
}
