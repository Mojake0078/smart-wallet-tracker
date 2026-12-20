# Fixes and Development Report — Smart Wallet

[النسخة العربية](README.ar.md) · [Project home](README.md)

> **Verification status:** Focused parser/financial-integrity tests and the full Flutter test suite passed in the latest CI run. The Android Release APK build and artifact upload also passed. The emulator check for installation, launch, and SMS flow is still running/awaiting review; this report is not final approval for real-world financial use.

## 1. Financial data integrity

### Atomic transaction processing
- Duplicate detection, transaction insertion, account matching, and balance update now run inside one SQLite transaction.
- This prevents the database from being left in a partially updated state if one step fails.

### Bank-account matching
- The assumption that an account's last four digits are globally unique across all banks was removed.
- Matching considers candidate accounts together with the bank identity and last four digits.
- If no unambiguous match exists, no account balance is changed.
- Bank aliases such as CIB and BM are covered, and destructive replacement behavior that could overwrite an existing account was avoided.

### Balance vs. available credit
- `newAvailableCredit` is kept separate from `newBalance`.
- The Arabic term “available” in a credit-card message is interpreted as available credit, not as the account's cash balance.
- Tests were added for balance and credit-limit semantics.

### Duplicate protection
- Duplicate keys now account for the sender and event time, rather than relying on message text alone.
- The duplicate-detection window is scoped to the sender and event time (90 seconds).
- Older records without sender metadata use a conservative exact-body fallback.

## 2. SMS reception and import

- Android writes incoming messages to a JSONL file in the app-private storage area.
- Import uses a take/acknowledge flow: messages are moved to a pending queue and are acknowledged only after the batch has been processed.
- If processing stops before acknowledgement, the pending messages can be retried.
- Malformed or unreadable rows are skipped so one bad message does not block the entire batch.
- The processing path preserves sender metadata and the original received timestamp to support matching, deduplication, and transaction history.

## 3. Backup and restore

- Restore builds a mapping between old and current account IDs.
- Restored transactions are remapped to the corresponding current accounts.
- SMS source metadata, timestamps, and deduplication keys are preserved.

## 4. Quality and compatibility checks

- Focused parser and financial-integrity tests passed in the latest CI run.
- The full Flutter test suite passed in the latest CI run.
- Android Release APK build and artifact upload passed.
- Coverage includes duplicate last-four account numbers across different banks, available-credit handling, Arabic/Persian numerals, and identical message bodies from different senders.
- **Merge rule:** a merge into `main` only counts against a CI run that **completed on the same commit** (not a cancelled or skipped run), and any green reported is labelled with the run's `DEVICE: RAN` or `DEVICE: SKIPPED` line.
- **Emulator verification is not yet signed off:** installation, app launch, SMS import, balance correctness, duplicate prevention, and the resulting logs/screenshots still need confirmation.

## 5. Expected user benefits

- Lower risk of recording the same SMS transaction more than once.
- Lower risk of applying a transaction to the wrong account when account suffixes overlap.
- No balance mutation when account matching is ambiguous.
- Clear separation between cash balance and available credit.
- More resilient SMS import when processing is interrupted or a malformed row is encountered.
- More accurate transaction-to-account links after backup restoration.

## Scope and limitations

This report documents the code changes and checks listed above. Passing unit/widget tests or building an APK does not certify the app for financial use or prove complete support for every bank. Complete the emulator verification and perform a controlled test on a physical Android device before relying on it for real finances.
