# ShopFast: Data Quality Policy (1 page)

**Version** 1.0 · **Owner** Chief Data Officer · **Approved by the Data Council on** 2 Dec 2026 · **Review** every 12 months

## 1. Purpose
In November 2026 the payments team started sending amounts in cents instead of euros and nothing stopped it, so refunds and net revenue in the Finance report and the Sales dashboard were wrong by a factor of 100. This policy makes sure that the data we use to take decisions has an owner, is tested before it is used and can not change silently.

## 2. Scope
Year 1: only gold data, meaning the datasets used by management, Finance or customers. Today this is orders, payments, customers and the marts built on them (fct_orders, dim_customers) that feed the Sales dashboard, the Finance monthly report and the churn model. Silver data follows the same rules from Q3 2027. Raw data, personal exports and ad hoc analyses are not covered.

## 3. Principles (policy = WHAT, not HOW)
- Every gold dataset has a named Owner and a named Steward.
- Quality rules are written in plain words, approved by the Owner and tested automatically before the data is used.
- A producer that sends gold data publishes a data contract, and a breaking change needs the approval of its consumers.
- Bad data is put in quarantine and fixed at the source, it is never silently deleted or patched in a dashboard.
- Data quality is measured and reported every month to the Data Council.

## 4. Standards (measurable rules that apply everywhere)
| Dimension | Standard | Threshold |
|---|---|---|
| Completeness | Mandatory fields (keys, dates, amounts, status) are filled | at least 99% of rows per field |
| Uniqueness | Primary keys (order_id, payment_id, customer_id) have no duplicates | 100% |
| Validity | Values follow the allowed lists and formats: dates ISO 8601, currency ISO 4217, amounts in EUR with 2 decimals within the range of the contract | at least 99% of rows, 100% for amounts |
| Timeliness | Gold data is refreshed and available every business day | by 07:00 Europe/Paris, at least 98% of loads on time |

## 5. Roles (RACI)
| Activity | Owner | Steward | Custodian | Data Council |
|---|---|---|---|---|
| Define the quality rules and thresholds | A | R | C | I |
| Implement the tests and contracts in code | I | C | A/R | |
| Fix bad data at the source | A | R | C | I |
| Publish the monthly quality scorecard | I | A/R | C | I |
| Approve an exception to this policy | R | C | I | A |

## 6. Incident handling
Severity levels follow the severity column of the CTP 2 quality scorecard.
- Critical (money or legal data wrong in a gold report, like the cents batch): the load is stopped, the on call Custodian is alerted right away and the Owner is told within 1 hour. Fixed before the next load.
- High (a gold rule fails, for example duplicate keys or invalid codes): the rows go to quarantine and the Steward fixes it within 1 business day.
- Medium: a ticket is opened and handled within 1 week.
- Low: reviewed in the monthly quality meeting.

## 7. Procedures
- Data contracts: the payments contract, checked in CI on every pull request (lint, test, breaking)
- GX suites on orders and payments (CTP 2)
- dbt tests and the governance check of the dbt project (CTP 3)
- Erasure runbook and retention policy (CTP 4)

## 8. Exceptions and review
Only the Data Council can grant an exception, asked by the Owner, for 3 months maximum. Each exception is written in the governance register with a reason, an owner and an end date. This policy is reviewed every 12 months or after any Critical incident.
