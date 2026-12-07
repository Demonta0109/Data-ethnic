# Reply to the payments team: how to ship cents safely

1. Your PR replaces amount (euros) by amount_cents (integer cents), so datacontract breaking blocks it with "ERROR Removed property amount" and exit code 1, because fct_orders and the Finance report still read amount in euros. On top of that it is numbered 1.1.0 while it is a breaking change, and its quality rules still query amount.
2. Version 1.1.0, shipped on 14 Dec 2026: keep amount in euros exactly like today and add amount_cents as a new optional integer field filled in parallel. This is not breaking so the CI lets it through.
3. In the same release, amount is marked as deprecated in its description and the consumers (data team for fct_orders, Finance) have until 31 Jan 2027 to switch to amount_cents. During this period we add a check that amount_cents = amount * 100 on every row.
4. Version 2.0.0, on 1 Mar 2027 after the February closing: remove amount, make amount_cents required and move the two quality rules to amount_cents (max 200000 per payment, average between 5000 and 50000).
5. The 2.0.0 PR must be approved by payments-team and finance-data as written in CODEOWNERS, and the lint, test and breaking steps of the CI must be green before it is merged.
