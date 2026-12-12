-- Lab source contract. Use a dedicated schema or map the dataset and queries to the approved publisher.
CREATE SCHEMA MF;
CREATE TABLE MF.CUSTOMERS (
    CUSTOMER_ID VARCHAR(24) NOT NULL PRIMARY KEY,
    CREDIT_CENTS BIGINT NOT NULL CHECK (CREDIT_CENTS >= 0)
);
CREATE TABLE MF.PUBLISH_CONTROL (
    STREAM_NAME VARCHAR(32) NOT NULL PRIMARY KEY,
    LAST_ID BIGINT NOT NULL
);
INSERT INTO MF.PUBLISH_CONTROL VALUES ('CUSTOMER',0);
CREATE TABLE MF.CUSTOMER_CHANGES (
    CHANGE_ID BIGINT NOT NULL PRIMARY KEY,
    OP CHAR(1) NOT NULL CHECK (OP IN ('I','U','D')),
    CUSTOMER_ID VARCHAR(24) NOT NULL,
    CREDIT_CENTS BIGINT
);
-- In the SAME source transaction as each business mutation, lock and advance the
-- single stream counter, then insert the resulting value and the AFTER image or tombstone.
-- Bind parameters in this order: operation, customer ID, nullable credit amount.
-- UPDATE MF.PUBLISH_CONTROL SET LAST_ID=LAST_ID+1 WHERE STREAM_NAME='CUSTOMER';
-- INSERT INTO MF.CUSTOMER_CHANGES (CHANGE_ID,OP,CUSTOMER_ID,CREDIT_CENTS)
-- SELECT LAST_ID,?,?,? FROM MF.PUBLISH_CONTROL WHERE STREAM_NAME='CUSTOMER';
-- Commit the customer row, counter and journal together. A rollback returns the counter to its former value.
