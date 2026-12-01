# ShopFast  Data Retention Policy (draft)

**Version:** 0.1 · **Owner:** __ (Data Owner / Head of Data) · **Approved by DPO on:** __ · **Review:** every 12 months, and after any new law, new system or incident

## 1. Purpose and scope
GDPR art. 5.1.e (*storage limitation*): personal data is kept no longer than needed for the purpose it was collected for. Keeping data "just in case" increases the impact of a leak (CTP 4, Ex 3) and the cost of every access or erasure request (Ex 4).

This policy says, for each data category, **how long** we keep it, **from which event** the clock starts, **why**, and **what happens at the end**. It is applied by automated purge jobs, not by memory.

**Scope:** every system holding ShopFast customer data  PostgreSQL `raw` and `analytics` schemas, dbt DuckDB file and marts, ML feature tables, CSV exports and OpenRefine projects, the emailing tool, application logs and database backups. Copies inherit the retention period of their source: a copy may never live longer than the original.

## 2. Retention schedule
| Data category | Example tables | Retention period | Starts from | Legal or business reason | Action at the end (delete / anonymise / archive) |
|---|---|---|---|---|---|
| Customer account | raw.customers, analytics.customers | 3 years | Last activity of the customer (last order, login or contact) | Contract (art. 6.1.b) while the customer is active; 3 years afterwards = CNIL guideline for the end of the commercial relationship | **Anonymise**: identity, contact, birth date, address → NULL; row kept as a shell (country, tier) so orders still join |
| Orders & invoices | raw.orders, raw.payments | 10 years (`card_last4`: 13 months) | End of the financial year of the order (`card_last4`: payment date) | Legal obligation (art. 6.1.c): accounting records, Code de commerce L123-22. `card_last4` only needed for disputes / chargebacks (CNIL: 13 months) | Orders/payments: **delete** after 10 years. `card_last4`: **set to NULL** after 13 months |
| Support tickets | raw.support_tickets | 3 years | Ticket closed | Contract / after-sales service; covers repeat complaints and warranty questions | **Delete** (free text cannot be reliably anonymised: Presidio misses some PII, Ex 1B). Redacted copy only if needed for statistics |
| Marketing lists | raw.marketing_campaign_export, emailing tool | Campaign exports: 30 days. Audience: 3 years | Export: date of the campaign. Audience: last contact from the customer (click, order) | Consent (art. 6.1.a), withdrawable anytime; CNIL: 3 years without contact for prospects | **Delete** export after the campaign; remove from audience after 3 years or immediately on withdrawal / objection (art. 21) |
| Analytics aggregates | marts (sales per country × month) | Unlimited if anonymous; otherwise same as source | Creation | Business reporting. Anonymous data is out of GDPR scope **only if** groups ≥ 10 people (Ex 3, k-anonymity) and no id / hash | **Keep** if k ≥ 10; pseudonymised features (salted hash, Ex 2): **delete/rebuild** with the source |
| Logs & backups | App and DB access logs, `pg_dump` backups, governance.erasure_log | Access logs: 12 months. Backups: 30 days rolling. Erasure & purge logs: 5 years | Log line written / backup taken / action logged | Security and incident investigation (CNIL: 6–12 months for logs); backups for disaster recovery only; erasure/purge logs = proof of compliance (accountability, art. 5.2), contain no personal data | Logs: **delete**. Backups: **overwritten** by rotation; if a backup is restored, erasures and purges are **replayed** from the logs before use |

## 3. Legal hold
A legal hold **suspends** a scheduled deletion for a defined set of data when we have a legal reason to keep it longer:
- a dispute or lawsuit with the customer (e.g. unpaid order, chargeback, complaint to a court or consumer body),
- a tax or accounting audit, a CNIL inspection,
- a written request from police or a judge.

**Who decides:** the DPO together with the Legal team. A business team cannot place a hold on its own.

**How it is recorded:** one row in `governance.legal_hold`  hold id, scope (table + filter, e.g. orders of a given customer id), reason category (dispute / audit / authority), reference of the case, requested by, approved by, start date, **review date (max 6 months)**, end date. The reason column contains no personal details.

**How it works:** every purge job reads `governance.legal_hold` and skips the rows in scope, logging "skipped  hold id X". Holds are reviewed at their review date and lifted as soon as the case is closed; the normal deletion then runs at the next purge. A legal hold never blocks an erasure request silently: the customer is told what is kept and why (art. 17.3.e).

## 4. Roles (RACI)
R = Responsible (does it), A = Accountable (decides, signs), C = Consulted, I = Informed

| Activity | Data Owner (business) | DPO | Legal | Data Steward | Data Custodian (data engineer) | Security / IT ops |
|---|---|---|---|---|---|---|
| Define retention periods per category | **A** | C | C | R | C | I |
| Approve the policy | A | **R** (approval) | C | I | I | I |
| Implement the purge jobs (SQL / dbt / schedule) | I | I |  | C | **R/A** | C |
| Run the purge (monthly, automated) | I | I |  | I | **R/A** | C (backups, logs) |
| Check it was applied (monthly report, audits) | I | **A** |  | **R** | C | C |
| Place / lift a legal hold | I | **A** | R | I | C (applies it) |  |
| Review the policy yearly | **A** | R | C | R | C | C |

## 5. Evidence
To prove the policy is applied (accountability, GDPR art. 5.2):
- `governance.purge_log`: one line per purge run and table  job name, table, action (delete / anonymise), rule applied, rows affected, rows skipped for legal hold, run by, timestamp. **No personal data**, same design as `governance.erasure_log` (Ex 4).
- `governance.legal_hold`: history of every hold with its approval and review dates.
- Monthly check queries (owned by the Data Steward), each expected to return 0:
  - customers inactive for more than 3 years still identifiable (`email IS NOT NULL`),
  - support tickets closed more than 3 years ago,
  - payments older than 13 months with `card_last4 IS NOT NULL`,
  - campaign exports older than 30 days.
- Monthly report to the DPO: rows purged per category, holds active, failed jobs and their fix.
- Backup rotation report (oldest backup ≤ 30 days) from IT ops.
- This policy versioned in Git, with the DPO approval date.
