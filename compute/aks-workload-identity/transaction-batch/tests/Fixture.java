package sample;

import jakarta.jms.*;
import java.nio.file.*;
import java.sql.*;
import java.util.List;

public class Fixture {
    static String id(int n) { return String.format("00000000-0000-4000-8000-%012d",n); }
    static String msg(int n) { return id(n)+"|CHECKING|SAVINGS|"+(n+2); }
    static void send(List<String> messages) throws Exception {
        try (JMSContext c=Worker.broker().createContext(JMSContext.SESSION_TRANSACTED)) {
            Queue queue=c.createQueue(Worker.env("QUEUE"));
            for (String m:messages) c.createProducer().send(queue,m);
            c.commit();
        }
    }
    static void initialize() throws Exception {
        try (java.sql.Connection db=Worker.sql(); Statement stmt=db.createStatement()) {
            for (String sql:Files.readString(Path.of("/app/schema.sql")).split("(?im)^GO\\s*$"))
                if (!sql.isBlank()) stmt.execute(sql);
            stmt.executeUpdate("INSERT INTO dbo.BatchAccount VALUES ('CHECKING',20000),('SAVINGS',1000)");
        }
        java.util.ArrayList<String> messages=new java.util.ArrayList<>();
        for (int i=1;i<=64;i++) messages.add(msg(i));
        messages.add(msg(17));
        send(messages);
    }
    static long scalar(Statement q,String sql) throws Exception {
        try (ResultSet r=q.executeQuery(sql)) { r.next(); return r.getLong(1); }
    }
    static void verify() throws Exception {
        try (java.sql.Connection db=Worker.sql(); Statement q=db.createStatement()) {
            long count=scalar(q,"SELECT COUNT(*) FROM dbo.BatchReceipt");
            long cents=scalar(q,"SELECT SUM(cents) FROM dbo.BatchReceipt");
            long checking=scalar(q,"SELECT cents FROM dbo.BatchAccount WHERE account_id='CHECKING'");
            long savings=scalar(q,"SELECT cents FROM dbo.BatchAccount WHERE account_id='SAVINGS'");
            if (count!=64 || cents!=2208 || checking!=17792 || savings!=3208) throw new AssertionError("Incorrect durable account totals");
            for (String text:List.of(id(17)+"|CHECKING|SAVINGS|999",id(65)+"|CHECKING|MISSING|300",id(66)+"|CHECKING|SAVINGS|50000")) {
                try { Worker.post(db,Worker.Transfer.parse(text)); throw new AssertionError("Accepted invalid transfer"); }
                catch (IllegalArgumentException expected) { }
            }
            if (scalar(q,"SELECT COUNT(*) FROM dbo.BatchReceipt")!=count ||
                scalar(q,"SELECT cents FROM dbo.BatchAccount WHERE account_id='CHECKING'")!=checking)
                throw new AssertionError("A rejected transfer changed the ledger");
            System.out.printf("receipts=%d movedCents=%d checking=%d savings=%d duplicateEffects=0 rejected=3%n",count,cents,checking,savings);
        }
        if (Worker.run(1,null)!=0) throw new AssertionError("Unsettled messages remain.");
    }
    public static void main(String[] args) throws Exception {
        switch(args[0]) {
            case "init" -> initialize();
            case "interrupt" -> Worker.run(9,()->{
                System.out.println("SQL COMMITTED BEFORE ACK");
                System.out.flush();
                try { Thread.sleep(120000); } catch (InterruptedException ex) { throw new RuntimeException(ex); }
            });
            case "run" -> System.out.println("settled-count="+Worker.run(Integer.parseInt(args[1]),null));
            case "verify" -> verify();
            default -> throw new IllegalArgumentException("Unknown fixture mode.");
        }
    }
}
