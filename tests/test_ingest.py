from decimal import Decimal

import pytest

from ingest_lambda.handler import parse_records, write_records


class FakeBatch:
    def __init__(self, sink):
        self.sink = sink

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def put_item(self, Item):  # noqa: N803 (boto3 signature)
        self.sink.append(Item)


class FakeTable:
    def __init__(self):
        self.items = []
        self.pkeys = None

    def batch_writer(self, overwrite_by_pkeys=None):
        self.pkeys = overwrite_by_pkeys
        return FakeBatch(self.items)


def test_parse_json_array():
    records = parse_records('[{"id": "a", "n": 1}, {"id": "b", "n": 2}]')
    assert [r["id"] for r in records] == ["a", "b"]


def test_parse_json_lines():
    records = parse_records('{"id": "a"}\n\n{"id": "b"}\n')
    assert [r["id"] for r in records] == ["a", "b"]


def test_parse_floats_as_decimal():
    assert parse_records('[{"id": "a", "price": 1.5}]')[0]["price"] == Decimal("1.5")


def test_parse_empty_file():
    assert parse_records("  \n") == []


@pytest.mark.parametrize("body", ['[{"n": 1}]', '[{"id": 1}]', '[{"id": ""}]', "[1]"])
def test_parse_rejects_invalid_records(body):
    with pytest.raises(ValueError):
        parse_records(body)


def test_write_records_upserts_by_id():
    table = FakeTable()
    assert write_records(table, [{"id": "a"}, {"id": "b"}]) == 2
    assert table.items == [{"id": "a"}, {"id": "b"}]
    assert table.pkeys == ["id"]
