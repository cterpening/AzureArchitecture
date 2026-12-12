>>source format free
identification division.
program-id. pricing.
environment division.
input-output section.
file-control.
    select customers assign "/input/customers.native" organization sequential.
    select orders assign "/input/orders.native" organization sequential.
data division.
file section.
fd customers recording mode is F.
01 customer-record.
  05 account-id pic x(6).
  05 customer-tier pic x.
fd orders recording mode is F.
01 order-record.
  05 transaction-id pic x(8).
  05 order-account pic x(6).
  05 gross-cents pic s9(7) comp-3.
  05 freight-cents pic s9(5) comp-3.
working-storage section.
01 customers-table.
  05 customer-row occurs 100 times.
    10 entry-id pic x(6).
    10 tier pic x.
01 rows-loaded binary-long value 0.
01 i binary-long.
01 eof-flag pic 9.
01 rate-bps pic 9(4).
01 discount-cents pic 9(7).
01 net-cents pic s9(8).
01 report-status pic x(8).
01 display-discount pic 9(7).
01 display-net pic +9(8).
procedure division.
    open input customers orders
    perform until eof-flag = 1
      read customers
        at end move 1 to eof-flag
        not at end
          if rows-loaded >= 100
            move 8 to return-code stop run
          end-if
          add 1 to rows-loaded
          move account-id to entry-id(rows-loaded)
          move customer-tier to tier(rows-loaded)
      end-read
    end-perform
    move 0 to eof-flag
    perform until eof-flag = 1
      read orders
        at end move 1 to eof-flag
        not at end perform price-order
      end-read
    end-perform
    close customers orders
    stop run.
price-order.
    move 0 to rate-bps discount-cents net-cents
    perform varying i from 1 by 1 until i > rows-loaded
      if entry-id(i) = order-account exit perform end-if
    end-perform
    evaluate true
      when i > rows-loaded move "UNKNOWN" to report-status
      when freight-cents < 0 move "FREIGHT" to report-status
      when other
        move "POSTED" to report-status
        evaluate true
          when tier(i) = "W" move 750 to rate-bps
          when function abs(gross-cents) >= 10000 move 250 to rate-bps
        end-evaluate
        compute discount-cents rounded = function abs(gross-cents) * rate-bps / 10000
        compute net-cents = function abs(gross-cents) - discount-cents + freight-cents
        if gross-cents < 0 compute net-cents = 0 - net-cents end-if
    end-evaluate
    move discount-cents to display-discount
    move net-cents to display-net
    display transaction-id "|" function trim(report-status) "|" display-discount "|" display-net.
