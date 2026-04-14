// src/routes/calls.js
const router = require('express').Router();
const auth = require('../middleware/auth');
const { query } = require('../../config/database');
router.use(auth);
router.get('/history', async (req,res) => {
  try {
    const r = await query('SELECT c.*,u.name as caller_name,u.avatar_url as caller_avatar FROM calls c JOIN users u ON u.id=c.caller_id WHERE c.caller_id=$1 ORDER BY c.started_at DESC LIMIT 50',[req.user.id]);
    res.json({calls:r.rows});
  } catch(e){res.status(500).json({error:e.message});}
});
module.exports = router;
