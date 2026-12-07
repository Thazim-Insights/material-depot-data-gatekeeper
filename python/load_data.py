r"""
load_data.py - puts the CSV rows into the MySQL tables.

What it does, in order:
1. finds the CSV (supplier_catalog or customer_orders) in the dataset folder
2. empties the matching MySQL table (so the newest file is always the truth)
3. inserts every row from the CSV as it is (no cleaning here, SQL will catch the bad rows)
4. prints how many rows went in

Run all CSVs in dataset/ :   python python\load_data.py
Run one file only        :   python python\load_data.py dataset\yourfile.csv
"""
import sys
from pathlib import Path

import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL

import db_config

DATASET_DIR = Path(__file__).resolve().parent.parent / "dataset"
TABLES = ["supplier_catalog", "customer_orders"]


def get_engine():
    url = URL.create(
        "mysql+pymysql",
        username=db_config.USER,
        password=db_config.PASSWORD,
        host=db_config.HOST,
        port=db_config.PORT,
        database=db_config.DATABASE,
    )
    return create_engine(url)


def table_for(csv_path):
    """The file name tells us which table it belongs to."""
    for table in TABLES:
        if table in csv_path.name:
            return table
    return None


def load_file(csv_path, engine):
    table = table_for(csv_path)
    if table is None:
        print(f"Skipped {csv_path.name} (name must contain supplier_catalog or customer_orders)")
        return

    df = pd.read_csv(csv_path)

    with engine.begin() as conn:
        conn.execute(text(f"TRUNCATE TABLE {table}"))
    df.to_sql(table, engine, if_exists="append", index=False)

    with engine.connect() as conn:
        in_mysql = conn.execute(text(f"SELECT COUNT(*) FROM {table}")).scalar()
    print(f"{csv_path.name} -> {table}: {len(df)} rows in file, {in_mysql} rows in MySQL")


if __name__ == "__main__":
    engine = get_engine()
    if len(sys.argv) > 1:
        files = [Path(a) for a in sys.argv[1:]]
    else:
        files = sorted(DATASET_DIR.glob("*.csv"))
    for f in files:
        load_file(f, engine)
