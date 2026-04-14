const jwt = require('jsonwebtoken');
const { query } = require('../../config/database');

module.exports = async (req, res, next) => {
  try {
    const h = req.headers.authorization;
    if (!h?.startsWith('Bearer ')) return res.status(401).json({ error: 'No token' });
    const payload = jwt.verify(h.slice(7), process.env.JWT_SECRET);
    const r = await query('SELECT id,name,username,email,phone,avatar_url FROM users WHERE id=$1', [payload.userId]);
    if (!r.rows.length) return res.status(401).json({ error: 'User not found' });
    req.user = r.rows[0];
    next();
  } catch (err) {
    if (err.name === 'TokenExpiredError') return res.status(401).json({ error: 'Token expired', code: 'TOKEN_EXPIRED' });
    res.status(401).json({ error: 'Invalid token' });
  }
};
