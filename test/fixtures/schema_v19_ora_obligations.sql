CREATE TABLE ora_obligation_marks (
        kind TEXT NOT NULL,
        source_id INTEGER NOT NULL,
        period_key TEXT NOT NULL,
        amount REAL NOT NULL,
        paid_at TEXT NOT NULL,
        PRIMARY KEY (kind, source_id, period_key)
      );

CREATE TABLE ora_card_terms (
        account_id INTEGER PRIMARY KEY,
        due_day INTEGER,
        statement_day INTEGER,
        minimum_due REAL,
        reminder_days_before INTEGER NOT NULL DEFAULT 2,
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        updated_at TEXT
      );

CREATE TABLE ora_gameyas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        share_amount REAL NOT NULL,
        monthly_day INTEGER NOT NULL,
        start_month TEXT NOT NULL,
        admin_name TEXT NOT NULL,
        stopped_at TEXT,
        created_at TEXT NOT NULL
      );

CREATE TABLE ora_gameya_members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        gameya_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        shares INTEGER NOT NULL DEFAULT 1,
        position INTEGER NOT NULL DEFAULT 0
      );

CREATE TABLE ora_loans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person TEXT NOT NULL,
        principal REAL NOT NULL,
        my_share REAL NOT NULL,
        note TEXT,
        opened_at TEXT NOT NULL,
        closed_at TEXT
      );

CREATE TABLE ora_loan_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        loan_id INTEGER NOT NULL,
        kind TEXT NOT NULL,
        amount REAL NOT NULL,
        at TEXT NOT NULL,
        note TEXT
      );

CREATE TABLE ora_splits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        total REAL NOT NULL,
        payer TEXT NOT NULL,
        reference TEXT NOT NULL,
        created_at TEXT NOT NULL,
        shared_at TEXT,
        shared_with TEXT
      );

CREATE TABLE ora_split_shares (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        split_id INTEGER NOT NULL,
        person TEXT NOT NULL,
        amount REAL NOT NULL,
        paid INTEGER NOT NULL DEFAULT 0,
        paid_at TEXT
      );
