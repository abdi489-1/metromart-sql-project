"""
MetroMart Nairobi - synthetic multi-table retail dataset (v2)

Everything here is SIMULATED. Brand names and base prices come from your
original script; the price changes, seasonality and the CBD decline are
assumptions made for practice, not real market data.

Tables written to ./metromart_data/:
  branches.csv           branch_id, branch_name, area
  products.csv           product_id, product_name, category
  product_price_history  price_id, product_id, effective_date, unit_cost_kes, selling_price_kes
  customers.csv          customer_id, signup_date, home_branch_id, area_raw   (area_raw is messy)
  transactions.csv       transaction_id, sale_date, branch_id, customer_id, payment_method (messy)
  transaction_items.csv  line_id, transaction_id, product_id, quantity, unit_price_kes

Planted problems for you to find / clean with SQL:
  - ~25% of transactions have a blank customer_id (anonymous walk-ins)
  - messy payment_method spellings (mpesa, M-Pesa, MPESA)
  - messy customers.area_raw (casing, stray spaces)
  - ~1.5% exact duplicate rows in transactions, ~1% in transaction_items
  - ~0.5% of item lines with quantity = -1 (system glitch)
  - a gradual sales decline at one branch late in the period (find which, and when it starts)
"""
import csv
import os
import random
from datetime import date, timedelta

random.seed(42)
OUT = "metromart_data"
os.makedirs(OUT, exist_ok=True)

# ---------- reference data ----------
branches = [  # (id, name, area, sales weight)
    (1, "Westlands", "Westlands", 1.3),
    (2, "Kilimani", "Kilimani", 1.1),
    (3, "CBD", "Nairobi CBD", 1.2),
    (4, "Thika Road", "Thika Road", 1.0),
    (5, "Ruaka", "Ruaka", 0.8),
]

# (id, name, category, base_cost, base_price, popularity_weight)
products = [
    (1, "Dola Maize Meal 2kg", "Staples", 162, 177, 10),
    (2, "Kabras Sugar 2kg", "Staples", 248, 270, 9),
    (3, "Dola Cooking Oil 1L", "Staples", 350, 383, 8),
    (4, "Brookside Milk 500ml", "Dairy", 63, 75, 9),
    (5, "Blue Band Margarine 500g", "Dairy", 230, 275, 5),
    (6, "Baraka Chai Tea 500g", "Beverages", 145, 184, 7),
    (7, "Afia Mango Juice 1L", "Beverages", 160, 210, 6),
    (8, "Morning Fresh Dishwash 750ml", "Household", 210, 299, 4),
    (9, "Rush Multipurpose Cleaner 1L", "Household", 155, 224, 4),
    (10, "Fresh & Cool Body Lotion 400ml", "Personal Care", 175, 260, 3),
]

# Simulated price changes. Cost moves first, shelf price follows with a lag,
# so margins squeeze and recover - good material for margin analysis.
price_change_dates = [date(2025, 7, 1), date(2026, 2, 1)]
price_history = []  # price_id, product_id, effective_date, cost, price
price_id = 1
for pid, _, _, cost0, price0, _ in products:
    cost, price = cost0, price0
    price_history.append([price_id, pid, date(2025, 1, 1).isoformat(), cost, price])
    price_id += 1
    for d in price_change_dates:
        cost = round(cost * random.uniform(0.95, 1.12))
        # shelf price follows cost but only partly, so margin shifts
        price = round(price * random.uniform(0.98, 1.09))
        if price <= cost:
            price = cost + 5
        price_history.append([price_id, pid, d.isoformat(), cost, price])
        price_id += 1


def price_on(pid, d):
    """Latest shelf price effective on or before date d."""
    rows = [r for r in price_history if r[1] == pid and r[2] <= d.isoformat()]
    return rows[-1][4]


# precompute price lookup per product per change window for speed
price_lookup = {}
for pid, *_ in products:
    price_lookup[pid] = [(r[2], r[4]) for r in price_history if r[1] == pid]


def fast_price(pid, d):
    iso = d.isoformat()
    p = None
    for eff, price in price_lookup[pid]:
        if eff <= iso:
            p = price
    return p


# ---------- customers ----------
areas_clean = ["Westlands", "Kilimani", "CBD", "Thika Road", "Ruaka", "Kasarani", "Embakasi", "Rongai"]
customers = []
customers_by_branch = {b[0]: [] for b in branches}
for i in range(1, 1201):
    cid = f"CUST-{i:04d}"
    signup = date(2024, 1, 1) + timedelta(days=random.randint(0, 730))  # up to end of 2025
    home_branch = random.choices([b[0] for b in branches], weights=[b[3] for b in branches])[0]
    area = random.choice(areas_clean)
    if random.random() < 0.06:
        area = random.choice([area.lower(), f" {area} ", area.upper()])
    customers.append([cid, signup.isoformat(), home_branch, area])
    customers_by_branch[home_branch].append((cid, signup))
all_customers = [(c[0], date.fromisoformat(c[1])) for c in customers]

# ---------- transactions ----------
payment_methods = ["M-PESA", "Card", "Cash"]
payment_weights = [0.65, 0.20, 0.15]
product_ids = [p[0] for p in products]
product_w = [p[5] for p in products]


def pick_products(k):
    pool, w, chosen = product_ids[:], product_w[:], []
    for _ in range(k):
        i = random.choices(range(len(pool)), weights=w)[0]
        chosen.append(pool.pop(i))
        w.pop(i)
    return chosen


def pick_customer(branch_id, d):
    """60% of the time a customer from the branch's own base; must have signed up already."""
    for _ in range(6):
        pool = customers_by_branch[branch_id] if random.random() < 0.6 else all_customers
        cid, signup = random.choice(pool)
        if signup <= d:
            return cid
    return ""


start_date, end_date = date(2025, 1, 1), date(2026, 11, 30)
decline_start = date(2026, 8, 15)  # CBD decline begins, ramping up over ~100 days
tx_rows, item_rows = [], []
txn_counter, line_counter = 100001, 1

for offset in range((end_date - start_date).days + 1):
    d = start_date + timedelta(days=offset)
    payday = d.day >= 28 or d.day <= 5
    base = random.randint(16, 24) if payday else random.randint(10, 16)
    # assumed seasonality: December shopping bump, January back-to-school bump
    season = 1.25 if d.month == 12 else 1.10 if d.month == 1 else 1.0
    n_txns = round(base * season)

    for _ in range(n_txns):
        b = random.choices(branches, weights=[x[3] for x in branches])[0]
        branch_id = b[0]

        if branch_id == 3 and d >= decline_start:
            p_skip = 0.45 * min(1.0, (d - decline_start).days / 100)
            if random.random() < p_skip:
                continue

        n_items = random.choices([1, 2, 3, 4, 5], weights=[0.35, 0.30, 0.20, 0.10, 0.05])[0]
        cust = "" if random.random() < 0.25 else pick_customer(branch_id, d)

        pay = random.choices(payment_methods, weights=payment_weights)[0]
        if pay == "M-PESA" and random.random() < 0.06:
            pay = random.choice(["mpesa", "M-Pesa", "MPESA"])

        tid = f"TXN-{txn_counter}"
        tx = [tid, d.isoformat(), branch_id, cust, pay]
        tx_rows.append(tx)
        if random.random() < 0.015:
            tx_rows.append(tx.copy())  # exact duplicate header

        for pid in pick_products(n_items):
            if payday:
                qty = random.choices([1, 2, 3, 4, 5], weights=[0.25, 0.30, 0.25, 0.12, 0.08])[0]
            else:
                qty = random.choices([1, 2, 3], weights=[0.60, 0.30, 0.10])[0]
            if random.random() < 0.005:
                qty = -1
            line = [line_counter, tid, pid, qty, fast_price(pid, d)]
            item_rows.append(line)
            if random.random() < 0.01:
                item_rows.append(line.copy())  # exact duplicate line
            line_counter += 1
        txn_counter += 1


# ---------- write files ----------
def write(name, header, rows):
    with open(os.path.join(OUT, name), "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)
    print(f"{name}: {len(rows)} rows")


write("branches.csv", ["branch_id", "branch_name", "area"], [[b[0], b[1], b[2]] for b in branches])
write("products.csv", ["product_id", "product_name", "category"], [[p[0], p[1], p[2]] for p in products])
write("product_price_history.csv",
      ["price_id", "product_id", "effective_date", "unit_cost_kes", "selling_price_kes"], price_history)
write("customers.csv", ["customer_id", "signup_date", "home_branch_id", "area_raw"], customers)
write("transactions.csv", ["transaction_id", "sale_date", "branch_id", "customer_id", "payment_method"], tx_rows)
write("transaction_items.csv", ["line_id", "transaction_id", "product_id", "quantity", "unit_price_kes"], item_rows)
