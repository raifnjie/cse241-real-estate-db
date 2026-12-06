#!/usr/bin/env python3
"""
Run sql/queries.sql block by block against a freshly loaded database and
write docs/WRITEUP.md: schema (\\d output), integrity tests, row counts, and
each query as English / SQL / answer. Also saves the raw psql transcript to
output/queries_output.txt.

Normally called by run_all.sh right after the database is rebuilt, because
queries (f) and (g) change the data. Usage:
    python3 scripts/make_writeup.py [--db realestate_g2] [--psql /path/to/psql]
"""
import argparse
import datetime
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TABLES = ["agent", "buyer", "seller", "property", "listing", "sale"]


def run_psql(psql, db, sql):
    """Run SQL (psql meta-commands allowed) from the project root."""
    proc = subprocess.run(
        [psql, "-X", "-v", "ON_ERROR_STOP=1", "-d", db, "-f", "-"],
        input=sql, text=True, cwd=ROOT,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode != 0:
        sys.exit("psql failed:\n" + sql + "\n---\n" + proc.stdout)
    return proc.stdout.rstrip() + "\n"


def parse_queries(path):
    """Split queries.sql into blocks at '-- @query <id>' markers."""
    blocks, cur = [], None
    for line in open(path):
        m = re.match(r"--\s*@query\s+(\S+)", line)
        if m:
            cur = {"id": m.group(1), "english": "", "sql": []}
            blocks.append(cur)
            continue
        if cur is None:
            continue
        m = re.match(r"--\s*@english\s+(.*)", line)
        if m:
            cur["english"] = m.group(1).strip()
            continue
        if line.startswith("-- ----"):   # section divider between blocks
            continue
        cur["sql"].append(line)
    for b in blocks:
        b["sql"] = "".join(b["sql"]).strip() + "\n"
        # drop trailing comment-only lines (e.g. the "Additional queries" heading)
        lines = b["sql"].rstrip().split("\n")
        while lines and lines[-1].startswith("--"):
            lines.pop()
        b["sql"] = "\n".join(lines).rstrip() + "\n"
    return blocks


def label(qid):
    return "(%s)" % qid if len(qid) == 1 else "Extra query %s" % qid[1:]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--db", default=os.environ.get("DB", "realestate_g2"))
    ap.add_argument("--psql", default=os.environ.get("PSQL", "psql"))
    args = ap.parse_args()

    version = run_psql(args.psql, args.db, "SELECT version();\n")
    version = re.search(r"PostgreSQL [^\n,]*", version).group(0).strip()

    schema = run_psql(args.psql, args.db,
                      "".join("\\d %s\n" % t for t in TABLES)
                      + "\\df check_sale_date\n")
    tests = run_psql(args.psql, args.db, open(os.path.join(ROOT, "sql/tests.sql")).read())
    tests = "\n".join(re.sub(r"^psql:<stdin>:\d+: NOTICE:\s+", "", l)
                      for l in tests.splitlines() if "PASS" in l or "FAIL" in l)
    counts_before = run_psql(args.psql, args.db, open(os.path.join(ROOT, "sql/counts.sql")).read())

    blocks = parse_queries(os.path.join(ROOT, "sql", "queries.sql"))
    transcript = []
    for b in blocks:
        b["answer"] = run_psql(args.psql, args.db, b["sql"])
        transcript.append("-- %s\n%s\n%s" % (label(b["id"]), b["sql"], b["answer"]))

    counts_after = run_psql(args.psql, args.db, open(os.path.join(ROOT, "sql/counts.sql")).read())

    os.makedirs(os.path.join(ROOT, "output"), exist_ok=True)
    with open(os.path.join(ROOT, "output", "queries_output.txt"), "w") as fh:
        fh.write("\n".join(transcript))

    md = []
    w = md.append
    w("# CSE 241 Real-Estate Database: Group 2\n")
    w("**Members:** Sabrina Beshir, Raif Njie, Bezalel Lemma  ")
    w("**DBMS:** %s  " % version)
    w("**Database:** `%s`  " % args.db)
    w("**Generated:** %s by `scripts/make_writeup.py` "
      "(every answer below is real output from this run)\n" % datetime.date.today().isoformat())

    w("## Contents\n")
    w("1. E-R diagram: see `docs/Group2_Project_ER_Diagram_and_Schema.pdf`")
    w("2. Relational schema (`\\d` output)")
    w("3. Integrity tests")
    w("4. Table sizes (`SELECT COUNT(*)`)")
    w("5. Queries (a) to (g) and extra queries: English, SQL, answer\n")

    w("## 1. E-R diagram\n")
    w("The ERD and cardinalities are in `docs/Group2_Project_ER_Diagram_and_Schema.pdf`. "
      "The implemented schema matches it exactly. The only change is that the "
      "attribute written \"school district\" is named `school_district`.\n")

    w("## 2. Relational schema\n")
    w("Created by `sql/schema.sql`. Beyond the keys and NOT NULL columns:\n")
    w("- `sale.listing_id` is `UNIQUE`: a listing ends in at most one sale (Listing to Sale is 1 to 0..1).")
    w("- `agent.email` is `UNIQUE`, and so is the address `(street, city, zip)` on `property`.")
    w("- `sale.buyer_agent_id` is nullable: a buyer's agent is optional. `sale.selling_agent_id` is required.")
    w("- CHECK constraints: `listing.status IN ('active','pending','sold','withdrawn','expired')`, "
      "`list_price > 0`, `sale_price > 0`, `bedrooms >= 0`, `bathrooms >= 0`, `sq_ft > 0`, "
      "`year_built BETWEEN 1700 AND 2100`.")
    w("- Trigger `trg_sale_date` (function `check_sale_date`) rejects any sale whose "
      "`sale_date` is earlier than its listing's `list_date`. A CHECK cannot do this because "
      "it spans two tables.")
    w("- Indexes on `property.city`, `property.school_district`, `listing.status`, "
      "`sale.sale_date` and on every foreign-key column.")
    w("- `property.image` is an `OID` that references a PostgreSQL large object loaded with `\\lo_import`.\n")
    w("```")
    w(schema.rstrip())
    w("```\n")

    w("## 3. Integrity tests\n")
    w("`sql/tests.sql` tries invalid changes inside a transaction that is rolled back. "
      "Each one must fail with the expected error:\n")
    w("```")
    w(tests.strip())
    w("```\n")

    w("## 4. Table sizes\n")
    w("After loading the synthetic data (`sql/counts.sql`):\n")
    w("```")
    w(counts_before.rstrip())
    w("```\n")
    w("At the end of this run, after query (f) recorded one sale and query (g) added one agent:\n")
    w("```")
    w(counts_after.rstrip())
    w("```\n")

    w("## 5. Queries\n")
    w("Each listing has a `status`. \"For sale\" means `status = 'active'`. "
      "Days on market is `sale_date - list_date` for the listing that sold.\n")
    for b in blocks:
        title = label(b["id"])
        w("### %s\n" % title)
        w("**Query in English:** %s\n" % b["english"])
        w("**SQL:**\n")
        w("```sql")
        w(b["sql"].rstrip())
        w("```\n")
        w("**Answer:**\n")
        w("```")
        w(b["answer"].rstrip())
        w("```\n")
        if b["id"] == "e" and os.path.exists(os.path.join(ROOT, "output", "most_expensive_house.png")):
            w("Exported picture (`output/most_expensive_house.png`, a placeholder image, not a real house):\n")
            w("![Most expensive house](../output/most_expensive_house.png)\n")

    path = os.path.join(ROOT, "docs", "WRITEUP.md")
    with open(path, "w") as fh:
        fh.write("\n".join(md))
    print("wrote %s and output/queries_output.txt" % os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
