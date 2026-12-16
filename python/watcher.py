r"""
watcher.py - watches the dataset folder and runs the whole pipeline when a CSV lands in it.

What happens when you drop (or replace) a CSV in the dataset folder:
1. the CSV rows are copied into the matching MySQL table (same code as load_data.py)
2. every SQL file from 02 onwards runs in order (validation, dimension table, reason tables, rules)
3. it prints the PASS / FAIL counts so you can see it worked
4. you click Refresh in Power BI

Start watching :  python python\watcher.py
Run once now   :  python python\watcher.py --once
Stop           :  Ctrl + C
"""
import re
import sys
import time
from pathlib import Path

from sqlalchemy import text
from watchdog.events import FileSystemEventHandler
from watchdog.observers import Observer

from load_data import DATASET_DIR, get_engine, load_file, table_for

SQL_DIR = Path(__file__).resolve().parent.parent / "SQL"
QUIET_SECONDS = 3   # wait this long after the last file event, so a half-copied file is never read


def split_sql(sql_text):
    """Cut a .sql file into single statements (removes -- comments, splits on ;)."""
    no_comments = re.sub(r"(^|\s)--.*$", "", sql_text, flags=re.MULTILINE)
    return [s.strip() for s in no_comments.split(";") if s.strip()]


def run_sql_files(engine):
    """Run SQL/02_*.sql, 03_*.sql ... in number order. 01 only creates the empty tables, so it is skipped."""
    for sql_file in sorted(SQL_DIR.glob("0[2-9]_*.sql")):
        statements = split_sql(sql_file.read_text(encoding="utf-8-sig"))
        with engine.begin() as conn:
            for statement in statements:
                conn.exec_driver_sql(statement)
        print(f"  ran {sql_file.name} ({len(statements)} statements)")


def print_summary(engine):
    checks = [("Catalog", "catalog_validated", "catalog_status"),
              ("Orders", "orders_validated", "order_status")]
    with engine.connect() as conn:
        for label, table, column in checks:
            rows = conn.execute(text(f"SELECT {column}, COUNT(*) FROM {table} GROUP BY {column}")).fetchall()
            counts = {status: total for status, total in rows}
            print(f"  {label}: {counts.get('PASS', 0)} PASS, {counts.get('FAIL', 0)} FAIL")


def run_pipeline(csv_paths):
    engine = get_engine()
    print("\n--- pipeline started ---")
    for csv_path in csv_paths:
        load_file(csv_path, engine)
    run_sql_files(engine)
    print_summary(engine)
    print("--- done. Click Refresh in Power BI ---\n")
    engine.dispose()


class DropHandler(FileSystemEventHandler):
    """Remembers which CSVs changed and when. The main loop runs the pipeline after things go quiet."""

    def __init__(self):
        self.pending = {}

    def note(self, path):
        csv_path = Path(path)
        if csv_path.suffix.lower() != ".csv":
            return
        if table_for(csv_path) is None:
            print(f"Ignored {csv_path.name} (name must contain supplier_catalog or customer_orders)")
            return
        self.pending[csv_path] = time.time()

    def on_created(self, event):
        if not event.is_directory:
            self.note(event.src_path)

    def on_modified(self, event):
        if not event.is_directory:
            self.note(event.src_path)

    def on_moved(self, event):
        if not event.is_directory:
            self.note(event.dest_path)


def watch():
    handler = DropHandler()
    observer = Observer()
    observer.schedule(handler, str(DATASET_DIR), recursive=False)
    observer.start()
    print(f"Watching {DATASET_DIR}")
    print("Drop a supplier_catalog or customer_orders CSV in that folder. Ctrl + C to stop.")
    try:
        while True:
            time.sleep(1)
            now = time.time()
            ready = [p for p, last in list(handler.pending.items()) if now - last >= QUIET_SECONDS]
            if ready:
                for p in ready:
                    handler.pending.pop(p, None)
                try:
                    run_pipeline(ready)
                except Exception as error:
                    print(f"Pipeline failed: {error}")
                    print("Fix the problem, then save the CSV again or run: python python\\watcher.py --once\n")
    except KeyboardInterrupt:
        pass
    finally:
        observer.stop()
        observer.join()


if __name__ == "__main__":
    if "--once" in sys.argv:
        run_pipeline(sorted(DATASET_DIR.glob("*.csv")))
    else:
        watch()