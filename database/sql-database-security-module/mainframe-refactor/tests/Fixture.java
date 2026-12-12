package sample;

import java.nio.file.*;
import java.sql.*;

public class Fixture {
    public static void main(String[] args) throws Exception {
        try (Connection sql = DriverManager.getConnection("jdbc:sqlserver://store:1433;databaseName=master;encrypt=false",
                 "pricing", System.getenv("FIXTURE_PASSWORD"))) {
            switch (args[0]) {
                case "schema" -> {
                    try (Statement stmt = sql.createStatement()) {
                        for (String ddl : Files.readString(Path.of("/app/schema.sql")).split(";"))
                            if (!ddl.isBlank()) stmt.execute(ddl);
                    }
                }
                case "post" -> Pricing.post(sql);
                case "report" -> {
                    try (Statement stmt = sql.createStatement();
                         ResultSet r = stmt.executeQuery("SELECT tx_id,status,discount_cents,net_cents FROM dbo.RefactorPrice ORDER BY tx_id")) {
                        while (r.next()) System.out.printf("%s|%s|%d|%d%n",r.getString(1),r.getString(2),r.getInt(3),r.getInt(4));
                    }
                }
                default -> throw new IllegalArgumentException(args[0]);
            }
        }
    }
}
