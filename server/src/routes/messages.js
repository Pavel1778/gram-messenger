// src/routes/messages.js
const router = require('express').Router();
const auth = require('../middleware/auth');
const { query } = require('../../config/database');
router.use(auth);

router.get('/:chatId', async (req, res) => {
  try {
    const { chatId } = req.params;
    const limit = Math.min(parseInt(req.query.limit)||50, 100);
    const before = req.query.before;
    const m = await query('SELECT * FROM chat_members WHERE chat_id=$1 AND user_id=$2', [chatId, req.user.id]);
    if (!m.rows.length) return res.status(403).json({ error: 'No access' });
    let q, params;
    if (before) {
      q = `SELECT msg.*,u.name as sender_name,u.avatar_url as sender_avatar,
            rm.text as reply_text FROM messages msg
           LEFT JOIN users u ON msg.sender_id=u.id
           LEFT JOIN messages rm ON msg.reply_to_id=rm.id
           WHERE msg.chat_id=$1 AND msg.is_deleted=FALSE
           AND msg.created_at<(SELECT created_at FROM messages WHERE id=$3)
           ORDER BY msg.created_at DESC LIMIT $2`;
      params = [chatId, limit, before];
    } else {
      q = `SELECT msg.*,u.name as sender_name,u.avatar_url as sender_avatar,
            rm.text as reply_text FROM messages msg
           LEFT JOIN users u ON msg.sender_id=u.id
           LEFT JOIN messages rm ON msg.reply_to_id=rm.id
           WHERE msg.chat_id=$1 AND msg.is_deleted=FALSE
           ORDER BY msg.created_at DESC LIMIT $2`;
      params = [chatId, limit];
    }
    const r = await query(q, params);
    const messages = r.rows.reverse().map(msg => ({
      ...msg,
      sender: { id: msg.sender_id, name: msg.sender_name, avatarUrl: msg.sender_avatar },
      replyTo: msg.reply_to_id ? { id: msg.reply_to_id, text: msg.reply_text } : null,
    }));
    res.json({ messages, hasMore: messages.length === limit });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

router.get('/:chatId/search', async (req, res) => {
  try {
    const r = await query(
      'SELECT msg.*,u.name as sender_name FROM messages msg LEFT JOIN users u ON msg.sender_id=u.id WHERE msg.chat_id=$1 AND msg.is_deleted=FALSE AND msg.text ILIKE $2 ORDER BY msg.created_at DESC LIMIT 30',
      [req.params.chatId, `%${req.query.q}%`]
    );
    res.json({ messages: r.rows });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

module.exports = router;
