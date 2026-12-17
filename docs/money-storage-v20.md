# Ledger storage: schema 20

SQLite stores ledger money as signed integer piastres: EGP 25.50 is 2550. Currency and existing classification rules do not change. Rate percentages, progress ratios and forecast averages are not stored money; their existing units do not change.

## Upgrading in place

The app still opens `smart_wallet_egypt_approved.db`. After the existing migrations (if any), its schema-20 open runs one SQLite transaction. The upgrade copies the affected tables in batches, with their IDs, defaults, indexes, guards, unique keys, and AUTOINCREMENT high-water marks. It does not reimport or reclassify SMS, net account balances against transaction history, or change simulator markers. An interrupted or failed upgrade rolls back rather than leaving a half-converted ledger. The old APK cannot open a schema-20 database as schema 19. Keep an untouched pre-upgrade database or device snapshot for rollback; the existing user-facing JSON export does not include every feature's data.

The conversion uses the shortest decimal representation of each v19 SQLite value. It rounds once to the nearest piastre; exact halves go away from zero. Thus 0.005 becomes 1, 1234.565 becomes 123457, -0.005 becomes -1, and NULL remains NULL. A value with more than two decimals loses only the sub-piastre fraction under that rule. A non-numeric, non-finite or out-of-range value aborts the upgrade rather than being replaced with zero or silently clamped. Already-binary values with no exact decimal half are rounded according to the decimal value that is actually stored, not a guessed original input.

## Reading and writing money

- `DatabaseService.database` and raw SQL use piastres for the monetary columns in `ledgerMoneyColumns`. Pass integer piastres to arithmetic SQL. `SUM(amount)` is a piastre total. Integer declared types have checks so fractional values cannot silently become REAL again.
- Existing presentation, CSV and portable JSON backup contracts use pounds. Use explicit `queryPounds`/`rawQueryPounds` and `insertPounds`/`updatePounds` at those boundaries. Do not convert an already-piastres integer with a pounds writer.
- Use `formatPiastres` for integers. Existing pound callers retain `formatMoney`. Ledger balance changes, exact totals, transfer pairing and budget comparisons use piastre arithmetic before presentation. Presentation-only ratios and projections can still use fractions.

ORA offline entry drafts and reconciliation snapshots write integers under explicit `_piastres` keys. Existing pounds records remain readable and are normalized when used; reconciliation JSON is rewritten in the new form on its next save. Portable exports are unchanged.

The first fixture is schema 19 from the `test-menu-1.12.0-1012000` tag (`4a4a2c3`). Its core DDL matches the ORA port base (`0dd9660`); the extra fixture covers the lazy obligations schema shipped on that base. Release should still run the full CI gate and an in-place Android upgrade on a synthetic copy before putting an APK on a device with real data.
