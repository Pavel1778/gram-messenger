// src/routes/chats.js
const router = require('express').Router();
const auth = require('../middleware/auth');
const { query, getClient } = require('../../config/database');
const { v4: uuidv4 } = require('uuid');

router.use(auth);

router.get('/', async (req, res) => {
  try {
    const r = await query(
      `SELECT c.*,cm.unread_count,cm.muted_until,cm.role as my_role,
        lm.id as last_msg_id,lm.text as last_msg_text,lm.type as last_msg_type,
        lm.created_at as last_msg_time,lm.sender_id as last_msg_sender,
        CASE WHEN c.type='private' THEN ou.name ELSE c.name END as display_name,
        CASE WHEN c.type='private' THEN ou.avatar_url ELSE c.avatar_url END as display_avatar,
        ou.id as peer_id,ou.last_seen as peer_last_seen
       FROM chat_members cm
       JOIN chats c ON cm.chat_id=c.id
       LEFT JOIN LATERAL (SELECT * FROM messages WHERE chat_id=c.id AND is_deleted=FALSE ORDER BY created_at DESC LIMIT 1) lm ON TRUE
       LEFT JOIN chat_members cm2 ON cm2.chat_id=c.id AND cm2.user_id!=$1 AND c.type='private'
       LEFT JOIN users ou ON ou.id=cm2.user_id
       WHERE cm.user_id=$1 AND cm.role NOT IN ('left','banned')
       ORDER BY COALESCE(lm.created_at,c.created_at) DESC`,
      [req.user.id]
    );
    res.json({ chats: r.rows });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

router.post('/private', async (req, res) => {
  const client = await getClient();
  try {
    await client.query('BEGIN');
    const { targetUserId } = req.body;
    const ex = await client.query(
      `SELECT c.* FROM chats c JOIN chat_members cm1 ON cm1.chat_id=c.id AND cm1.user_id=$1
       JOIN chat_members cm2 ON cm2.chat_id=c.id AND cm2.user_id=$2 WHERE c.type='private' LIMIT 1`,
      [req.user.id, targetUserId]
    );
    if (ex.rows.length) { await client.query('COMMIT'); return res.json({ chat: ex.rows[0], created: false }); }
    const cr = await client.query('INSERT INTO chats (type,owner_id) VALUES (\'private\',$1) RETURNING *', [req.user.id]);
    const chat = cr.rows[0];
    await client.query('INSERT INTO chat_members (chat_id,user_id,role) VALUES ($1,$2,\'member\'),($1,$3,\'member\')', [chat.id, req.user.id, targetUserId]);
    await client.query('COMMIT');
    res.status(201).json({ chat, created: true });
  } catch (err) { await client.query('ROLLBACK'); res.status(500).json({ error: err.message }); }
  finally { client.release(); }
});

router.post('/group', async (req, res) => {
  const client = await getClient();
  try {
    await client.query('BEGIN');
    const { name, description, memberIds = [] } = req.body;
    if (!name) return res.status(400).json({ error: 'Нужно название' });
    const link = uuidv4().replace(/-/g,'').slice(0,16);
    const cr = await client.query(
      'INSERT INTO chats (type,name,description,owner_id,invite_link) VALUES (\'group\',$1,$2,$3,$4) RETURNING *',
      [name, description||null, req.user.id, link]
    );
    const chat = cr.rows[0];
    const all = [req.user.id, ...memberIds.filter(id => id !== req.user.id)];
    for (const uid of all) {
      await client.query('INSERT INTO chat_members (chat_id,user_id,role) VALUES ($1,$2,$3) ON CONFLICT DO NOTHING',
        [chat.id, uid, uid === req.user.id ? 'owner' : 'member']);
    }
    await client.query('COMMIT');
    res.status(201).json({ chat });
  } catch (err) { await client.query('ROLLBACK'); res.status(500).json({ error: err.message }); }
  finally { client.release(); }
});

router.post('/channel', async (req, res) => {
  try {
    const { name, description, username } = req.body;
    if (!name) return res.status(400).json({ error: 'Нужно название' });
    const link = uuidv4().replace(/-/g,'').slice(0,16);
    const r = await query(
      'INSERT INTO chats (type,name,description,username,owner_id,is_public,invite_link) VALUES (\'channel\',$1,$2,$3,$4,TRUE,$5) RETURNING *',
      [name, description||null, username||null, req.user.id, link]
    );
    await query('INSERT INTO chat_members (chat_id,user_id,role) VALUES ($1,$2,\'owner\')', [r.rows[0].id, req.user.id]);
    res.status(201).json({ chat: r.rows[0] });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

router.get('/:chatId', async (req, res) => {
  try {
    const { chatId } = req.params;
    const m = await query('SELECT * FROM chat_members WHERE chat_id=$1 AND user_id=$2', [chatId, req.user.id]);
    if (!m.rows.length) return res.status(403).json({ error: 'No access' });
    const [chat, members, pinned] = await Promise.all([
      query('SELECT * FROM chats WHERE id=$1', [chatId]),
      query('SELECT cm.*,u.name,u.username,u.avatar_url,u.last_seen FROM chat_members cm JOIN users u ON u.id=cm.user_id WHERE cm.chat_id=$1 AND cm.role NOT IN (\'left\',\'banned\')', [chatId]),
      query('SELECT m.* FROM pinned_messages pm JOIN messages m ON m.id=pm.message_id WHERE pm.chat_id=$1 ORDER BY pm.pinned_at DESC', [chatId]),
    ]);
    res.json({ chat: chat.rows[0], members: members.rows, pinnedMessages: pinned.rows });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

router.delete('/:chatId/leave', async (req, res) => {
  try {
    await query('UPDATE chat_members SET role=\'left\' WHERE chat_id=$1 AND user_id=$2', [req.params.chatId, req.user.id]);
    res.json({ ok: true });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

module.exports = router;
