# CSE 241 Real-Estate Database (Group 2)

Sabrina Beshir, Raif Njie, Bezalel Lemma

A PostgreSQL database for a residential real-estate office. It tracks agents, buyers, sellers, properties, listings and sales. It is built from our ERD in `docs/Group2_Project_ER_Diagram_and_Schema.pdf` for the assignment in `docs/project2005.pdf`.

## Rebuild from scratch

You need PostgreSQL (any recent version; we used 15) and a running server. Python 3 is used to generate the write-up, but the database itself builds without it.

```bash
./run_all.sh
```

This **drops and recreates** the database `realestate_g2`, then:

1. creates the tables, constraints, trigger and indexes (`sql/schema.sql`)
2. bulk-loads `data/*.csv` with `\copy` and attaches 3 house pictures with `\lo_import` (`sql/load_data.sql`)
3. runs the integrity tests (`sql/tests.sql`, rolled back, so nothing changes)
4. runs every query (`sql/queries.sql`), saving output to `output/queries_output.txt` and the most expensive house's picture to `output/most_expensive_house.png`
5. regenerates `docs/WRITEUP.md` (schema `\d` output, row counts, each query as English / SQL / answer)
6. prints `SELECT COUNT(*)` for each table

Options:

- `DB=other_name ./run_all.sh` uses a different database name.
- `PGHOST`, `PGPORT` and `PGUSER` work as usual.
- `./run_all.sh --regen` also regenerates the CSVs and images. The generator is seeded, so the output comes out identical.

If `psql` isn't on your PATH, the script also checks the usual Homebrew and Postgres.app locations. On macOS with Homebrew: `brew install postgresql@15 && brew services start postgresql@15`. On Windows, run the same steps from Git Bash or WSL, or run the SQL files in this order with `psql` from the project root: `schema.sql`, `load_data.sql`, `tests.sql`, `queries.sql`, `counts.sql`.

## Layout

| Path | What it is |
|---|---|
| `sql/schema.sql` | CREATE TABLE for agent, buyer, seller, property, listing, sale; PK/FK, CHECKs, `sale_date >= list_date` trigger, indexes |
| `sql/load_data.sql` | `\copy` the CSVs, reset id sequences, `\lo_import` images for properties 1, 2 and 19 |
| `sql/queries.sql` | Assignment queries (a) to (g) plus 4 extra queries |
| `sql/tests.sql` | Constraint and trigger tests (each must be rejected) |
| `sql/counts.sql` | `SELECT COUNT(*)` per table |
| `data/` | Synthetic CSV data and placeholder PNGs (all fictional; phones are 555 numbers, emails are example.com) |
| `scripts/generate_data.py` | Seeded data generator that guarantees every query has a non-empty answer |
| `scripts/make_images.py` | Draws the placeholder house PNGs (standard library only) |
| `scripts/make_writeup.py` | Runs the queries and writes `docs/WRITEUP.md` |
| `docs/` | Assignment, proposal, ERD/schema PDF, generated write-up |
| `output/` | Query transcript and exported picture from the last run |

## Data notes

- The data runs from January 2003 to March 2005, and "today" is 2005-03-31, so the assignment's 2004 questions have plenty of rows (53 sales in 2004).
- "For sale" means a listing with `status = 'active'`. Other statuses are `pending`, `sold`, `withdrawn` and `expired`.
- Some properties were relisted after an earlier listing expired or was withdrawn (Property to Listing is 1 to many).
- Query (f) sells listing 8 (3 Fieldstone Ct). Query (g) adds agent Jordan Ellison. Both are safe to run again: the second run changes nothing.
