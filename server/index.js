const express = require('express');
const http = require('http');
const { Server } = require('socket.io');
const path = require('path');
const { proxyPage } = require('./proxy');

const app = express();
const httpServer = http.createServer(app);
const io = new Server(httpServer, { cors: { origin: '*' } });

app.use(express.json());
app.use(express.static(path.join(__dirname, '../public')));

const sessions = new Map();

function getSession(id) {
    if (!sessions.has(id)) {
        sessions.set(id, {
            mode: 'youtube',
            videoId: null,
            playing: false,
            currentTime: 0,
            capturedAt: Date.now(),
            volume: 80,
            url: null,
            scrollX: 0,
            scrollY: 0
        });
    }
    return sessions.get(id);
}

function calcCurrentTime(state) {
    if (state.playing) {
        return state.currentTime + (Date.now() - state.capturedAt) / 1000;
    }
    return state.currentTime;
}

function extractYouTubeId(url) {
    const patterns = [
        /[?&]v=([^&\n?#]+)/,
        /youtu\.be\/([^&\n?#]+)/,
        /youtube\.com\/embed\/([^&\n?#]+)/,
        /youtube\.com\/shorts\/([^&\n?#]+)/
    ];
    for (const p of patterns) {
        const m = url.match(p);
        if (m) return m[1];
    }
    return null;
}

function broadcast(sessionId, state) {
    io.to(sessionId).emit('state', { ...state, serverTime: Date.now() });
}

// Render 無料枠の休眠防止用
app.get('/ping', (req, res) => res.send('ok'));

// ビューワーページ
app.get('/viewer/:sessionId', (req, res) => {
    res.sendFile(path.join(__dirname, '../public/viewer.html'));
});

// Webプロキシ
app.get('/proxy', async (req, res) => {
    const { url, session } = req.query;
    if (!url) return res.status(400).send('URLが必要です');

    const serverUrl = SERVER_URL;
    try {
        const html = await proxyPage(url, session, serverUrl);
        res.send(html);
    } catch (err) {
        res.status(500).send(
            `<html><body style="color:white;background:#111;padding:24px;font-family:sans-serif">
            <h3>読み込みエラー</h3><p>${err.message}</p>
            <p><a href="#" style="color:#aaa" onclick="history.back()">戻る</a></p>
            </body></html>`
        );
    }
});

// LSL から呼ばれるコマンドAPI
app.post('/api/command', (req, res) => {
    const { session, cmd, data } = req.body;
    if (!session) return res.status(400).json({ error: 'session required' });

    const state = getSession(session);

    switch (cmd) {
        case 'play':
            if (!state.playing) {
                state.capturedAt = Date.now();
                state.playing = true;
            }
            break;

        case 'pause':
            if (state.playing) {
                state.currentTime = calcCurrentTime(state);
                state.capturedAt = Date.now();
                state.playing = false;
            }
            break;

        case 'volume_up':
            state.volume = Math.min(100, state.volume + 10);
            break;

        case 'volume_down':
            state.volume = Math.max(0, state.volume - 10);
            break;

        case 'load_url': {
            const url = data?.url;
            if (!url) break;
            state.url = url;
            state.currentTime = 0;
            state.capturedAt = Date.now();
            state.playing = false;
            state.scrollX = 0;
            state.scrollY = 0;
            const ytId = extractYouTubeId(url);
            state.mode = ytId ? 'youtube' : 'browse';
            state.videoId = ytId || null;
            break;
        }

        default:
            return res.status(400).json({ error: 'unknown command' });
    }

    sessions.set(session, state);
    broadcast(session, state);
    res.json({ ok: true });
});

// Socket.IO — ブラウザ側からのイベント
io.on('connection', (socket) => {
    let currentSession = null;

    socket.on('join', (sessionId) => {
        if (currentSession) socket.leave(currentSession);
        currentSession = sessionId;
        socket.join(sessionId);
        socket.emit('state', { ...getSession(sessionId), serverTime: Date.now() });
    });

    socket.on('play', ({ sessionId }) => {
        const state = getSession(sessionId);
        if (!state.playing) {
            state.capturedAt = Date.now();
            state.playing = true;
            sessions.set(sessionId, state);
            broadcast(sessionId, state);
        }
    });

    socket.on('pause', ({ sessionId, currentTime }) => {
        const state = getSession(sessionId);
        state.currentTime = currentTime ?? calcCurrentTime(state);
        state.capturedAt = Date.now();
        state.playing = false;
        sessions.set(sessionId, state);
        broadcast(sessionId, state);
    });

    socket.on('volume', ({ sessionId, volume }) => {
        const state = getSession(sessionId);
        state.volume = Math.max(0, Math.min(100, volume));
        sessions.set(sessionId, state);
        io.to(sessionId).emit('volume', { volume: state.volume });
    });

    socket.on('scroll', ({ sessionId, scrollX, scrollY }) => {
        const state = getSession(sessionId);
        state.scrollX = scrollX;
        state.scrollY = scrollY;
        sessions.set(sessionId, state);
        // 送信者以外に転送
        socket.to(sessionId).emit('scroll', { scrollX, scrollY });
    });

    socket.on('load_url', ({ sessionId, url }) => {
        const state = getSession(sessionId);
        state.url = url;
        state.currentTime = 0;
        state.capturedAt = Date.now();
        state.playing = false;
        state.scrollX = 0;
        state.scrollY = 0;
        const ytId = extractYouTubeId(url);
        state.mode = ytId ? 'youtube' : 'browse';
        state.videoId = ytId || null;
        sessions.set(sessionId, state);
        broadcast(sessionId, state);
    });
});

const PORT = process.env.PORT || 3000;
// Render は RENDER_EXTERNAL_URL を自動でセットする
const SERVER_URL = process.env.SERVER_URL || process.env.RENDER_EXTERNAL_URL || `http://localhost:${PORT}`;

httpServer.listen(PORT, () => {
    console.log(`SyncViewer running on port ${PORT}`);
    console.log(`SERVER_URL: ${SERVER_URL}`);
});
