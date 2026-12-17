CREATE TABLE accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            bank_name TEXT NOT NULL,
            account_type TEXT NOT NULL,
            last4 TEXT NOT NULL,
            balance REAL NOT NULL,
            closed_at TEXT,
            wallet_number TEXT,
            credit_limit REAL,
            statement_day INTEGER,
            due_day INTEGER,
            legacy_available INTEGER NOT NULL DEFAULT 0
          );

CREATE TABLE account_tails (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL,
        tail TEXT NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE(account_id, tail)
      );

CREATE INDEX account_tails_account ON account_tails(account_id);

CREATE TABLE custom_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        icon_code INTEGER,
        parent TEXT,
        created_at TEXT NOT NULL
      );

CREATE TABLE app_meta (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      );

CREATE TABLE sms_review_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        message_key TEXT NOT NULL UNIQUE,
        sender TEXT NOT NULL,
        body TEXT NOT NULL,
        received_at TEXT,
        created_at TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        dismiss_reason TEXT,
        resolved_at TEXT
      );

CREATE TABLE merchant_rules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        merchant_key TEXT NOT NULL UNIQUE,
        category TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );

CREATE TABLE keywords (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      word TEXT NOT NULL UNIQUE,
      meaning TEXT NOT NULL,
      account_id INTEGER,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    );

CREATE TABLE category_budgets (
        category_id TEXT PRIMARY KEY,
        monthly_limit REAL NOT NULL,
        updated_at TEXT
      );

CREATE TABLE subscriptions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        merchant_key TEXT NOT NULL UNIQUE,
        label TEXT NOT NULL,
        amount REAL NOT NULL,
        cadence_days INTEGER NOT NULL,
        next_due_at TEXT,
        created_at TEXT NOT NULL
      , mark TEXT, billing_day INTEGER, enabled INTEGER NOT NULL DEFAULT 1, color_index INTEGER NOT NULL DEFAULT 0, reminder_enabled INTEGER NOT NULL DEFAULT 0, reminder_days_before INTEGER NOT NULL DEFAULT 2);

CREATE TABLE subscription_dismissals (
        merchant_key TEXT PRIMARY KEY,
        dismissed_at TEXT
      );

CREATE TABLE instalment_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        provider_name TEXT NOT NULL,
        provider_mark TEXT NOT NULL,
        monthly_amount REAL NOT NULL,
        instalment_count INTEGER NOT NULL,
        paid_count INTEGER NOT NULL DEFAULT 0,
        start_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'active',
        purchase_price REAL,
        down_payment REAL,
        financed_amount REAL,
        rate_percent REAL,
        category_id TEXT,
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        reminder_days_before INTEGER NOT NULL DEFAULT 2,
        color_index INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      );

CREATE TABLE instalment_payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL,
        instalment_index INTEGER NOT NULL,
        paid_at TEXT NOT NULL,
        amount REAL NOT NULL
      );

CREATE INDEX instalment_payments_plan
      ON instalment_payments(plan_id, instalment_index);

CREATE TABLE subscription_charges (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subscription_id INTEGER NOT NULL,
        transaction_id INTEGER NOT NULL UNIQUE,
        amount REAL NOT NULL,
        expected_amount REAL NOT NULL,
        status TEXT NOT NULL,
        charged_at TEXT NOT NULL,
        created_at TEXT NOT NULL
      );

CREATE INDEX subscription_charges_sub
      ON subscription_charges(subscription_id, charged_at);

CREATE TABLE transactions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            account_id INTEGER,
            title TEXT NOT NULL,
            type TEXT NOT NULL,
            amount REAL NOT NULL,
            category TEXT NOT NULL,
            raw_sms TEXT NOT NULL,
            source_sender TEXT,
            received_at TEXT,
            dedupe_key TEXT UNIQUE,
            created_at TEXT NOT NULL,
            manual_account_choice INTEGER NOT NULL DEFAULT 0,
            sync_balance_excluded INTEGER NOT NULL DEFAULT 0,
            category_rule TEXT,
            account_tail TEXT,
            counterparty TEXT,
            reference TEXT,
            keyword_word TEXT
          );

CREATE TABLE simulator_transactions (
        transaction_id INTEGER PRIMARY KEY,
        ever_linked INTEGER NOT NULL CHECK (ever_linked IN (0, 1))
      );

CREATE TRIGGER simulator_transaction_linked
      AFTER UPDATE OF account_id ON transactions WHEN NEW.account_id IS NOT NULL
      BEGIN
        UPDATE simulator_transactions SET ever_linked = 1 WHERE transaction_id = NEW.id;
      END;

CREATE TRIGGER simulator_transaction_deleted
      AFTER DELETE ON transactions
      BEGIN
        DELETE FROM simulator_transactions WHERE transaction_id = OLD.id;
      END;
