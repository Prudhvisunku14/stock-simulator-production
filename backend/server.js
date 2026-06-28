// server.js  —  FIXED FOR RENDER DEPLOYMENT
//
// FIXES APPLIED:
//   1. CORS uses function form to properly enforce FRONTEND_URL
//   2. Socket.io CORS mirrors Express CORS exactly
//   3. PORT reads from process.env.PORT (Render sets this automatically)
//   4. Background workers start INSIDE server.listen() callback (race condition fix)
//   5. Graceful SIGTERM shutdown handler added

const express = require('express');
const cors    = require('cors');
const http    = require('http');
require('dotenv').config();

const app = express();

// ─── CORS ──────────────────────────────────────────────────────────────────
// ✅ FIX: FRONTEND_URL must be set in Render env vars to your Vercel URL.
// Without it, browser requests from Vercel will be blocked by CORS.
const allowedOrigins = [
  'http://localhost:3000',
  'http://127.0.0.1:3000',
  process.env.FRONTEND_URL,
].filter(Boolean);

app.use(cors({
  origin: (origin, callback) => {
    // Allow requests with no origin (curl, Render health checks, mobile apps)
    if (!origin) return callback(null, true);
    if (allowedOrigins.includes(origin)) return callback(null, true);
    console.warn(`CORS blocked origin: ${origin}`);
    callback(new Error(`CORS: origin ${origin} not allowed`));
  },
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization'],
  credentials: true,
}));

app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// ─── Routes ────────────────────────────────────────────────────────────────
app.use('/api/auth',          require('./routes/authRoutes'));
app.use('/api/user',          require('./routes/userRoutes'));
app.use('/api/stocks',        require('./routes/stockRoutes'));
app.use('/api/watchlist',     require('./routes/watchlistRoutes'));
app.use('/api/ml',            require('./routes/mlRoutes'));
app.use('/api/trades',        require('./routes/tradeRoutes'));
app.use('/api/notifications', require('./routes/notificationRoutes'));
app.use('/api/alerts',        require('./routes/alertRoutes'));
app.use('/api/admin',         require('./routes/adminRoutes'));

// ─── Health Check (Render pings this to confirm the service is alive) ──────
app.get('/api/health', (req, res) => {
  res.json({
    status:      'OK',
    message:     'Stock Simulator API is running',
    timestamp:   new Date().toISOString(),
    environment: process.env.NODE_ENV || 'development',
  });
});

// ─── 404 Handler ───────────────────────────────────────────────────────────
app.use((req, res) => {
  res.status(404).json({ success: false, message: `Route ${req.path} not found` });
});

// ─── Global Error Handler ──────────────────────────────────────────────────
app.use((err, req, res, next) => {
  console.error('Unhandled error:', err);
  res.status(500).json({ success: false, message: 'Internal server error', error: err.message });
});

// ─── Socket.io + HTTP Server ───────────────────────────────────────────────
const socketService     = require('./services/socketService');
const alertEngine       = require('./services/alertEngine');
const fraudEngine       = require('./services/fraudDetectionEngine');
const volatilityService = require('./services/volatilityService');

// ✅ FIX: PORT must come from process.env.PORT on Render.
//    Render binds to a dynamic port — hardcoding 5000 causes health check failure.
const PORT   = process.env.PORT || 5000;
const server = http.createServer(app);

// Initialize Socket.io (shares same HTTP server as Express)
socketService.init(server);

// ✅ FIX: Start background workers INSIDE server.listen() callback.
//    Starting them before listen() can fire DB queries before the
//    connection pool is confirmed ready on cold starts.
server.listen(PORT, () => {
  console.log(`\n🚀 Stock Simulator Backend running on port ${PORT}`);
  console.log(`📊 Environment: ${process.env.NODE_ENV || 'development'}`);
  console.log(`🌐 CORS allowed origins: ${allowedOrigins.join(', ')}`);
  console.log(`📋 Health: /api/health\n`);

  alertEngine.start();
  fraudEngine.start();
  volatilityService.start();
});

// ─── Graceful Shutdown ─────────────────────────────────────────────────────
// ✅ FIX: Render sends SIGTERM before stopping a service.
//    Without this handler, setInterval workers may be mid-DB-query
//    causing zombie connections in Supabase's connection pool.
process.on('SIGTERM', () => {
  console.log('SIGTERM received — shutting down gracefully');
  volatilityService.stop();
  server.close(() => {
    console.log('HTTP server closed');
    process.exit(0);
  });
});

module.exports = server;
