const { createClient } = require('redis');

let client;
let connected = false;
const mem = new Map();

async function connectRedis() {
  try {
    client = createClient({
      url: process.env.REDIS_URL,
      socket: {
        tls: true,
        reconnectStrategy: r => r > 10 ? new Error('Redis failed') : Math.min(r * 200, 3000),
      },
    });
    client.on('error', err => console.error('Redis:', err.message));
    await client.connect();
    connected = true;
    console.log('✅ Redis (Upstash) connected');
  } catch (err) {
    console.warn('⚠️ Redis unavailable, using memory fallback:', err.message);
  }
}

async function rGet(k) { return connected ? client.get(k) : (mem.get(k) || null); }
async function rSet(k, v, opts = {}) {
  if (connected) return client.set(k, v, opts);
  mem.set(k, v);
  if (opts.EX) setTimeout(() => mem.delete(k), opts.EX * 1000);
}
async function rDel(k) { connected ? client.del(k) : mem.delete(k); }
async function rMGet(keys) { return connected ? client.mGet(keys) : keys.map(k => mem.get(k) || null); }
async function rSAdd(k, v) {
  if (connected) { await client.sAdd(k, v); await client.expire(k, 86400); return; }
  const s = mem.get(k) || new Set(); s.add(v); mem.set(k, s);
}
async function rSRem(k, v) { connected ? client.sRem(k, v) : mem.get(k)?.delete(v); }
async function rSMembers(k) {
  if (connected) return client.sMembers(k);
  const s = mem.get(k); return s ? [...s] : [];
}

async function setOnline(uid) { await rSet(`on:${uid}`, '1', { EX: 35 }); }
async function setOffline(uid) { await rDel(`on:${uid}`); await rSet(`ls:${uid}`, Date.now().toString()); }
async function isOnline(uid) { return !!(await rGet(`on:${uid}`)); }
async function getLastSeen(uid) { const t = await rGet(`ls:${uid}`); return t ? new Date(+t) : null; }
async function setTyping(cid, uid, ttl = 5) { await rSet(`typ:${cid}:${uid}`, '1', { EX: ttl }); }
async function getTypingUsers(cid, ids) {
  const vals = await rMGet(ids.map(id => `typ:${cid}:${id}`));
  return ids.filter((id, i) => vals[i] === '1');
}
async function setUserSocket(uid, sid) { await rSAdd(`sock:${uid}`, sid); }
async function removeUserSocket(uid, sid) { await rSRem(`sock:${uid}`, sid); }
async function getUserSockets(uid) { return rSMembers(`sock:${uid}`); }

module.exports = {
  connectRedis,
  setOnline, setOffline, isOnline, getLastSeen,
  setTyping, getTypingUsers,
  setUserSocket, removeUserSocket, getUserSockets,
};
