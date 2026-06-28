// services/socketService.js  —  FIXED FOR PRODUCTION
//
// FIXES APPLIED:
//   1. CORS origins now read FRONTEND_URL env var (matches server.js)
//   2. transports: ['websocket', 'polling'] added — Render's load balancer
//      requires explicit transport config for Socket.io to work reliably

const socketIo = require('socket.io');
const jwt      = require('jsonwebtoken');

let io;
const userSockets = new Map(); // userId → [socketId1, socketId2, ...]

const init = (server) => {
    const allowedOrigins = [
        'http://localhost:3000',
        'http://127.0.0.1:3000',
        process.env.FRONTEND_URL,
    ].filter(Boolean);

    io = socketIo(server, {
        cors: {
            origin: allowedOrigins,
            methods: ['GET', 'POST'],
            credentials: true,
        },
        // ✅ FIX: explicitly list transports
        // Render's proxy can interfere with WebSocket upgrades.
        // Polling fallback ensures Socket.io still works if WS upgrade fails.
        transports: ['websocket', 'polling'],
    });

    // JWT auth middleware for socket connections
    io.use((socket, next) => {
        const token = socket.handshake.auth.token;
        if (!token) {
            return next(new Error('Authentication error: No token provided'));
        }

        jwt.verify(token, process.env.JWT_SECRET, (err, decoded) => {
            if (err) {
                return next(new Error('Authentication error: Invalid token'));
            }
            // JWT payload uses `userId` (set in authController jwt.sign)
            socket.userId = decoded.userId;
            next();
        });
    });

    io.on('connection', (socket) => {
        const userId = socket.userId;
        console.log(`🔌 User connected: ${userId} (socket: ${socket.id})`);

        if (!userSockets.has(userId)) {
            userSockets.set(userId, []);
        }
        userSockets.get(userId).push(socket.id);

        socket.on('disconnect', () => {
            console.log(`🔌 User disconnected: ${userId} (socket: ${socket.id})`);
            const sockets = userSockets.get(userId);
            if (sockets) {
                const index = sockets.indexOf(socket.id);
                if (index > -1) sockets.splice(index, 1);
                if (sockets.length === 0) userSockets.delete(userId);
            }
        });

        socket.on('ping', () => socket.emit('pong'));
    });

    console.log('✅ Socket.io initialized');
    return io;
};

const getIo = () => {
    if (!io) throw new Error('Socket.io not initialized');
    return io;
};

const sendToUser = (userId, event, data) => {
    if (!io) return false;
    const socketIds = userSockets.get(userId);
    if (socketIds && socketIds.length > 0) {
        socketIds.forEach(socketId => io.to(socketId).emit(event, data));
        console.log(`📡 Pushed ${event} to user ${userId} (${socketIds.length} socket(s))`);
        return true;
    }
    return false;
};

const broadcast = (event, data) => {
    if (io) io.emit(event, data);
};

const getConnectedUsers = () => [...userSockets.keys()];

module.exports = { init, getIo, sendToUser, broadcast, getConnectedUsers };
