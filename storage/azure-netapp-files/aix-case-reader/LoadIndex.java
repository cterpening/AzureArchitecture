import java.io.BufferedReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.sql.*;
import java.util.LinkedHashMap;
import java.util.Map;

/** Load a verified source index once in a fresh target database. Existing rows must match exactly. */
public final class LoadIndex {
    static void load(Path receipt, Connection db) throws Exception {
        Map<String, String> wanted = new LinkedHashMap<>();
        String marker;
        try (BufferedReader reader = Files.newBufferedReader(receipt, StandardCharsets.UTF_8)) {
            String header = reader.readLine();
            if (header == null || !header.startsWith("snapshot\t")) throw new IllegalArgumentException("Missing marker");
            marker = CaseReader.identifier(header.substring(9));
            String line;
            while ((line = reader.readLine()) != null) {
                String[] fields = line.split("\t", -1);
                if (fields.length != 5 || !fields[2].matches("[a-zA-Z0-9_./-]{1,240}") ||
                    !fields[3].matches("[0-9]+") || !fields[4].matches("[a-f0-9]{64}"))
                    throw new IllegalArgumentException("Malformed receipt");
                String key = CaseReader.identifier(fields[0]) + "\t" + CaseReader.identifier(fields[1]);
                Path relative = Paths.get(fields[2]);
                if (relative.isAbsolute() || !relative.normalize().toString().equals(fields[2]) ||
                    relative.startsWith("..") || wanted.put(key, fields[2]) != null)
                    throw new IllegalArgumentException("Invalid or duplicate document");
            }
        }
        if (wanted.isEmpty()) throw new IllegalArgumentException("Empty receipt");
        db.setTransactionIsolation(Connection.TRANSACTION_SERIALIZABLE);
        db.setAutoCommit(false);
        try (Statement query = db.createStatement()) {
            boolean alreadyLoaded;
            try (ResultSet rows = query.executeQuery("SELECT SNAPSHOT_ID FROM MIGRATION_MARKER")) {
                alreadyLoaded = rows.next();
                if (alreadyLoaded && (!marker.equals(rows.getString(1)) || rows.next()))
                    throw new IllegalStateException("Target marker differs");
            }
            Map<String, String> existing = new LinkedHashMap<>();
            try (ResultSet rows = query.executeQuery("SELECT CASE_ID, DOC_ID, FILE_PATH FROM CASE_DOCUMENT")) {
                while (rows.next()) existing.put(rows.getString(1) + "\t" + rows.getString(2), rows.getString(3));
            }
            if (alreadyLoaded) {
                if (!wanted.equals(existing)) throw new IllegalStateException("Target links differ");
            } else {
                if (!existing.isEmpty()) throw new IllegalStateException("Target has unmarked links");
                try (PreparedStatement insert = db.prepareStatement("INSERT INTO CASE_DOCUMENT (CASE_ID,DOC_ID,FILE_PATH) VALUES (?,?,?)")) {
                    for (Map.Entry<String, String> item : wanted.entrySet()) {
                        String[] ids = item.getKey().split("\t");
                        insert.setString(1, ids[0]);
                        insert.setString(2, ids[1]);
                        insert.setString(3, item.getValue());
                        insert.executeUpdate();
                    }
                }
                try (PreparedStatement set = db.prepareStatement("INSERT INTO MIGRATION_MARKER (SNAPSHOT_ID) VALUES (?)")) {
                    set.setString(1, marker);
                    set.executeUpdate();
                }
            }
            db.commit();
        } catch (Exception e) {
            db.rollback();
            throw e;
        }
    }

    public static void main(String[] args) throws Exception {
        if (args.length != 1) throw new IllegalArgumentException("LoadIndex SOURCE_RECEIPT");
        try (Connection db = CaseReader.connect()) {
            load(Paths.get(args[0]), db);
        }
    }
}
