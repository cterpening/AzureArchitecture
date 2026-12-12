       identification division.
       program-id. IRISGEN.
       environment division.
       input-output section.
       file-control.
           select dataset-out assign to ACCTOUT
               organization is sequential.
       data division.
       file section.
       fd dataset-out recording mode is F.
           copy ACCOUNTS.
       procedure division.
           open output dataset-out
           move 'A0001' to ACCOUNT-ID
           move X'D4FCD3D3C5D9404040404040' to ACCOUNT-NAME
           move 12.75 to CREDIT-AMOUNT
           write PILOT-ACCOUNT
           move 'A0002' to ACCOUNT-ID
           move X'68C140E5C140404040404040' to ACCOUNT-NAME
           move -3.50 to CREDIT-AMOUNT
           write PILOT-ACCOUNT
           move 'A0003' to ACCOUNT-ID
           move 'SMITH' to ACCOUNT-NAME
           move 0 to CREDIT-AMOUNT
           write PILOT-ACCOUNT
           close dataset-out
           goback.
