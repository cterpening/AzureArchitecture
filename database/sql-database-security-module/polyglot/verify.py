"""Run requests through a local API proxy against isolated document and relational services."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
import os
from pathlib import Path
import time
from uuid import uuid4

from azure.cosmos import CosmosClient, PartitionKey
import pytds
import requests


def verify():
    api = "http://proxy:8080/shop"
    doc = CosmosClient("http://cosmos:8081", credential="Zml4dHVyZQ==", connection_verify=False,
                       enable_endpoint_discovery=False)
    products = doc.create_database("commerce").create_container("products", partition_key=PartitionKey("/sku"))
    def sql():
        return pytds.connect("sql", database="master", user="commerce", password=os.environ["SQL_PASSWORD"])
    with closing(sql()) as conn, closing(conn.cursor()) as cur:
        for statement in Path(__file__).with_name("schema.sql").read_text().split(";"):
            if statement.strip():
                cur.execute(statement)
        conn.commit()
    sample = {"id": "TOOL", "sku": "TOOL", "unit_cents": 1500, "currency": "USD", "attributes": {"material": "steel"}}
    products.create_item(sample)
    products.create_item({**sample, "id": "BOLT", "sku": "BOLT", "unit_cents": 200})
    for attempt in range(20):
        try:
            found = requests.get(api + "/catalog/items/TOOL", timeout=4)
            if found.ok:
                break
        except requests.RequestException:
            pass
        time.sleep(1)
    else:
        raise RuntimeError("Catalog API did not become ready")
    assert found.json()["attributes"] == {"material": "steel"}
    order_id = str(uuid4())
    def buy(lines, ident=order_id):
        return requests.post(api + "/orders/", json={"order_id": ident, "lines": lines}, timeout=110)
    lines = [{"sku": "TOOL", "quantity": 2}, {"sku": "BOLT", "quantity": 3}]
    missing = str(uuid4())
    assert buy(lines + [{"sku": "ABSENT", "quantity": 1}], missing).status_code == 422
    assert requests.get(api + "/orders/" + missing, timeout=65).status_code == 404
    with ThreadPoolExecutor(2) as pool:
        responses = list(pool.map(lambda _: buy(lines), range(2)))
    assert sorted(r.status_code for r in responses) == [200, 201], [r.text for r in responses]
    receipt = responses[0].json()
    assert receipt == responses[1].json() and receipt["total_cents"] == 3600 and len(receipt["lines"]) == 2
    products.upsert_item({**sample, "unit_cents": 2000})
    assert requests.get(api + "/catalog/items/TOOL", timeout=5).json()["unit_cents"] == 2000
    assert buy(lines, str(uuid4())).json()["total_cents"] == 4600
    products.delete_item("BOLT", partition_key="BOLT")
    assert buy(list(reversed(lines))).json() == receipt
    assert buy([{"sku": "TOOL", "quantity": 4}]).status_code == 409
    assert requests.get(api + "/orders/" + order_id, timeout=65).json() == receipt
    with closing(sql()) as conn, closing(conn.cursor()) as cur:
        cur.execute("SELECT COUNT(*) FROM dbo.CommerceOrderLine WHERE order_id=%s", (order_id,))
        assert cur.fetchone()[0] == 2
    print("Verified gateway routing, real document reads, atomic order lines, 3600→4600 price propagation and immutable retries.")


if __name__ == "__main__":
    verify()
