const jwt = require('jsonwebtoken');
const { query } = require('../../config/database');
const { setOnline, setOffline, setTyping, getUserSockets, setUserSocket, removeUserSocket } = require('../../config/redis');

const activeCalls = new Map();

function setupSocketIO(io) {
  io.use(async (socket, next) => {
    try {
      const token = socket.handshake.auth?.token || socket.handshake.query?.token;
      if (!token) return next(new Error('Unauthorized'));
      const p = jwt.verify(token, process.env.JWT_SECRET);
      socket.userId = p.userId;
      next();
    } catch { next(new Error('Unauthorized')); }
  });

  io.on('connection', async (socket) => {
    const uid = socket.userId;
    await setOnline(uid);
    await setUserSocket(uid, socket.id);

    const chats = await query('SELECT chat_id FROM chat_members WHERE user_id=$1 AND role!=\'banned\'', [uid]);
    for (const r of chats.rows) socket.join(`chat:${r.chat_id}`);

    broadcastStatus(io, uid, true);

    socket.on('message:send', async (data, ack) => {
      try {
        const { chatId, text, type = 'text', replyToId, mediaUrl, fileName, mediaSize } = data;
        const m = await query(
          'SELECT * FROM chat_members WHERE chat_id=$1 AND user_id=$2',
          [chatId, uid]
        );
        if (!m.rows.length) return ack?.({ error: 'No access' });
        const r = await query(
          'INSERT INTO messages (chat_id,sender_id,type,text,reply_to_id,media_url,file_name,media_size) VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *',
          [chatId, uid, type, text||null, replyToId||null, mediaUrl||null, fileName||null, mediaSize||null]
        );
        const msg = r.rows[0];
        const su = await query('SELECT id,name,username,avatar_url FROM users WHERE id=$1', [uid]);
        const full = { ...msg, sender: su.rows[0] };
        io.to(`chat:${chatId}`).emit('message:new', full);
        io.to(`chat:${chatId}`).emit('chat:updated', { chatId, lastMessage: full, updatedAt: new Date() });
        ack?.({ ok: true, message: full });
      } catch (err) { console.error(err); ack?.({ error: 'Error' }); }
    });

    socket.on('message:edit', async ({ messageId, text }, ack) => {
      try {
        const r = await query('UPDATE messages SET text=$1,is_edited=TRUE,edited_at=NOW() WHERE id=$2 AND sender_id=$3 RETURNING *', [text, messageId, uid]);
        if (!r.rows.length) return ack?.({ error: 'Not found' });
        io.to(`chat:${r.rows[0].chat_id}`).emit('message:edited', r.rows[0]);
        ack?.({ ok: true });
      } catch { ack?.({ error: 'Error' }); }
    });

    socket.on('message:delete', async ({ messageId, forAll = false }, ack) => {
      try {
        if (forAll) {
          const r = await query('UPDATE messages SET is_deleted=TRUE,text=NULL,media_url=NULL WHERE id=$1 AND sender_id=$2 RETURNING chat_id', [messageId, uid]);
          if (r.rows.length) io.to(`chat:${r.rows[0].chat_id}`).emit('message:deleted', { messageId, forAll: true });
        }
        ack?.({ ok: true });
      } catch { ack?.({ error: 'Error' }); }
    });

    socket.on('message:read', async ({ chatId, messageId }) => {
      try {
        await query('INSERT INTO message_reads (message_id,user_id) VALUES ($1,$2) ON CONFLICT DO NOTHING', [messageId, uid]);
        await query('UPDATE chat_members SET last_read_msg_id=$1,unread_count=0 WHERE chat_id=$2 AND user_id=$3', [messageId, chatId, uid]);
        socket.to(`chat:${chatId}`).emit('message:read', { messageId, userId: uid, chatId });
      } catch {}
    });

    socket.on('reaction:add', async ({ messageId, emoji }, ack) => {
      try {
        await query('INSERT INTO reactions (message_id,user_id,emoji) VALUES ($1,$2,$3) ON CONFLICT DO NOTHING', [messageId, uid, emoji]);
        const r = await query('SELECT chat_id FROM messages WHERE id=$1', [messageId]);
        if (r.rows.length) io.to(`chat:${r.rows[0].chat_id}`).emit('reaction:updated', { messageId, userId: uid, emoji, action: 'add' });
        ack?.({ ok: true });
      } catch { ack?.({ error: 'Error' }); }
    });

    socket.on('reaction:remove', async ({ messageId, emoji }, ack) => {
      try {
        await query('DELETE FROM reactions WHERE message_id=$1 AND user_id=$2 AND emoji=$3', [messageId, uid, emoji]);
        const r = await query('SELECT chat_id FROM messages WHERE id=$1', [messageId]);
        if (r.rows.length) io.to(`chat:${r.rows[0].chat_id}`).emit('reaction:updated', { messageId, userId: uid, emoji, action: 'remove' });
        ack?.({ ok: true });
      } catch { ack?.({ error: 'Error' }); }
    });

    socket.on('typing:start', async ({ chatId }) => {
      await setTyping(chatId, uid, 5);
      socket.to(`chat:${chatId}`).emit('typing:update', { chatId, userId: uid, typing: true });
    });

    socket.on('typing:stop', ({ chatId }) => {
      socket.to(`chat:${chatId}`).emit('typing:update', { chatId, userId: uid, typing: false });
    });

    socket.on('call:initiate', async ({ targetUserId, chatId, type }, ack) => {
      try {
        const r = await query('INSERT INTO calls (chat_id,caller_id,type) VALUES ($1,$2,$3) RETURNING *', [chatId||null, uid, type]);
        const call = r.rows[0];
        const socks = await getUserSockets(targetUserId);
        for (const sid of socks) io.to(sid).emit('call:incoming', { callId: call.id, callerId: uid, type, chatId });
        activeCalls.set(call.id, { callerId: uid, targetId: targetUserId });
        ack?.({ ok: true, callId: call.id });
      } catch { ack?.({ error: 'Error' }); }
    });

    socket.on('call:answer', async ({ callId }) => {
      await query('UPDATE calls SET status=\'active\',answered_at=NOW() WHERE id=$1', [callId]);
      const c = activeCalls.get(callId);
      if (c) { const s = await getUserSockets(c.callerId); for (const sid of s) io.to(sid).emit('call:answered', { callId }); }
    });

    socket.on('call:decline', async ({ callId }) => {
      await query('UPDATE calls SET status=\'declined\',ended_at=NOW() WHERE id=$1', [callId]);
      const c = activeCalls.get(callId);
      if (c) { const s = await getUserSockets(c.callerId); for (const sid of s) io.to(sid).emit('call:declined', { callId }); }
      activeCalls.delete(callId);
    });

    socket.on('call:end', async ({ callId }) => {
      await query('UPDATE calls SET status=\'ended\',ended_at=NOW() WHERE id=$1', [callId]);
      const c = activeCalls.get(callId);
      if (c) {
        const other = c.callerId === uid ? c.targetId : c.callerId;
        const s = await getUserSockets(other);
        for (const sid of s) io.to(sid).emit('call:ended', { callId });
      }
      activeCalls.delete(callId);
    });

    socket.on('webrtc:offer', async ({ callId, targetUserId, offer }) => {
      const s = await getUserSockets(targetUserId);
      for (const sid of s) io.to(sid).emit('webrtc:offer', { callId, offer, fromUserId: uid });
    });

    socket.on('webrtc:answer', async ({ callId, targetUserId, answer }) => {
      const s = await getUserSockets(targetUserId);
      for (const sid of s) io.to(sid).emit('webrtc:answer', { callId, answer, fromUserId: uid });
    });

    socket.on('webrtc:ice-candidate', async ({ callId, targetUserId, candidate }) => {
      const s = await getUserSockets(targetUserId);
      for (const sid of s) io.to(sid).emit('webrtc:ice-candidate', { callId, candidate, fromUserId: uid });
    });

    socket.on('disconnect', async () => {
      await removeUserSocket(uid, socket.id);
      const rem = await getUserSockets(uid);
      if (!rem.length) { await setOffline(uid); broadcastStatus(io, uid, false); }
    });
  });
}

async function broadcastStatus(io, userId, online) {
  try {
    const r = await query('SELECT DISTINCT owner_id FROM contacts WHERE contact_id=$1', [userId]);
    for (const row of r.rows) {
      const s = await getUserSockets(row.owner_id);
      for (const sid of s) io.to(sid).emit('user:status', { userId, online });
    }
  } catch {}
}

module.exports = { setupSocketIO };
