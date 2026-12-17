# Proposal: make a piastre/pound mix-up a compile error

Status: proposal only. Not started. Needs his decision, because it touches the
whole money path.

## The problem

`piastres.dart` has two codecs, `piastresFromPounds(num)` and
`poundsFromPiastres(int)`, and both take and return plain `int`/`double`. So an
integer that is already piastres can be passed to a pounds function and nothing
complains: it just multiplies by 100. The schema-20 CHECK catches the writer
half of that (a REAL in a piastre column), but a reader that decodes twice, or
a writer that skips the boundary, produces a wrong number that looks fine.

Three defects shipped this way in the ORA merge and were only caught because
the quick-save test happened to assert a fractional amount:
`surface_quick_save` (writer), `surface_publisher` and `keywords_store`
(readers). Each was silently 100x off; none threw.

## What it would make a compile error

- Passing a piastres value to `formatMoney`, `periodTotals`, `rowPoundsToPiastres`,
  `sumPounds`, `budgets`, `commitments`, `transfer_rules`, `money_truth`,
  `account_cash`, `fee_link` - every one of those is a pounds-domain function.
- Passing a pounds value to raw SQL that expects piastres (the balance shift,
  the migration).
- Returning piastres from a method whose callers are in pounds, and the reverse.

Shape: `extension type const Piastres(int value)` and
`extension type const Pounds(double value)`, with the codecs becoming the only
bridge. `ledgerMoneyColumns` stays as is; `insertPounds`/`queryPounds` become
the only places that cross.

## Rough size

- `lib/piastres.dart` and `lib/money_storage.dart`: rewrite, small.
- About 110 boundary call sites (78 in `main.dart`, 22 in
  `ora/obligations/store.dart`, the rest spread over 6 files) would need to name
  which unit they mean. Most are mechanical; the ones in `main.dart`'s import
  and account-sync paths are the ones that need thought, because they work in
  piastres on purpose.
- About 15 pounds-domain rule functions and their callers.
- Tests that read raw columns (`balanceOf` in the quick-save test, the
  keywords test) would need to say which unit they read.

Estimate: a day of mechanical work plus a careful review of the import and
account-sync paths, and its own gate run.

## What it would not catch

- A value that is the right unit but the wrong number: a wrong rounding rule, a
  missing row, a double-counted transaction.
- Unit mistakes that cross a boundary we do not type, such as the JSON files
  (`_piastres` keys) and the widget's JSONL queue. Those need the key naming
  they already use, plus tests.
- Anything inside raw SQL strings. `SUM(amount)` is still piastres by
  convention, and the type system cannot see into the string.
