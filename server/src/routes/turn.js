// src/routes/turn.js
const router = require('express').Router();
const crypto = require('crypto');
const auth = require('../middleware/auth');
router.use(auth);
router.get('/credentials', (req, res) => {
  const secret = process.env.TURN_SECRET;
  if (!secret) return res.json({ username: 'guest', credential: 'guest', ttl: 3600 });
  const ttl = 3600;
  const timestamp = Math.floor(Date.now() / 1000) + ttl;
  const username = `${timestamp}:${req.user.id}`;
  const credential = crypto.createHmac('sha1', secret).update(username).digest('base64');
  res.json({ username, credential, ttl });
});
module.exports = router;
