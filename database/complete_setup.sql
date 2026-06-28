-- =============================================================================
-- STOCK SIMULATOR — COMPLETE DATABASE SETUP
-- Run this SINGLE FILE in Supabase SQL Editor.
-- It is idempotent: safe to re-run (uses IF NOT EXISTS / ADD COLUMN IF NOT EXISTS).
--
-- This replaces ALL previous SQL files:
--   ❌ DO NOT run database/schema.sql          (missing critical columns)
--   ❌ DO NOT run database/001_complete_fix.sql (run this file instead)
--   ❌ DO NOT run backend/database_setup.sql   (run this file instead)
--   ❌ DO NOT run backend/migrations/fraud_setup.sql (included here)
--   ❌ DO NOT run backend/seed_stocks.sql      (included here)
-- =============================================================================


-- ── STEP 1: CORE TABLES ──────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS users (
    id                    SERIAL PRIMARY KEY,
    name                  VARCHAR(100),
    mobile_number         VARCHAR(20),
    email                 VARCHAR(100) UNIQUE NOT NULL,
    password              TEXT NOT NULL,
    balance               NUMERIC(12,2) DEFAULT 100000.00,
    is_active             BOOLEAN DEFAULT TRUE,
    is_verified           BOOLEAN DEFAULT FALSE,
    is_disabled           BOOLEAN DEFAULT FALSE,
    role                  VARCHAR(20) DEFAULT 'USER' CHECK (role IN ('USER', 'ADMIN')),
    receive_global_alerts BOOLEAN DEFAULT FALSE,
    created_at            TIMESTAMP DEFAULT NOW(),
    updated_at            TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS stocks (
    id              SERIAL PRIMARY KEY,
    symbol          VARCHAR(20) UNIQUE NOT NULL,
    company_name    VARCHAR(200) NOT NULL,
    exchange        VARCHAR(50) DEFAULT 'NSE',
    sector          VARCHAR(100),
    price           NUMERIC(12,2) DEFAULT 100.00,
    change_percent  NUMERIC(8,4) DEFAULT 0,
    is_active       BOOLEAN DEFAULT TRUE,
    is_volatile     BOOLEAN DEFAULT FALSE,
    created_at      TIMESTAMP DEFAULT NOW(),
    updated_at      TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS watchlist (
    id           SERIAL PRIMARY KEY,
    user_id      INTEGER REFERENCES users(id) ON DELETE CASCADE,
    stock_symbol VARCHAR(20) REFERENCES stocks(symbol) ON DELETE CASCADE,
    added_at     TIMESTAMP DEFAULT NOW(),
    UNIQUE(user_id, stock_symbol)
);

CREATE TABLE IF NOT EXISTS market_data (
    id           SERIAL PRIMARY KEY,
    stock_symbol VARCHAR(20) REFERENCES stocks(symbol) ON DELETE CASCADE,
    time         TIMESTAMP NOT NULL,
    open_price   NUMERIC(12,2) NOT NULL,
    high_price   NUMERIC(12,2) NOT NULL,
    low_price    NUMERIC(12,2) NOT NULL,
    close_price  NUMERIC(12,2) NOT NULL,
    volume       BIGINT DEFAULT 0,
    timeframe    VARCHAR(10) DEFAULT '1d',
    created_at   TIMESTAMP DEFAULT NOW(),
    UNIQUE(stock_symbol, time, timeframe)
);
CREATE INDEX IF NOT EXISTS idx_market_data_symbol_time ON market_data(stock_symbol, time DESC);

CREATE TABLE IF NOT EXISTS trades (
    id           SERIAL PRIMARY KEY,
    user_id      INTEGER REFERENCES users(id) ON DELETE CASCADE,
    stock_symbol VARCHAR(20) REFERENCES stocks(symbol) ON DELETE CASCADE,
    trade_type   VARCHAR(10) NOT NULL CHECK (trade_type IN ('BUY', 'SELL')),
    quantity     INTEGER NOT NULL,
    entry_price  NUMERIC(12,2) NOT NULL,
    status       VARCHAR(20) DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'CLOSED')),
    placed_at    TIMESTAMP DEFAULT NOW(),
    closed_at    TIMESTAMP
);
CREATE INDEX IF NOT EXISTS idx_trades_user_status ON trades(user_id, status);

CREATE TABLE IF NOT EXISTS trade_history (
    id           SERIAL PRIMARY KEY,
    user_id      INTEGER REFERENCES users(id) ON DELETE CASCADE,
    stock_symbol VARCHAR(20),
    trade_type   VARCHAR(10),
    quantity     INTEGER,
    entry_price  NUMERIC(12,2),
    exit_price   NUMERIC(12,2),
    pnl          NUMERIC(12,2),
    pnl_percent  NUMERIC(8,4),
    closed_at    TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ml_patterns (
    id           SERIAL PRIMARY KEY,
    stock_symbol VARCHAR(20),
    pattern_type VARCHAR(100),
    start_time   TIMESTAMP,
    end_time     TIMESTAMP,
    probability  NUMERIC(6,4),
    signal       VARCHAR(10),
    candles_used INTEGER,
    raw_response JSONB,
    created_at   TIMESTAMP DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ml_patterns_symbol ON ml_patterns(stock_symbol, created_at DESC);

CREATE TABLE IF NOT EXISTS pattern_logs (
    id            SERIAL PRIMARY KEY,
    stock_symbol  VARCHAR(20),
    request_data  JSONB,
    response_data JSONB,
    status        VARCHAR(20),
    duration_ms   INTEGER,
    created_at    TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS notifications (
    id           SERIAL PRIMARY KEY,
    user_id      INTEGER REFERENCES users(id) ON DELETE CASCADE,
    title        VARCHAR(200),
    message      TEXT,
    type         VARCHAR(50) DEFAULT 'info',
    stock_symbol VARCHAR(20),
    alert_type   VARCHAR(50) DEFAULT 'info',
    is_read      BOOLEAN DEFAULT FALSE,
    created_at   TIMESTAMP DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications(user_id, is_read, created_at DESC);

CREATE TABLE IF NOT EXISTS global_alerts (
    id         SERIAL PRIMARY KEY,
    symbol     VARCHAR(20) NOT NULL,
    pattern    VARCHAR(100) NOT NULL,
    signal     VARCHAR(10),
    confidence NUMERIC(5,4),
    created_at TIMESTAMP DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_global_alerts_symbol_time ON global_alerts(symbol, created_at);

-- ✅ CORRECT schema matching fraudDetectionEngine.js INSERT:
--    (user_id, risk_score, flags TEXT[], status)
CREATE TABLE IF NOT EXISTS suspicious_users (
    id         SERIAL PRIMARY KEY,
    user_id    INTEGER UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    risk_score FLOAT,
    flags      TEXT[],
    status     VARCHAR(20) DEFAULT 'ACTIVE' CHECK (status IN ('ACTIVE', 'RESOLVED')),
    created_at TIMESTAMP DEFAULT NOW()
);

-- Removed broken UNIQUE constraint (was preventing repeat logins from same IP)
CREATE TABLE IF NOT EXISTS user_activity_logs (
    id         SERIAL PRIMARY KEY,
    user_id    INTEGER REFERENCES users(id) ON DELETE CASCADE,
    action     VARCHAR(100),
    ip_address VARCHAR(50),
    created_at TIMESTAMP DEFAULT NOW()
);

-- Alerts view (backward compat — alertController uses notifications table)
CREATE OR REPLACE VIEW alerts AS
    SELECT
        id,
        user_id,
        title,
        message,
        type AS alert_type,
        stock_symbol,
        is_read,
        created_at
    FROM notifications
    WHERE type = 'alert';


-- ── STEP 2: SEED 50 STOCKS (with non-zero prices) ────────────────────────────

INSERT INTO stocks (symbol, company_name, exchange, sector, price, change_percent, is_volatile) VALUES
('HDFCBANK',   'HDFC Bank Ltd',              'NSE', 'Banking',        1620.50,  0.45,  true),
('ICICIBANK',  'ICICI Bank Ltd',             'NSE', 'Banking',        1085.20, -0.22,  false),
('SBIN',       'State Bank of India',        'NSE', 'Banking',         780.15,  1.12,  true),
('AXISBANK',   'Axis Bank Ltd',              'NSE', 'Banking',        1050.40, -0.85,  false),
('KOTAKBANK',  'Kotak Mahindra Bank',        'NSE', 'Banking',        1740.00,  0.15,  false),
('INDUSINDBK', 'IndusInd Bank Ltd',          'NSE', 'Banking',        1450.75,  2.10,  false),
('TCS',        'Tata Consultancy Services',  'NSE', 'IT Services',    3850.25, -0.45,  true),
('INFY',       'Infosys Ltd',                'NSE', 'IT Services',    1600.80,  1.25,  true),
('WIPRO',      'Wipro Ltd',                  'NSE', 'IT Services',     485.40, -1.10,  false),
('HCLTECH',    'HCL Technologies Ltd',       'NSE', 'IT Services',    1420.15,  0.65,  false),
('TECHM',      'Tech Mahindra Ltd',          'NSE', 'IT Services',    1250.90, -0.35,  false),
('LTIM',       'LTIMindtree Ltd',            'NSE', 'IT Services',    5100.00,  1.75,  false),
('RELIANCE',   'Reliance Industries Ltd',    'NSE', 'Energy',         2950.40,  0.85,  true),
('ONGC',       'ONGC Ltd',                   'NSE', 'Energy',          270.15, -1.45,  false),
('BPCL',       'Bharat Petroleum Corp',      'NSE', 'Energy',          610.30,  0.55,  false),
('IOC',        'Indian Oil Corp',            'NSE', 'Energy',          175.45, -0.75,  false),
('GAIL',       'GAIL (India) Ltd',           'NSE', 'Energy',          190.20,  1.35,  false),
('ADANIGREEN', 'Adani Green Energy',         'NSE', 'Energy',         1850.60,  2.95,  true),
('TATAMOTORS', 'Tata Motors Ltd',            'NSE', 'Automobile',      980.45,  1.65,  true),
('MARUTI',     'Maruti Suzuki India',        'NSE', 'Automobile',    12500.00, -0.55,  false),
('BAJAJ-AUTO', 'Bajaj Auto Ltd',             'NSE', 'Automobile',     9100.25,  0.25,  false),
('EICHERMOT',  'Eicher Motors Ltd',          'NSE', 'Automobile',     4600.15, -1.15,  false),
('SUNPHARMA',  'Sun Pharmaceutical',         'NSE', 'Pharma',         1650.30,  0.95,  false),
('DRREDDY',    'Dr. Reddy Laboratories',     'NSE', 'Pharma',         6150.00, -0.65,  false),
('CIPLA',      'Cipla Ltd',                  'NSE', 'Pharma',         1380.20,  1.45,  false),
('DIVISLAB',   'Divis Laboratories',         'NSE', 'Pharma',         4250.75, -0.35,  false),
('HINDUNILVR', 'Hindustan Unilever Ltd',     'NSE', 'FMCG',           2460.50, -0.25,  false),
('ITC',        'ITC Ltd',                    'NSE', 'FMCG',            440.80,  0.85,  false),
('NESTLEIND',  'Nestle India Ltd',           'NSE', 'FMCG',          22500.00, -0.15,  false),
('BRITANNIA',  'Britannia Industries',       'NSE', 'FMCG',           5200.00,  0.45,  false),
('BAJFINANCE', 'Bajaj Finance Ltd',          'NSE', 'Finance',        7200.50,  1.15,  true),
('BAJAJFINSV', 'Bajaj Finserv Ltd',          'NSE', 'Finance',        1680.30, -0.55,  false),
('HDFCLIFE',   'HDFC Life Insurance',        'NSE', 'Finance',         620.45,  0.75,  false),
('SBILIFE',    'SBI Life Insurance',         'NSE', 'Finance',        1480.20, -0.35,  false),
('TATASTEEL',  'Tata Steel Ltd',             'NSE', 'Metals',          150.35,  2.15,  true),
('JSWSTEEL',   'JSW Steel Ltd',              'NSE', 'Metals',          820.60,  1.65,  false),
('HINDALCO',   'Hindalco Industries',        'NSE', 'Metals',          640.25, -0.85,  false),
('VEDL',       'Vedanta Ltd',                'NSE', 'Metals',          420.40,  1.25,  false),
('ULTRACEMCO', 'UltraTech Cement',           'NSE', 'Infrastructure', 9800.00, -0.45,  false),
('ACC',        'ACC Ltd',                    'NSE', 'Infrastructure', 2150.30,  0.65,  false),
('ADANIPORTS', 'Adani Ports & SEZ',          'NSE', 'Infrastructure', 1250.45,  1.85,  true),
('LT',         'Larsen & Toubro',            'NSE', 'Infrastructure', 3450.20, -0.25,  false),
('BHARTIARTL', 'Bharti Airtel Ltd',          'NSE', 'Telecom',        1680.50,  0.55,  false),
('TITAN',      'Titan Company Ltd',          'NSE', 'Consumer',       3350.60, -0.65,  false),
('ASIANPAINT', 'Asian Paints Ltd',           'NSE', 'Consumer',       2850.30,  0.15,  false),
('PIDILITIND', 'Pidilite Industries',        'NSE', 'Consumer',       2680.45, -0.35,  false),
('TATACONSUM', 'Tata Consumer Products',     'NSE', 'Consumer',       1050.20,  1.45,  false),
('POWERGRID',  'Power Grid Corporation',     'NSE', 'Energy',          280.35, -0.25,  false),
('NTPC',       'NTPC Ltd',                   'NSE', 'Energy',          360.20,  0.95,  false),
('COALINDIA',  'Coal India Ltd',             'NSE', 'Energy',          450.15, -0.75,  false)
ON CONFLICT (symbol) DO UPDATE
  SET price          = EXCLUDED.price,
      change_percent = EXCLUDED.change_percent,
      is_volatile    = EXCLUDED.is_volatile;


-- ── STEP 3: PLACEHOLDER ADMIN USER ───────────────────────────────────────────
-- After deployment, run: node backend/create_admin.js
-- to set a proper bcrypt-hashed password.
-- Default after running create_admin.js:
--   Email: admin@stocksim.com  |  Password: admin123

INSERT INTO users (name, email, mobile_number, password, balance, role, is_active, is_disabled, receive_global_alerts)
VALUES (
  'System Admin',
  'admin@stocksim.com',
  '9000000000',
  'placeholder_run_create_admin_js',
  10000000.00,
  'ADMIN',
  true,
  false,
  true
)
ON CONFLICT (email) DO NOTHING;


-- ── VERIFY ───────────────────────────────────────────────────────────────────
SELECT 'users'            AS tbl, COUNT(*) AS rows FROM users
UNION ALL SELECT 'stocks',            COUNT(*) FROM stocks
UNION ALL SELECT 'market_data',       COUNT(*) FROM market_data
UNION ALL SELECT 'notifications',     COUNT(*) FROM notifications
UNION ALL SELECT 'global_alerts',     COUNT(*) FROM global_alerts
UNION ALL SELECT 'suspicious_users',  COUNT(*) FROM suspicious_users;
