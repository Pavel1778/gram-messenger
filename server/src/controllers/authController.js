const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { query } = require('../../config/database');

const signAccess = id => jwt.sign({ userId: id }, process.env.JWT_SECRET, { expiresIn: process.env.JWT_EXPIRES_IN || '15m' });
const signRefresh = id => jwt.sign({ userId: id }, process.env.JWT_REFRESH_SECRET, { expiresIn: process.env.JWT_REFRESH_EXPIRES_IN || '30d' });

async function saveRefresh(userId, token) {
  const hash = await bcrypt.hash(token, 8);
  const exp = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);
  await query('INSERT INTO refresh_tokens (user_id, token_hash, expires_at) VALUES ($1,$2,$3)', [userId, hash, exp]);
}

exports.register = async (req, res) => {
  try {
    const { name, phone, email, password, username } = req.body;
    if (!name || !password || (!phone && !email)) return res.status(400).json({ error: 'Имя, пароль и телефон/email обязательны' });
    const ex = await query('SELECT id FROM users WHERE phone=$1 OR email=$2 OR username=$3', [phone||null, email||null, username||null]);
    if (ex.rows.length) return res.status(409).json({ error: 'Пользователь уже существует' });
    const hash = await bcrypt.hash(password, 12);
    const r = await query(
      'INSERT INTO users (name,phone,email,username,password_hash) VALUES ($1,$2,$3,$4,$5) RETURNING id,name,phone,email,username,avatar_url',
      [name, phone||null, email||null, username||null, hash]
    );
    const user = r.rows[0];
    const access = signAccess(user.id);
    const refresh = signRefresh(user.id);
    await saveRefresh(user.id, refresh);
    res.status(201).json({ user, access_token: access, refresh_token: refresh });
  } catch (err) { console.error(err); res.status(500).json({ error: 'Ошибка сервера' }); }
};

exports.login = async (req, res) => {
  try {
    const { login, password } = req.body;
    if (!login || !password) return res.status(400).json({ error: 'Логин и пароль обязательны' });
    const r = await query('SELECT * FROM users WHERE phone=$1 OR email=$1 OR username=$1 LIMIT 1', [login]);
    const user = r.rows[0];
    if (!user || !(await bcrypt.compare(password, user.password_hash))) return res.status(401).json({ error: 'Неверный логин или пароль' });
    const access = signAccess(user.id);
    const refresh = signRefresh(user.id);
    await saveRefresh(user.id, refresh);
    const { password_hash, ...safe } = user;
    res.json({ user: safe, access_token: access, refresh_token: refresh });
  } catch (err) { console.error(err); res.status(500).json({ error: 'Ошибка сервера' }); }
};

exports.refresh = async (req, res) => {
  try {
    const { refresh_token } = req.body;
    if (!refresh_token) return res.status(401).json({ error: 'No token' });
    let payload;
    try { payload = jwt.verify(refresh_token, process.env.JWT_REFRESH_SECRET); }
    catch { return res.status(401).json({ error: 'Invalid token' }); }
    const tokens = await query('SELECT * FROM refresh_tokens WHERE user_id=$1 AND expires_at>NOW()', [payload.userId]);
    let valid = null;
    for (const t of tokens.rows) { if (await bcrypt.compare(refresh_token, t.token_hash)) { valid = t; break; } }
    if (!valid) return res.status(401).json({ error: 'Token not found' });
    await query('DELETE FROM refresh_tokens WHERE id=$1', [valid.id]);
    const access = signAccess(payload.userId);
    const refresh = signRefresh(payload.userId);
    await saveRefresh(payload.userId, refresh);
    res.json({ access_token: access, refresh_token: refresh });
  } catch (err) { console.error(err); res.status(500).json({ error: 'Ошибка сервера' }); }
};

exports.logout = async (req, res) => {
  try {
    const { refresh_token } = req.body;
    if (refresh_token) { const p = jwt.decode(refresh_token); if (p?.userId) await query('DELETE FROM refresh_tokens WHERE user_id=$1', [p.userId]); }
    res.json({ ok: true });
  } catch { res.status(500).json({ error: 'Ошибка' }); }
};
