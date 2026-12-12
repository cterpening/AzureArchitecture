package sample;

import com.azure.core.credential.TokenRequestContext;
import com.azure.identity.WorkloadIdentityCredentialBuilder;
import com.azure.servicebus.jms.ServiceBusJmsConnectionFactory;
import jakarta.jms.*;
import org.apache.qpid.jms.JmsConnectionFactory;
import java.sql.*;
import java.util.Properties;
import java.util.UUID;

public final class Worker {
    static String env(String key) {
        String value = System.getenv(key);
        if (value == null || value.isBlank()) throw new IllegalArgumentException("Missing " + key);
        return value;
    }

    static ConnectionFactory broker() {
        if (System.getenv("FIXTURE_AMQP") != null)
            return new JmsConnectionFactory(env("FIXTURE_USER"), env("FIXTURE_PASSWORD"), env("FIXTURE_AMQP"));
        return new ServiceBusJmsConnectionFactory(new WorkloadIdentityCredentialBuilder().build(), env("SERVICE_BUS_HOST"), null);
    }

    static java.sql.Connection sql() throws SQLException {
        Properties props = new Properties();
        if (System.getenv("FIXTURE_USER") != null) {
            props.setProperty("user", env("FIXTURE_USER"));
            props.setProperty("password", env("FIXTURE_PASSWORD"));
        } else {
            String token = new WorkloadIdentityCredentialBuilder().build()
                .getTokenSync(new TokenRequestContext().addScopes("https://database.windows.net/.default")).getToken();
            props.setProperty("accessToken", token);
        }
        return DriverManager.getConnection(env("JDBC_URL"), props);
    }

    record Transfer(UUID id, String debit, String credit, long cents) {
        static Transfer parse(String text) {
            String[] fields = text.split("\\|", -1);
            if (fields.length != 4 || !fields[1].matches("[A-Z][A-Z0-9_]{0,31}") ||
                !fields[2].matches("[A-Z][A-Z0-9_]{0,31}") || fields[1].equals(fields[2]))
                throw new IllegalArgumentException("Invalid transfer accounts.");
            UUID id = UUID.fromString(fields[0]);
            long cents = Long.parseLong(fields[3]);
            if (!id.toString().equalsIgnoreCase(fields[0]) || cents <= 0 || cents > 100_000_000_000L)
                throw new IllegalArgumentException("Invalid transfer identity or amount.");
            return new Transfer(id, fields[1], fields[2], cents);
        }
    }

    static boolean receipt(java.sql.Connection db, Transfer t) throws SQLException {
        try (PreparedStatement s = db.prepareStatement("SELECT debit,credit,cents FROM dbo.BatchReceipt WHERE tx_id=?")) {
            s.setString(1,t.id().toString());
            try (ResultSet rs = s.executeQuery()) {
                if (!rs.next()) return false;
                if (!t.debit().equals(rs.getString(1)) || !t.credit().equals(rs.getString(2)) || rs.getLong(3)!=t.cents())
                    throw new IllegalArgumentException("Transfer ID already names a different payload.");
                return true;
            }
        }
    }

    // Insert the receipt before any monetary changes. The enforced primary key serializes concurrent duplicate writers.
    static boolean post(java.sql.Connection db, Transfer t) throws SQLException {
        db.setAutoCommit(false);
        try {
            if (receipt(db,t)) {
                db.commit();
                return false;
            }
            try (PreparedStatement s = db.prepareStatement("INSERT INTO dbo.BatchReceipt (tx_id,debit,credit,cents) VALUES (?,?,?,?)")) {
                s.setString(1,t.id().toString()); s.setString(2,t.debit()); s.setString(3,t.credit()); s.setLong(4,t.cents());
                s.executeUpdate();
            }
            for (String account : new String[]{t.debit(),t.credit()}) {
                long delta = account.equals(t.debit()) ? -t.cents() : t.cents();
                try (PreparedStatement s = db.prepareStatement("UPDATE dbo.BatchAccount SET cents=cents+? WHERE account_id=? AND cents>=?")) {
                    s.setLong(1,delta); s.setString(2,account); s.setLong(3,Math.max(0L,-delta));
                    if (s.executeUpdate()!=1) throw new IllegalArgumentException("Unknown account or insufficient funds.");
                }
            }
            db.commit();
            return true;
        } catch (SQLException e) {
            db.rollback();
            if ((e.getErrorCode()==2601 || e.getErrorCode()==2627 || "23505".equals(e.getSQLState())) && receipt(db,t)) {
                db.commit();
                return false;
            }
            throw e;
        } catch (RuntimeException e) {
            db.rollback();
            throw e;
        }
    }

    static int run(int limit, Runnable afterFirstCommit) throws Exception {
        if (limit<1 || limit>1000) throw new IllegalArgumentException("Bound the job to 1–1000 messages.");
        int processed=0;
        try (jakarta.jms.Connection conn=broker().createConnection(); Session session=conn.createSession(true,Session.SESSION_TRANSACTED);
             MessageConsumer consumer=session.createConsumer(session.createQueue(env("QUEUE"))); java.sql.Connection db=sql()) {
            conn.start();
            while (processed < limit) {
                Message msg=consumer.receive(3000);
                if (msg==null) break;
                if (!(msg instanceof TextMessage text)) throw new IllegalArgumentException("Expected JMS TextMessage.");
                Transfer transfer=Transfer.parse(text.getText());
                boolean applied=post(db,transfer);
                if (processed==0 && afterFirstCommit!=null) afterFirstCommit.run();
                session.commit();
                System.out.printf("settled tx=%s applied=%s redelivered=%s%n",transfer.id(),applied,msg.getJMSRedelivered());
                processed++;
            }
        }
        return processed;
    }

    public static void main(String[] args) throws Exception {
        System.out.println("settled-count=" + run(Integer.parseInt(env("MAX_MESSAGES")),null));
    }
}
