#!/usr/bin/env python3
"""
Generate synthetic CSV data for the Group 2 real-estate database.

Deterministic (fixed seed): re-running produces identical files.
Writes data/{agent,buyer,seller,property,listing,sale}.csv

All people, phones (555-01xx) and emails (example.com) are fictional.
The data covers 2003 through March 2005 so the assignment's "2004" queries
have plenty of rows; "today" in the data set is 2005-03-31.

Guaranteed rows (so every query has an interesting answer):
  * >= 4 active Bethlehem listings priced $200,000-$250,000     (query a)
  * >= 4 active Parkland listings with 4+ bedrooms and no pool  (query b)
    plus Parkland decoys (with pool / 3 bedrooms) that must be filtered out
  * one clearly most expensive house ($1,250,000)               (query e)
  * active listing 'Bethlehem 3 Fieldstone Ct' left for query f to sell
  * several properties that were relisted after expiring/withdrawal
"""
import csv
import os
import random
from datetime import date, timedelta

random.seed(241)

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "data")

FIRST = ["James", "Maria", "Robert", "Linda", "Michael", "Patricia", "David",
         "Jennifer", "William", "Elizabeth", "Richard", "Susan", "Joseph",
         "Jessica", "Thomas", "Sarah", "Charles", "Karen", "Daniel", "Nancy",
         "Matthew", "Lisa", "Anthony", "Betty", "Mark", "Sandra", "Paul",
         "Ashley", "Steven", "Kimberly", "Andrew", "Donna", "Kevin", "Emily",
         "Brian", "Michelle", "George", "Carol", "Edward", "Amanda", "Ronald",
         "Melissa", "Timothy", "Deborah", "Jason", "Laura", "Jeffrey", "Rachel",
         "Ryan", "Angela", "Amir", "Fatima", "Wei", "Priya", "Kofi", "Yuki"]
LAST = ["Smith", "Johnson", "Williams", "Brown", "Jones", "Garcia", "Miller",
        "Davis", "Rodriguez", "Martinez", "Hernandez", "Lopez", "Wilson",
        "Anderson", "Thomas", "Taylor", "Moore", "Jackson", "Martin", "Lee",
        "Perez", "Thompson", "White", "Harris", "Sanchez", "Clark", "Ramirez",
        "Lewis", "Robinson", "Walker", "Young", "Allen", "King", "Wright",
        "Scott", "Torres", "Nguyen", "Hill", "Flores", "Green", "Adams",
        "Nelson", "Baker", "Hall", "Rivera", "Campbell", "Mitchell", "Carter",
        "Roberts", "Kowalski", "Schaeffer", "Mensah", "Okafor", "Patel", "Chen"]

STREET_NAMES = ["Maple", "Oak", "Cedar", "Elm", "Walnut", "Chestnut", "Linden",
                "Spruce", "Hickory", "Birch", "Willow", "Laurel", "Juniper",
                "Sycamore", "Magnolia", "Poplar", "Aspen", "Hawthorne",
                "Meadow", "Orchard", "Ridge", "Valley", "Brook", "Hillside",
                "Fairview", "Lakeview", "Stonegate", "Fox Run", "Deer Path",
                "Mill", "Church", "Union", "Market", "Liberty", "Washington",
                "Jefferson", "Franklin", "Highland", "Summit", "Sunset"]
STREET_TYPES = ["St", "Ave", "Rd", "Ln", "Dr", "Ct", "Way", "Pl", "Blvd", "Cir"]

# city -> (zip codes, school district, $/sq ft in 2004, weight)
CITIES = {
    "Bethlehem":     (["18015", "18017", "18018", "18020"], "Bethlehem Area",    105, 22),
    "Allentown":     (["18102", "18103", "18109"],          "Allentown",          85, 14),
    "Orefield":      (["18069"],                            "Parkland",          125, 8),
    "Schnecksville": (["18078"],                            "Parkland",          115, 7),
    "Easton":        (["18042", "18045"],                   "Easton Area",        95, 10),
    "Emmaus":        (["18049"],                            "East Penn",         115, 8),
    "Macungie":      (["18062"],                            "East Penn",         110, 6),
    "Nazareth":      (["18064"],                            "Nazareth Area",     100, 6),
    "Whitehall":     (["18052"],                            "Whitehall-Coplay",   95, 6),
    "Hellertown":    (["18055"],                            "Saucon Valley",     130, 5),
}
# West Allentown (18104) is in the Parkland district.
ALLENTOWN_PARKLAND_ZIP = "18104"

TODAY = date(2005, 3, 31)


def rand_date(start, end):
    return start + timedelta(days=random.randint(0, (end - start).days))


def money(x, step=500):
    return int(round(x / step) * step)


used_names = set()


def person(domain_tag, idx):
    while True:
        f, l = random.choice(FIRST), random.choice(LAST)
        if (f, l) not in used_names:
            used_names.add((f, l))
            break
    phone = "610-555-%04d" % random.randint(100, 9999)
    email = "%s.%s%d@%s.example.com" % (f.lower(), l.lower(), idx, domain_tag)
    return f, l, phone, email


# ---------------------------------------------------------------- people
agents = []
agent_names = [("Grace", "Holloway"), ("Marcus", "Bennett"), ("Elena", "Vasquez"),
               ("Derek", "Fong"), ("Hannah", "Kessler"), ("Samuel", "Osei"),
               ("Natalie", "Brooks"), ("Victor", "Reyes"), ("Olivia", "Strand"),
               ("Isaac", "Moreau")]
for i, (f, l) in enumerate(agent_names, start=1):
    used_names.add((f, l))
    agents.append([i, f, l, "610-555-%04d" % (2000 + i),
                   "%s.%s@lvhomes.example.com" % (f.lower(), l.lower()),
                   rand_date(date(1994, 1, 1), date(2002, 6, 30)).isoformat()])
# Top producers get more listings, so query (c) has a clear winner.
AGENT_WEIGHTS = [16, 11, 10, 9, 8, 8, 7, 6, 4, 3]

sellers = [[i, *person("seller", i)] for i in range(1, 81)]
buyers = [[i, *person("buyer", i)] for i in range(1, 76)]

# -------------------------------------------------------------- property
properties = []
used_addr = set()


def new_address(city):
    while True:
        street = "%d %s %s" % (random.randint(1, 4999),
                               random.choice(STREET_NAMES),
                               random.choice(STREET_TYPES))
        if (street, city) not in used_addr:
            used_addr.add((street, city))
            return street


def add_property(city, bedrooms=None, has_pool=None, sq_ft=None, street=None,
                 district=None, zip_code=None, bathrooms=None, year_built=None):
    zips, sd, _, _ = CITIES[city]
    if bedrooms is None:
        bedrooms = random.choices([2, 3, 4, 5, 6], [10, 40, 32, 14, 4])[0]
    if sq_ft is None:
        sq_ft = money(700 + bedrooms * 380 + random.randint(-250, 450), 10)
    if bathrooms is None:
        bathrooms = max(1.0, min(bedrooms - 0.5, random.choice([1, 1.5, 2, 2.5, 3, 3.5])))
    if has_pool is None:
        has_pool = random.random() < (0.12 + 0.05 * max(0, bedrooms - 3))
    if year_built is None:
        year_built = random.choice([random.randint(1890, 1950),
                                    random.randint(1950, 1990),
                                    random.randint(1985, 2004)])
    if zip_code is None:
        zip_code = random.choice(zips)
    if district is None:
        district = sd
    if street is None:
        street = new_address(city)
    else:
        used_addr.add((street, city))
    pid = len(properties) + 1
    properties.append([pid, street, city, "PA", zip_code, district, bedrooms,
                       bathrooms, sq_ft, year_built, "t" if has_pool else "f", ""])
    return pid


def base_price(pid):
    p = properties[pid - 1]
    city, sq_ft, has_pool, year = p[2], p[8], p[10] == "t", p[9]
    per_sqft = CITIES[city][2]
    if p[5] == "Parkland":
        per_sqft = max(per_sqft, 120)
    price = sq_ft * per_sqft * random.uniform(0.88, 1.15)
    if has_pool:
        price += 18000
    if year >= 1995:
        price *= 1.08
    return min(price, 900000)


# -------------------------------------------------------------- listings
listings = []
sales = []
# 55 distinct buyers plus 10 repeat purchases, shuffled together; the
# remaining buyers are still house-hunting and have not bought yet.
buyer_cycle = random.sample(range(1, len(buyers) + 1), 55)
buyer_cycle += random.sample(buyer_cycle, 10)
random.shuffle(buyer_cycle)
seller_ptr = [0]


def next_seller():
    seller_ptr[0] += 1
    return (seller_ptr[0] - 1) % len(sellers) + 1


def pick_agent():
    return random.choices(range(1, len(agents) + 1), AGENT_WEIGHTS)[0]


def add_listing(pid, seller_id, agent_id, price, list_date, status):
    lid = len(listings) + 1
    listings.append([lid, pid, seller_id, agent_id, "%.2f" % price,
                     list_date.isoformat(), status])
    return lid


def add_sale(lid, list_date, list_price, agent_id, dom=None, price_ratio=None):
    if dom is None:
        dom = random.randint(12, 150)
    sale_date = list_date + timedelta(days=dom)
    if price_ratio is None:
        price_ratio = random.uniform(0.93, 1.02)
    buyer_agent = None
    if random.random() < 0.7:
        buyer_agent = random.choice([a for a in range(1, len(agents) + 1) if a != agent_id])
    buyer_id = buyer_cycle.pop(0) if buyer_cycle else random.randint(1, len(buyers))
    sales.append([len(sales) + 1, lid, buyer_id, agent_id,
                  "" if buyer_agent is None else buyer_agent,
                  "%d.00" % money(list_price * price_ratio), sale_date.isoformat()])
    return sale_date


# ---- guaranteed rows -------------------------------------------------
# (e) the most expensive house, active, Saucon Valley estate
pid = add_property("Hellertown", bedrooms=6, has_pool=True, sq_ft=6200,
                   street="1 Saucon Ridge Rd", bathrooms=5.5, year_built=2001)
add_listing(pid, next_seller(), 1, 1250000, date(2005, 2, 14), "active")

# (a) Bethlehem active listings in $200k-$250k, plus near-miss decoys
for price, beds in [(204900, 3), (219500, 3), (232000, 4), (249900, 4),
                    (199900, 3), (251500, 4)]:
    pid = add_property("Bethlehem", bedrooms=beds, has_pool=False)
    add_listing(pid, next_seller(), pick_agent(), price,
                rand_date(date(2004, 12, 1), date(2005, 3, 20)), "active")

# (f) the listing query f will sell: active Bethlehem house
pid = add_property("Bethlehem", bedrooms=3, has_pool=False, sq_ft=1850,
                   street="3 Fieldstone Ct", zip_code="18017", bathrooms=2.0,
                   year_built=1978)
add_listing(pid, next_seller(), 3, 239000, date(2005, 1, 10), "active")

# (b) Parkland: 4+ beds no pool (match) and decoys
for city, beds, pool in [("Orefield", 4, False), ("Orefield", 5, False),
                         ("Schnecksville", 4, False), ("Allentown", 4, False),
                         ("Orefield", 4, True), ("Schnecksville", 3, False),
                         ("Schnecksville", 5, True)]:
    kw = {}
    if city == "Allentown":
        kw = dict(district="Parkland", zip_code=ALLENTOWN_PARKLAND_ZIP)
    pid = add_property(city, bedrooms=beds, has_pool=pool, **kw)
    add_listing(pid, next_seller(), pick_agent(), money(base_price(pid), 100) - 100,
                rand_date(date(2004, 11, 1), date(2005, 3, 25)), "active")

# ---- random market ----------------------------------------------------
cities = list(CITIES)
city_weights = [CITIES[c][3] for c in cities]
for _ in range(110):
    city = random.choices(cities, city_weights)[0]
    kw = {}
    if city == "Allentown" and random.random() < 0.25:
        kw = dict(district="Parkland", zip_code=ALLENTOWN_PARKLAND_ZIP)
    pid = add_property(city, **kw)
    price = base_price(pid)
    seller_id = next_seller()

    # ~15%: an earlier listing that failed, then a relist
    if random.random() < 0.15:
        first_date = rand_date(date(2003, 1, 1), date(2004, 3, 31))
        agent = pick_agent()
        add_listing(pid, seller_id, agent, money(price * 1.08, 100) - 100,
                    first_date, random.choice(["expired", "withdrawn"]))
        relist_start = first_date + timedelta(days=random.randint(120, 200))
    else:
        relist_start = date(2003, 1, 1)

    r = random.random()
    agent = pick_agent()
    if r < 0.62:                                   # sold
        # weight 2004 heavily
        if random.random() < 0.72:
            lo, hi = max(relist_start, date(2003, 10, 1)), date(2004, 10, 15)
        else:
            lo, hi = max(relist_start, date(2003, 1, 1)), date(2005, 1, 31)
        if lo > hi:
            lo = hi
        ld = rand_date(lo, hi)
        dom = random.randint(12, 150)
        if ld + timedelta(days=dom) > TODAY:
            dom = (TODAY - ld).days
        lid = add_listing(pid, seller_id, agent, money(price, 100) - 100, ld, "sold")
        add_sale(lid, ld, float(listings[lid - 1][4]), agent, dom=max(dom, 3))
    elif r < 0.90:                                 # active
        ld = rand_date(max(relist_start, date(2004, 9, 1)), date(2005, 3, 28))
        add_listing(pid, seller_id, agent, money(price, 100) - 100, ld, "active")
    elif r < 0.95:                                 # pending
        ld = rand_date(date(2004, 12, 1), date(2005, 3, 1))
        add_listing(pid, seller_id, agent, money(price, 100) - 100, ld, "pending")
    else:                                          # off the market
        ld = rand_date(date(2003, 3, 1), date(2004, 9, 1))
        add_listing(pid, seller_id, agent, money(price, 100) - 100, ld,
                    random.choice(["expired", "withdrawn"]))

# ------------------------------------------------------------- write CSV
os.makedirs(OUT, exist_ok=True)


def write(name, header, rows):
    with open(os.path.join(OUT, name + ".csv"), "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(header)
        w.writerows(rows)
    print("%-9s %4d rows" % (name, len(rows)))


write("agent", ["agent_id", "first_name", "last_name", "phone", "email", "hire_date"], agents)
write("buyer", ["buyer_id", "first_name", "last_name", "phone", "email"], buyers)
write("seller", ["seller_id", "first_name", "last_name", "phone", "email"], sellers)
write("property", ["property_id", "street", "city", "state", "zip", "school_district",
                   "bedrooms", "bathrooms", "sq_ft", "year_built", "has_pool", "image"],
      properties)
write("listing", ["listing_id", "property_id", "seller_id", "agent_id", "list_price",
                  "list_date", "status"], listings)
write("sale", ["sale_id", "listing_id", "buyer_id", "selling_agent_id", "buyer_agent_id",
               "sale_price", "sale_date"], sales)
