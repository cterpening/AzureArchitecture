"""Decode Qlik Replicate Kafka JSON for the selected Db2 pilot table."""
import re


def account(record):
    key = record["ACCOUNT_ID"].rstrip()
    cents = record["CREDIT_CENTS"]
    if not re.fullmatch("[A-Z0-9]{1,8}", key) or type(cents) is not int:
        raise ValueError("Expected the pilot account key and integer cents.")
    return key, cents


def parse(record):
    if (record.get("schema"), record.get("table")) != ("ZPILOT","CDC_ACCOUNT"):
        raise ValueError("Unexpected Qlik source table or metadata record on the data topic.")
    h = record["headers"]
    op = h["operation"]
    key, cents = account(record["data"])
    if op == "REFRESH":
        return "load/"+key, None, [("I",key,None,cents)]
    seq = h.get("changeSequence")
    tx = h.get("transactionId")
    if not isinstance(seq,str) or not seq.isdigit() or not isinstance(tx,str) or not tx:
        raise ValueError("Missing Qlik transaction ID or change sequencer.")
    if h.get("transactionLastEvent") is not True or h.get("transactionEventCounter") not in (0,1):
        raise ValueError("This pilot requires one source row per committed Qlik transaction.")
    before = None
    if op == "UPDATE":
        old_key,before = account(record["beforeData"])
        if old_key != key:
            raise ValueError("Changing the source primary key requires a new mapping.")
    kinds = {"INSERT":"I","UPDATE":"U","DELETE":"D"}
    if op not in kinds:
        raise ValueError("Unsupported Qlik operation.")
    return "change/"+tx+"/"+seq, int(seq), [(kinds[op],key,cents if op=="DELETE" else before,None if op=="DELETE" else cents)]
