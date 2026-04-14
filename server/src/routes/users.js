const router = require('express').Router();
const auth = require('../middleware/auth');
const { query } = require('../../config/database');

router.use(auth);

router.get('/me', (req, res) => res.json({ user: req.user }));

router.patch('/me', async (req, res) => {
  try {
    const { name, bio, username } = req.body;
    const r = await query(
      'UPDATE users SET name=COALESCE($1,name),bio=COALESCE($2,bio),username=COALESCE($3,username),updated_at=NOW() WHERE id=$4 RETURNING id,name,bio,username,email,phone,avatar_url',
      [name||null, bio||null, username||null, req.user.id]
    );
    res.json({ user: r.rows[0] });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

router.get('/search', async (req, res) => {
  try {
    const { q } = req.query;
    if (!q || q.length < 2) return res.json({ users: [] });
    const r = await query(
      'SELECT id,name,username,avatar_url,last_seen FROM users WHERE (name ILIKE $1 OR username ILIKE $1 OR phone=$2) AND id!=$3 LIMIT 20',
      [`%${q}%`, q, req.user.id]
    );
    res.json({ users: r.rows });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

router.get('/:id', async (req, res) => {
  try {
    const r = await query('SELECT id,name,username,bio,avatar_url,last_seen FROM users WHERE id=$1', [req.params.id]);
    if (!r.rows.length) return res.status(404).json({ error: 'Not found' });
    res.json({ user: r.rows[0] });
  } catch (err) { res.status(500).json({ error: err.message }); }
});

module.exports = router;
