require('dotenv').config();
const express = require('express');
const http = require('http');
const { Server } = require('socket.io');
const cors = require('cors');
const helmet = require('helmet');
const compression = require('compression');
const morgan = require('morgan');

const { connectDB } = require('./config/database');
const { connectRedis } = require('./config/redis');
const { setupSocketIO } = require('./src/services/socketService');

const app = express();
const server = http.createServer(app);

const allowedOrigins = (process.env.ALLOWED_ORIGINS || '*').split(',');

const io = new Server(server, {
  cors: { origin: allowedOrigins, credentials: true },
  transports: ['polling', 'websocket'],
  pingTimeout: 60000,
  pingInterval: 25000,
  path: '/socket.io/',
});

app.use(helmet({ contentSecurityPolicy: false }));
app.use(compression());
app.use(cors({
  origin: (origin, cb) => {
    if (!origin || allowedOrigins.includes('*') || allowedOrigins.includes(origin)) cb(null, true);
    else cb(new Error('CORS blocked'));
  },
  credentials: true,
}));
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));
app.use(morgan('combined'));

// Keep-alive — не даём Render засыпать
if (process.env.KEEP_ALIVE_URL) {
  setInterval(() => {
    require('https').get(process.env.KEEP_ALIVE_URL, r =>
      console.log(`Keep-alive: ${r.statusCode}`)
    ).on('error', e => console.error('Keep-alive err:', e.message));
  }, 14 * 60 * 1000);
}

app.get('/health', (req, res) => res.json({ status: 'ok', uptime: Math.floor(process.uptime()) }));

app.use('/api/auth',     require('./src/routes/auth'));
app.use('/api/users',    require('./src/routes/users'));
app.use('/api/chats',    require('./src/routes/chats'));
app.use('/api/messages', require('./src/routes/messages'));
app.use('/api/calls',    require('./src/routes/calls'));
app.use('/api/files',    require('./src/routes/files'));
app.use('/api/contacts', require('./src/routes/contacts'));
app.use('/api/turn',     require('./src/routes/turn'));

app.use((req, res) => res.status(404).json({ error: 'Not found' }));
app.use((err, req, res, next) => {
  console.error(err.stack);
  res.status(500).json({ error: err.message });
});

setupSocketIO(io);

const PORT = process.env.PORT || 3000;

async function start() {
  await connectDB();
  await connectRedis();
  server.listen(PORT, '0.0.0.0', () => console.log(`🚀 Gram on :${PORT}`));
}

start().catch(err => { console.error(err); process.exit(1); });
