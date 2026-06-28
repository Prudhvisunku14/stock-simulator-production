// src/services/socket.js  —  FIXED FOR PRODUCTION
// BUG FIXED: was using window.location.hostname check → sent Socket.io to '/'
// on Vercel which is a serverless platform. WebSockets silently failed.
// FIX: read from REACT_APP_SOCKET_URL environment variable.

import { io } from 'socket.io-client';

// ✅ CORRECT: reads from env var set in Vercel dashboard
const SOCKET_URL = process.env.REACT_APP_SOCKET_URL || 'http://localhost:5000';

let socket;

export const initSocket = (token) => {
    if (socket && socket.connected) return socket;

    // Disconnect stale socket before creating a new one
    if (socket) {
        socket.disconnect();
        socket = null;
    }

    socket = io(SOCKET_URL, {
        auth: { token },
        transports: ['websocket', 'polling'], // websocket first, polling fallback
        reconnection: true,
        reconnectionAttempts: 5,
        reconnectionDelay: 1000,
        timeout: 10000,
    });

    socket.on('connect', () => {
        console.log('🔌 Connected to WebSocket Server');
    });

    socket.on('connect_error', (err) => {
        console.warn('🔌 WebSocket connection error:', err.message);
    });

    socket.on('disconnect', (reason) => {
        console.log('🔌 WebSocket disconnected:', reason);
    });

    return socket;
};

export const getSocket = () => socket;

export const disconnectSocket = () => {
    if (socket) {
        socket.disconnect();
        socket = null;
    }
};
