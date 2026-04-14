// src/routes/contacts.js
const router = require('express').Router();
const auth = require('../middleware/auth');
const { query } = require('../../config/database');
router.use(auth);
router.get('/', async (req,res) => { try { const r = await query('SELECT c.*,u.name,u.username,u.avatar_url,u.last_seen FROM contacts c JOIN users u ON u.id=c.contact_id WHERE c.owner_id=$1 AND c.is_blocked=FALSE ORDER BY u.name',[req.user.id]); res.json({contacts:r.rows}); } catch(e){res.status(500).json({error:e.message});} });
router.post('/', async (req,res) => { try { const {contactId,nickname}=req.body; await query('INSERT INTO contacts (owner_id,contact_id,nickname) VALUES ($1,$2,$3) ON CONFLICT (owner_id,contact_id) DO UPDATE SET nickname=$3',[req.user.id,contactId,nickname||null]); res.json({ok:true}); } catch(e){res.status(500).json({error:e.message});} });
router.delete('/:id', async (req,res) => { try { await query('DELETE FROM contacts WHERE owner_id=$1 AND contact_id=$2',[req.user.id,req.params.id]); res.json({ok:true}); } catch(e){res.status(500).json({error:e.message});} });
router.post('/:id/block', async (req,res) => { try { await query('INSERT INTO contacts (owner_id,contact_id,is_blocked) VALUES ($1,$2,TRUE) ON CONFLICT (owner_id,contact_id) DO UPDATE SET is_blocked=TRUE',[req.user.id,req.params.id]); res.json({ok:true}); } catch(e){res.status(500).json({error:e.message});} });
module.exports = router;
