"""CTP 4 - Exercise 3 STARTER: pseudonymisation is not anonymisation.
Part A: an UNSALTED hash of an email can be reversed by anyone who has a list of emails.
Part B: k-anonymity of a 'harmless' export (postal code + birth year + tier).
"""
import hashlib, hmac
import pandas as pd

c = pd.read_csv("../shopfast-kit/data/customers.csv", dtype=str).drop_duplicates()
c["email"] = c["email"].str.strip().str.lower()
c = c[c["email"].notna()]

# ---------- Part A ----------
c["email_sha256"] = c["email"].map(lambda e: hashlib.sha256(e.encode()).hexdigest())          # what a junior engineer ships
# TODO A1: create c["email_hmac"] with hmac.new(SECRET, email, hashlib.sha256) - SECRET is a key kept outside Git
# The key is NOT in the code / Git: it lives in 04_CTP4/.env (ignored by .gitignore), loaded with python-dotenv.

import os
from dotenv import load_dotenv
load_dotenv()
SECRET = os.environ["SHOPFAST_HMAC_KEY"].encode()
c["email_hmac"] = c["email"].map(lambda e: hmac.new(SECRET, e.encode(), hashlib.sha256).hexdigest())

leaked = pd.read_csv("../shopfast-kit/data/marketing_campaign_export.csv", dtype=str)  # attacker has a list of emails
lookup = {hashlib.sha256(e.strip().lower().encode()).hexdigest(): e for e in leaked["email"].dropna()}
reid_plain = c["email_sha256"].map(lookup).notna().sum()
print(f"Part A - re-identified with a list of {len(lookup)} emails: plain SHA-256 = {reid_plain}")

# TODO A2: try the same attack on email_hmac. How many people can the attacker re-identify now? Why?
# The attacker does exactly the same thing: hash every leaked email and look it up. He does not know SECRET,
# so the best he can do is plain SHA-256 (or HMAC with a guessed key).
reid_hmac = c["email_hmac"].map(lookup).notna().sum()
guessed_keys = [b"", b"secret", b"shopfast", b"supersecretkey", b"password"]
lookup_guess = {hmac.new(k, e.strip().lower().encode(), hashlib.sha256).hexdigest(): e
                for k in guessed_keys for e in leaked["email"].dropna()}
reid_hmac_guess = c["email_hmac"].map(lookup_guess).notna().sum()
print(f"Part A - same attack on HMAC: {reid_hmac} re-identified "
      f"({reid_hmac_guess} even when trying {len(guessed_keys)} guessed keys)")

# ---------- Part B ----------
import re
c["birth_year"] = c["birth_date"].map(lambda v: int(re.search(r"(\d{4})", str(v)).group(1)) if re.search(r"(\d{4})", str(v)) else None)
qi = ["postal_code", "birth_year", "loyalty_tier"]          # quasi-identifiers of a 'harmless' export
k = c.groupby(qi)["customer_id"].transform("count")       # k = size of the group each row belongs to
print(f"Part B - {int((k == 1).sum())} of {len(c)} rows are unique (k=1) on {qi}")


def k_report(df, cols, label, k_min=5):
    """Compute k for every row on `cols` and print a short summary."""
    k = df.groupby(cols, dropna=False)["customer_id"].transform("count")
    print(f"Part {label} - {int((k == 1).sum())} of {len(df)} rows are unique (k=1), "
          f"{int((k < k_min).sum())} have k<{k_min} on {cols}")
    return k

c["loyalty_tier"] = c["loyalty_tier"].str.strip().str.lower().replace({"platinium": "platinum"})
COUNTRY = {"fr": "FR", "france": "FR", "fra": "FR", "de": "DE", "deu": "DE", "germany": "DE", "allemagne": "DE",
           "be": "BE", "bel": "BE", "belgium": "BE", "belgique": "BE", "es": "ES", "spain": "ES", "espagne": "ES"}
c["country_n"] = c["country"].str.strip().str.lower().map(COUNTRY).fillna("UNKNOWN")
c["postal_code"] = c["postal_code"].str.strip().str.zfill(5)
k_report(c, qi, "B (cleaned)")

# TODO B1: generalise - postal code -> 2-digit department, birth year -> decade. Recompute k. Enough?
c["department"] = c["postal_code"].str[:2]
c["birth_decade"] = (c["birth_year"] // 10 * 10).astype("Int64")
k_b1 = k_report(c, ["department", "birth_decade", "loyalty_tier"], "B1")

# TODO B2: generalise more (country instead of department) until k >= 5 for most rows
qi_b2 = ["country_n", "birth_decade", "loyalty_tier"]
k_b2 = k_report(c, qi_b2, "B2")

# TODO B3: suppress (remove) the remaining rows with k < 5. How many rows did you lose? Is the export still useful?
export = c.loc[k_b2 >= 5, qi_b2]
lost = len(c) - len(export)
print(f"Part B3 - suppressed {lost} of {len(c)} rows with k<5 ({lost / len(c):.1%}): "
      f"export of {len(export)} rows, min k = {export.groupby(qi_b2).size().min()}")
export.to_csv("customers_export_k5.csv", index=False)