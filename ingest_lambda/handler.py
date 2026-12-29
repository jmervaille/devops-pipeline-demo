"""Load JSON records uploaded to S3 into a DynamoDB table.

Accepted files: a JSON array of objects, or JSON Lines (one object per line).
Every record needs a string "id"; it is the table's partition key.
"""

import json
import os
from decimal import Decimal
from urllib.parse import unquote_plus


def parse_records(body: str) -> list[dict]:
    """Parse a JSON array or JSON Lines document into a list of valid records."""

    # DynamoDB rejects floats, so numbers are parsed as Decimal.
    def load(text: str):
        return json.loads(text, parse_float=Decimal)

    text = body.strip()
    if not text:
        return []
    if text.startswith("["):
        records = load(text)
    else:
        records = [load(line) for line in text.splitlines() if line.strip()]

    for record in records:
        if (
            not isinstance(record, dict)
            or not isinstance(record.get("id"), str)
            or not record["id"]
        ):
            raise ValueError(f"record must be an object with a non-empty string 'id': {record!r}")
    return records


def write_records(table, records: list[dict]) -> int:
    """Write records to the table (upsert by id) and return how many were written."""
    with table.batch_writer(overwrite_by_pkeys=["id"]) as batch:
        for record in records:
            batch.put_item(Item=record)
    return len(records)


def handler(event, context):
    import boto3  # provided by the Lambda runtime

    s3 = boto3.client("s3")
    table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])

    total = 0
    for item in event["Records"]:
        bucket = item["s3"]["bucket"]["name"]
        key = unquote_plus(item["s3"]["object"]["key"])
        body = s3.get_object(Bucket=bucket, Key=key)["Body"].read().decode("utf-8")
        count = write_records(table, parse_records(body))
        print(f"loaded {count} records from s3://{bucket}/{key}")
        total += count
    return {"loaded": total}
