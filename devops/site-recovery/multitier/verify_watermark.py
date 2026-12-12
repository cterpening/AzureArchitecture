"""Verify an acknowledged business receipt and prove the recovered TDS database accepts a transaction."""

import argparse
import os
import pytds


def connection():
    settings = {
        "server": os.environ["SQL_HOST"],
        "port": int(os.getenv("SQL_PORT", "1433")),
        "database": os.environ["SQL_DATABASE"],
        "user": os.environ["SQL_USER"],
        "password": os.environ["SQL_PASSWORD"],
        "timeout": 5,
        "login_timeout": 5,
    }
    if os.getenv("SQL_CA_FILE"):
        settings.update(cafile=os.environ["SQL_CA_FILE"], validate_host=True)
    return pytds.connect(**settings)


def verify_watermark(order_id, receipt, cents):
    with connection() as conn, conn.cursor() as cursor:
        cursor.execute(
            "SELECT receipt,cents FROM dbo.DrOrders WHERE order_id=%s", (order_id,)
        )
        row = cursor.fetchone()
        if row is None or row[0] != receipt or row[1] != cents:
            raise ValueError(
                f"Recovered database does not match acknowledged order {order_id}"
            )
        cursor.execute(
            "UPDATE dbo.DrOrders SET cents=cents WHERE order_id=%s", (order_id,)
        )
        conn.rollback()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("order_id", type=int)
    parser.add_argument("receipt")
    parser.add_argument("cents", type=int)
    args = parser.parse_args()
    verify_watermark(args.order_id, args.receipt, args.cents)
    print(f"Verified committed order {args.order_id} and target writability.")
