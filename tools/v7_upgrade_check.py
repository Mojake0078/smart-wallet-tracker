"""Assertions for the v7 upgrade gate.

Two modes, both reading a sqlite file pulled off the emulator:

  old <db>              the database 1.3.0 created on the device must be v6
  compare <before> <after>
                        after installing the merged build over it: v7, same row
                        count, same balances to the piastre, the new columns
                        present, and no legacy row marked as already applied

Kept as a file rather than inline in the workflow so it can be read, run and
argued with outside CI. Lane A wrote the assertions; they are unchanged.
"""
import sqlite3
import sys


def user_version(path):
    con = sqlite3.connect(path)
    try:
        return con.execute('PRAGMA user_version').fetchone()[0]
    finally:
        con.close()


def snapshot(path):
    con = sqlite3.connect(path)
    try:
        version = con.execute('PRAGMA user_version').fetchone()[0]
        balances = dict(con.execute('SELECT last4, balance FROM accounts'))
        rows = con.execute('SELECT COUNT(*) FROM transactions').fetchone()[0]
        columns = [r[1] for r in con.execute('PRAGMA table_info(transactions)')]
        applied = None
        if 'balance_applied' in columns:
            applied = con.execute(
                'SELECT COALESCE(SUM(balance_applied), 0) FROM transactions'
            ).fetchone()[0]
        return version, balances, rows, columns, applied
    finally:
        con.close()


def main(argv):
    if len(argv) == 3 and argv[1] == 'old':
        version = user_version(argv[2])
        print(f'old_on_device_user_version={version}')
        assert version == 6, f'1.3.0 created a v{version} file, expected 6'
        return 0

    if len(argv) == 4 and argv[1] == 'compare':
        before = snapshot(argv[2])
        after = snapshot(argv[3])
        print(f'before version={before[0]} rows={before[2]} balances={before[1]}')
        print(f'after  version={after[0]} rows={after[2]} balances={after[1]} '
              f'applied={after[4]}')
        assert after[0] == 7, f'after upgrade user_version={after[0]}, expected 7'
        assert after[2] == before[2], f'row count changed {before[2]} -> {after[2]}'
        assert after[1] == before[1], f'balances moved {before[1]} -> {after[1]}'
        assert 'balance_applied' in after[3] and 'category_source' in after[3], \
            f'new columns missing: {after[3]}'
        assert after[4] == 0, \
            f'{after[4]} legacy rows were marked applied by the upgrade'
        print('UPGRADE_OK')
        return 0

    print(__doc__)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv))
