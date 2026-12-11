package sample;

import com.azure.core.credential.TokenRequestContext;
import com.azure.identity.WorkloadIdentityCredentialBuilder;
import java.io.*;
import java.nio.charset.Charset;
import java.nio.file.*;
import java.security.*;
import java.sql.*;
import java.util.*;

public final class Pricing {
    static final Charset EBCDIC = Charset.forName("Cp037");
    static final Path INPUT = Path.of("/input");

    static String text(byte[] record, int start, int length) {
        String value = new String(record, start, length, EBCDIC);
        if (!value.matches("[A-Z0-9]+")) throw new IllegalArgumentException("Invalid source identifier");
        return value;
    }

    static int packed(byte[] bytes, int start, int count) {
        int value = 0;
        for (int pos = start; pos < start + count; pos++) {
            int high = (bytes[pos] & 255) >>> 4;
            int low = bytes[pos] & 15;
            if (high > 9) throw new IllegalArgumentException("Invalid packed digit");
            value = value * 10 + high;
            if (pos == start + count - 1) {
                if (low == 13) return -value;
                if (low == 12 || low == 15) return value;
                throw new IllegalArgumentException("Invalid packed sign");
            }
            if (low > 9) throw new IllegalArgumentException("Invalid packed digit");
            value = value * 10 + low;
        }
        throw new IllegalArgumentException("Empty packed field");
    }

    static byte[] next(InputStream file, int size) throws IOException {
        byte[] record = file.readNBytes(size);
        if (record.length != 0 && record.length != size) throw new EOFException("Truncated fixed record");
        return record;
    }

    static Map<String,String> customers(Connection sql) throws Exception {
        Map<String,String> tiers = new HashMap<>();
        try (InputStream file = Files.newInputStream(INPUT.resolve("customers.ebc"));
             PreparedStatement lookup = sql.prepareStatement("SELECT tier FROM dbo.RefactorCustomer WHERE account_id=?");
             PreparedStatement insert = sql.prepareStatement("INSERT INTO dbo.RefactorCustomer(account_id,tier) VALUES (?,?)")) {
            for (byte[] row; (row = next(file,7)).length > 0;) {
                String id = text(row,0,6);
                String tier = text(row,6,1);
                if (!Set.of("R","W").contains(tier) || tiers.putIfAbsent(id,tier) != null || tiers.size() > 100)
                    throw new IllegalArgumentException("Invalid, duplicate or oversized source customer master");
                lookup.setString(1,id);
                try (ResultSet result = lookup.executeQuery()) {
                    if (result.next()) {
                        if (!tier.equals(result.getString(1))) throw new IllegalArgumentException("Customer master changed");
                        continue;
                    }
                }
                insert.setString(1,id);
                insert.setString(2,tier);
                insert.executeUpdate();
            }
        }
        return tiers;
    }

    record Price(String id, String account, int gross, int freight, String hash, String status, int discount, int net) {
        static Price from(byte[] row, Map<String,String> tiers) throws GeneralSecurityException {
            String account = text(row,8,6);
            String tier = tiers.get(account);
            int gross = packed(row,14,4);
            int freight = packed(row,18,3);
            String status = tier == null ? "UNKNOWN" : freight < 0 ? "FREIGHT" : "POSTED";
            int absolute = Math.abs(gross);
            int rate = "W".equals(tier) ? 750 : absolute >= 10000 ? 250 : 0;
            int discount = status.equals("POSTED") ? (int)((absolute * (long)rate + 5000) / 10000) : 0;
            int net = status.equals("POSTED") ? (gross < 0 ? -1 : 1) * (absolute - discount + freight) : 0;
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            digest.update(row);
            digest.update((byte)(tier == null ? 0 : tier.charAt(0)));
            return new Price(text(row,0,8),account,gross,freight,HexFormat.of().formatHex(digest.digest()),status,discount,net);
        }
    }

    static void post(Connection sql) throws Exception {
        sql.setAutoCommit(false);
        try {
            Map<String,String> tiers = customers(sql);
            try (InputStream orders = Files.newInputStream(INPUT.resolve("orders.ebc"));
                 PreparedStatement lookup = sql.prepareStatement("SELECT source_hash FROM dbo.RefactorPrice WHERE tx_id=?");
                 PreparedStatement insert = sql.prepareStatement(
                     "INSERT INTO dbo.RefactorPrice(tx_id,account_id,gross_cents,freight_cents,source_hash,status,discount_cents,net_cents) VALUES (?,?,?,?,?,?,?,?)")) {
                for (byte[] row; (row = next(orders,21)).length > 0;) {
                    Price p = Price.from(row,tiers);
                    lookup.setString(1,p.id);
                    try (ResultSet result = lookup.executeQuery()) {
                        if (result.next()) {
                            if (!p.hash.equals(result.getString(1)))
                                throw new IllegalArgumentException("Reused transaction ID with changed source: " + p.id);
                            continue;
                        }
                    }
                    insert.setString(1,p.id);
                    insert.setString(2,p.account);
                    insert.setInt(3,p.gross);
                    insert.setInt(4,p.freight);
                    insert.setString(5,p.hash);
                    insert.setString(6,p.status);
                    insert.setInt(7,p.discount);
                    insert.setInt(8,p.net);
                    insert.executeUpdate();
                }
            }
            sql.commit();
        } catch (Exception error) {
            sql.rollback();
            throw error;
        }
    }

    public static void main(String[] args) throws Exception {
        String token = new WorkloadIdentityCredentialBuilder().build()
            .getTokenSync(new TokenRequestContext().addScopes("https://database.windows.net/.default")).getToken();
        Properties properties = new Properties();
        properties.setProperty("accessToken",token);
        properties.setProperty("databaseName",System.getenv("SQL_DATABASE"));
        properties.setProperty("encrypt","true");
        properties.setProperty("trustServerCertificate","false");
        try (Connection sql = DriverManager.getConnection("jdbc:sqlserver://" + System.getenv("SQL_HOST") + ":1433",properties)) {
            post(sql);
        }
    }
}
