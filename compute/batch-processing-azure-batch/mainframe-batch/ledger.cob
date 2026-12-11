       identification division.
       program-id. ledger.
       environment division.
       input-output section.
       file-control.
           select entries assign "ledger.display"
               organization line sequential.
       data division.
       file section.
       fd entries.
       01 txn-record.
         05 acct                    pic x(8).
         05 direction               pic x.
         05 amount-in-cents         pic 9(9).
       working-storage section.
       01 done                      pic 9 value 0.
       01 credits                   pic 9(18) value 0.
       01 debits                    pic 9(18) value 0.
       01 credit-count              pic 9(12) value 0.
       01 debit-count               pic 9(12) value 0.
       procedure division.
           open input entries
           perform until done = 1
             read entries
               at end move 1 to done
               not at end
                 if amount-in-cents is not numeric
                   move 8 to return-code
                   stop run
                 end-if
                 evaluate direction
                   when "C"
                     add amount-in-cents to credits
                     add 1 to credit-count
                   when "D"
                     add amount-in-cents to debits
                     add 1 to debit-count
                   when other
                     move 8 to return-code
                     stop run
                 end-evaluate
             end-read
           end-perform
           close entries
           display credit-count "," debit-count "," credits "," debits
           stop run.
