# Portable wallet backups

Manual export and scheduled backups now write a single `.zip`. `wallet.json` holds the SQLite snapshot in pounds (for example, `25.50` pounds for the stored integer `2550` piastres). Each attached invoice photo is a separate `photos/invoice-….jpg` member containing its original bytes, even if the phone supplied a different image encoding under that name. The ZIP is unencrypted. Keep it somewhere private. Older plain JSON files still restore with the original additive accounts-and-transactions behavior. The new ZIP should be opened by a version that supports this format, not the old JSON paste box.

## Coverage

- Ledger: `accounts`, `account_tails`, `transactions`, `sms_review_queue`, `simulator_transactions`, `custom_categories`, `merchant_rules`, `keywords`.
- Budgets, priorities and goals: `category_budgets`, `budget_priorities`, `budget_alert_log`, `budget_settings`, `subcategory_rules`, `savings_goals`, `savings_deposits`.
- Recurring charges: `subscriptions`, `subscription_dismissals`, `subscription_charges`, `instalment_plans`, `instalment_payments`.
- Obligations: `ora_obligation_marks`, `ora_card_terms`, `ora_gameyas`, `ora_gameya_members`, `ora_loans`, `ora_loan_events`, `ora_splits`, `ora_split_shares`.
- Wealth: `ora_wealth_assets`, `ora_wealth_gold`, `ora_wealth_purchases` (with images), `ora_wealth_settings`, `ora_wealth_snapshots`, `ora_wealth_zakat_choice`.
- Portable metadata in `app_meta`: preferred name, payday, day-close journal and reconciliation journal. `sqlite_sequence` is not a user table; covered tables' high-water marks travel separately, never lowering the destination's sequences.

Optional feature tables go into a ZIP if they exist on the exporting device. Restore creates known missing feature tables from app-owned declarations, never SQL from a file. Existing schemas with integer money convert at the SQLite boundary. A feature whose SQLite columns still declare `REAL` EGP (for example, the queued Wealth store in this stack) retains its stored pound values, while rates and weights keep their own units. The manifest does not expose absolute photo paths. Moving it to a new install remaps the photo path to that install's own invoice folder.

## Deliberate exclusions

`sqlite_stat1` and `sqlite_stat4` are SQLite query-planning state. Any other unclassified table blocks export and fails the schema-policy test until someone records what to do with it. The remaining `app_meta` keys stay on the device: app-lock policy, permission prompts, first-run and changelog prompts, SMS inbox import cursor, migration marker, local scheduler switches/times, and the last backup timestamp/path. These are device state, not financial records. Other unrecognized metadata keys stay local until explicitly reviewed for portability. Android credentials/permissions, crash logs, and the expiring offline input queue are not SQLite user tables and are not exported. Neither are actual device SMS inbox files or the home widget's regenerable snapshot, device-specific confirmation setting, and uncommitted quick-save drafts. On a new install, restore before enabling SMS import or adding new entries to avoid a conflict.

## Restore rules

The full backup restores into an empty ledger or one whose existing covered rows match the ZIP. If a covered row is different or absent from the snapshot, restore stops with no ledger changes; there is no replace mode. Restoring the same ZIP twice adds nothing. Old JSON retains the older additive behavior for compatibility.

Invoice photos must be present and readable on export. Missing/corrupt archive members, invalid paths, and different bytes at an existing local photo path stop the operation. The app writes photos to its own folder before the SQLite transaction commits and cleans up files newly added by failed attempts. It never overwrites an existing different photo. A hard power loss can leave an unreferenced photo, not a committed invoice row whose new photo has not been written. ZIPs from this app use stored members so already-compressed photos need no second compressor; arbitrary re-compressed ZIPs are not supported. The current implementation bounds an archive to 128 MiB, an individual photo to 24 MiB, and the member count to 4,096. Exceeding a bound stops instead of writing an incomplete file.

The acceptance test fills the 35 registered tables, exports a ZIP with a real synthetic JPEG, removes the database and invoice directory, restores, and compares original SQLite rows and photo bytes. It also restores to a different install directory, verifies duplicate restore behavior, and checks conflicts and malformed archives. Android's file picker and Downloads storage still need the normal device CI check.
