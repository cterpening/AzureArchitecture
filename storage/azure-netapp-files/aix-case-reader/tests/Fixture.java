import java.sql.*;
import java.nio.file.*;

public final class Fixture {
    public static void main(String[] args) throws Exception {
        try (Connection db = CaseReader.connect(); Statement sql = db.createStatement()) {
            if ("schema".equals(args[0])) {
                // The disposable TDS server uses PostgreSQL's corresponding MVCC isolation levels.
                sql.execute("EXECUTE sp_babelfish_configure 'isolation_level_repeatable_read', 'pg_isolation', 'server'");
                sql.execute("EXECUTE sp_babelfish_configure 'isolation_level_serializable', 'pg_isolation', 'server'");
                String ddl = new String(Files.readAllBytes(Paths.get("/app/schema.sql")), java.nio.charset.StandardCharsets.UTF_8);
                for (String command : ddl.split(";")) if (!command.trim().isEmpty()) sql.executeUpdate(command);
                return;
            }
            if ("remap".equals(args[0])) {
                sql.executeUpdate("UPDATE CASE_DOCUMENT SET FILE_PATH='files/notice.pdf' WHERE DOC_ID='scan'");
                return;
            }
            sql.executeUpdate("CREATE TABLE MIGRATION_MARKER (SNAPSHOT_ID VARCHAR(80) NOT NULL PRIMARY KEY)");
            sql.executeUpdate("CREATE TABLE CASE_DOCUMENT (CASE_ID VARCHAR(80) NOT NULL, DOC_ID VARCHAR(80) NOT NULL, FILE_PATH VARCHAR(240) NOT NULL, PRIMARY KEY(CASE_ID,DOC_ID))");
            sql.executeUpdate("INSERT INTO MIGRATION_MARKER VALUES ('close-0007')");
            sql.executeUpdate("INSERT INTO CASE_DOCUMENT VALUES ('CASE001','scan','files/scan.png')");
            sql.executeUpdate("INSERT INTO CASE_DOCUMENT VALUES ('CASE001','notice','files/notice.pdf')");
            sql.executeUpdate("INSERT INTO CASE_DOCUMENT VALUES ('CASE002','notice','files/notice.pdf')");
            if ("source".equals(args[0])) CaseReader.main(new String[]{args[1], args[2]});
        }
    }
}
