CREATE TABLE migration_proof_receipt (
    receipt_id VARCHAR2(36) PRIMARY KEY,
    inserted_at TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL
);
CREATE TABLE migration_proof_line (
    receipt_id VARCHAR2(36) NOT NULL REFERENCES migration_proof_receipt(receipt_id),
    line_no NUMBER(6) NOT NULL,
    amount_cents NUMBER(12) NOT NULL,
    CONSTRAINT migration_proof_line_pk PRIMARY KEY(receipt_id, line_no)
);
