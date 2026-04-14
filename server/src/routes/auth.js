// src/routes/auth.js
const r = require('express').Router();
const c = require('../controllers/authController');
r.post('/register', c.register);
r.post('/login', c.login);
r.post('/refresh', c.refresh);
r.post('/logout', c.logout);
module.exports = r;
