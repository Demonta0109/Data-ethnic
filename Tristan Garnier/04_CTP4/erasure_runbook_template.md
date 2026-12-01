# Erasure runbook - request DSAR-2026-014 (Camille Rousseau)

**Received:** Tue 1 Dec 2026, 08:12 (email to privacy@shopfast.example)
**Deadline:** one month from receipt (GDPR art. 12.3) → **1 Jan 2027** (extendable by 2 months only if complex, with notice to the customer before 1 Jan)
**Owner of the decision:** __ (Owner)   **DPO informed on:** 1 Dec 2026 (___, DPO)   **Executed by (custodian):** ___ (Custodian)   **Inventory:** ___ (Steward)

## 1. Identify the person (all accounts!)
The request says "customer 10423", but a customer can have several accounts (other email, typo, re-registration).
We search on every identifier given in the email, normalised (lower/trim), not on the id alone.

| System / table | How we searched | IDs found |
|---|---|---|
| raw.customers | `customer_id = 10423` OR `lower(trim(email))` = camille.rousseau@orange.fr OR (first_name, last_name) = (camille, rousseau) normalised OR phone of account 10423 OR postal code 69003 + same name | **10423** and **11233** (same email, same phone +33 6 12 48 93 27, same address 69003 Lyon; name typed in lower/upper case). NOT 10388 Paulette / 10538 Margot Rousseau: other people |
| raw.marketing_campaign_export | `customer_id` of both accounts OR `lower(trim(email))` = her email | 1 row |
| raw.support_tickets | `customer_id IN (both ids)` + full-text search on "Rousseau" / her email / her phone in message and agent_notes (tickets opened by other people may mention her) | 2 tickets of her own; 0 mentions in other customers' tickets |

Identity check before acting: the request comes from the email address of the account → identity considered verified (art. 12.6: ask for more only if reasonable doubt).

## 2. Inventory of her data (use lineage from CTP 3 + your inventory from the CM 2 lab)
| Where | What | Action: DELETE / ANONYMISE / KEEP | Legal reason if kept | Rows |
|---|---|---|---|---|
| raw.customers | Identity, contact, birth date, address, consent, tier (2 accounts) | ANONYMISE: name, email, phone, birth date, address, city, postal code → NULL; consent → false; row kept as an empty shell so that orders/invoices keep a valid key | - (nothing personal left) | 2 accounts |
| raw.orders | Order dates, status, amounts | KEEP (minimised: only linked to the anonymised id) | Legal obligation, art. 6.1.c + art. 17.3.b: accounting records kept 10 years (French Code de commerce art. L123-22) | 9 orders kept |
| raw.payments | Amounts, card_last4 | KEEP amounts and dates (accounting); ANONYMISE card_last4 → NULL (not needed for accounting) | Same: 10 years accounting | 9 payments (card_last4 removed) |
| raw.support_tickets | Her messages + agent notes (free text: phone, address, IBAN...) | DELETE | - (no legal obligation; no open dispute) | 2 tickets deleted (+0 mentions elsewhere) |
| raw.marketing_campaign_export | Her email in a campaign export | DELETE + stop all campaigns (art. 21 objection) | - | 1 row deleted |
| analytics.* / dbt DuckDB file | Copies of customers / orders, churn features | Same treatment as raw (analytics.customers anonymised, orders kept); dbt DuckDB file and ML features rebuilt from cleaned raw | Same as source | analytics.customers: 2 anonymised; analytics.orders: 9 kept |
| CSV files, exports, OpenRefine projects | customers.csv, marketing_campaign_export.csv, OpenRefine projects, laptop copies | DELETE her lines / delete obsolete exports; ask each team to confirm in writing | - | - |
| Backups and logs | DB backups, application logs | KEEP until normal expiry (not edited, access restricted). If a backup is restored, the erasure is replayed from governance.erasure_log | Technical impossibility of selective deletion; backups expire after ___ days | - |

Invoices: the legal invoice (name + billing address + amounts) is the only identified document kept; it lives in the accounting archive, readable by finance only, deleted after 10 years.

## 3. Execution (SQL file name, date, who)
- File: `erase_10423.sql` - the script finds both accounts itself and aborts if it does not find exactly 2 (protection against erasing the wrong person or re-running it)
- File: - one transaction (BEGIN … COMMIT): if one step fails, nothing is changed.
- Run on: 1 Dec 2026, 10:30 UTC (11:30 Paris) by ___ (custodian), decision by ___ (owner), validated by ___ (DPO).
- Every action is logged in `governance.erasure_log` (request id, table, action, rows affected, who, when) - **no name, email or customer id in the log**.

## 4. Verification (queries proving nothing is left, Presidio re-scan)
- Count of rows still matching her name / email / phone in every table = 0 (queries at the end of erase_10423.sql). **Result: 0 in raw.customers, raw.marketing_campaign_export, raw.support_tickets, raw.payments (card_last4), analytics.customers.**
- `governance.erasure_log` (request DSAR-2026-014) shows 8 lines: DELETE 1 marketing row, DELETE 2 tickets, ANONYMISE 0 mentions in other tickets, ANONYMISE 9 payments (card_last4), KEEP 9 orders, ANONYMISE 2 customers, ANONYMISE 2 analytics customers, KEEP 9 analytics orders. No name, email or customer id in the log.
- Presidio re-scan of support_tickets (presidio_scan.py): no finding containing her name, email or phone.
- analytics rebuilt and the same checks re-run on analytics.*.

## 5. Answer to the customer (5 lines: what was deleted, what is kept and why, until when)
> Dear Ms Rousseau, following your request of 1 December 2026 (GDPR art. 17), we have deleted your two customer accounts' personal data (name, email, phone, address, date of birth), your messages to customer service and your email from all marketing lists; you will receive no more promotional emails.
> We are legally required to keep your invoices and the related order and payment amounts for 10 years (French Code de commerce art. L123-22); they are stored separately, accessible to our accounting team only, and will be deleted at the end of that period.
> Our backups still contain your data until they expire within ___ days; they are not used, and if one were restored, the deletion would be applied again.
> If you have any question, you can contact our DPO at privacy@shopfast.example or lodge a complaint with the CNIL.
> Kind regards, ShopFast Privacy Team
