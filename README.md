# Stock Simulator

A full-stack Indian stock market simulator with real OHLC charts (Yahoo Finance), ML-based pattern detection, real-time WebSocket notifications, trading engine, fraud detection, and admin analytics.

## Stack

| Layer | Tech | Platform |
|---|---|---|
| Frontend | React 18 + Tailwind v3 + Socket.io-client | Vercel |
| Backend | Node.js + Express + Socket.io | Render |
| ML Service | Python 3.10 + FastAPI | Render |
| Database | PostgreSQL | Supabase |

## Quick Deploy

### 1. Database (Supabase)
1. Create project at [supabase.com](https://supabase.com)
2. Go to **SQL Editor** → paste entire contents of `database/complete_setup.sql` → Run
3. Copy connection string from **Settings → Database → URI**

### 2. ML Service (Render)
1. New Web Service → connect this repo
2. Root directory: `ml-service`
3. Start command: `uvicorn main:app --host 0.0.0.0 --port $PORT`
4. No env vars needed

### 3. Backend (Render)
1. New Web Service → connect this repo
2. Root directory: `backend`
3. Start command: `npm start`
4. Set env vars (see `backend/.env.example`):
   - `DATABASE_URL` — Supabase connection string
   - `JWT_SECRET` — random 32+ char string
   - `ML_API_URL` — `https://your-ml-service.onrender.com/predict`
   - `FRONTEND_URL` — your Vercel URL
   - `NODE_ENV` — `production`

### 4. Frontend (Vercel)
1. Import repo → root directory: `frontend`
2. Set env vars (see `frontend/.env.example`):
   - `REACT_APP_API_URL` — `https://your-backend.onrender.com/api`
   - `REACT_APP_SOCKET_URL` — `https://your-backend.onrender.com`

### 5. After Vercel deploys
Update `FRONTEND_URL` in Render backend to your Vercel URL, then redeploy.

### 6. Create Admin User
In Render backend shell: `node create_admin.js`
- Email: `admin@stocksim.com` | Password: `admin123`

## Environment Variables

| Service | Key | Required |
|---|---|---|
| Backend | `DATABASE_URL` | ✅ |
| Backend | `JWT_SECRET` | ✅ |
| Backend | `ML_API_URL` | ✅ |
| Backend | `FRONTEND_URL` | ✅ |
| Backend | `NODE_ENV` | ✅ (`production`) |
| Frontend | `REACT_APP_API_URL` | ✅ |
| Frontend | `REACT_APP_SOCKET_URL` | ✅ |

## Features
- 📈 Real OHLC candlestick charts via Yahoo Finance API
- 🤖 ML pattern detection (Double Top/Bottom, H&S, Bull Flag, Triangles)
- 🔔 Real-time notifications via Socket.io
- 💼 Paper trading engine (BUY/SELL with virtual ₹1,00,000)
- 📊 Admin analytics dashboard
- 🛡️ Fraud detection engine (Z-score + win rate + HFT detection)
- 🎯 50 NSE stocks pre-seeded
