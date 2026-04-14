// src/routes/files.js — Cloudinary настроен
const router = require('express').Router();
const multer = require('multer');
const { v4: uuidv4 } = require('uuid');
const auth = require('../middleware/auth');
const { query } = require('../../config/database');

// Cloudinary конфигурация
const cloudinary = require('cloudinary').v2;
cloudinary.config({
  cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
  api_key:    process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
  secure: true,
});

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 50 * 1024 * 1024 },
});

router.use(auth);

function toCloudinary(buffer, opts) {
  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream(opts, (err, r) => err ? reject(err) : resolve(r));
    stream.end(buffer);
  });
}

router.post('/upload', upload.single('file'), async (req, res) => {
  try {
    if (!req.file) return res.status(400).json({ error: 'Нет файла' });
    const isImage = req.file.mimetype.startsWith('image/');
    const isVideo = req.file.mimetype.startsWith('video/');
    const result = await toCloudinary(req.file.buffer, {
      folder: 'gram/files',
      public_id: uuidv4(),
      resource_type: isVideo ? 'video' : isImage ? 'image' : 'raw',
      transformation: isImage ? [{ quality: 'auto', fetch_format: 'auto', width: 2048, crop: 'limit' }] : undefined,
    });
    const thumbUrl = isImage
      ? cloudinary.url(result.public_id, { width: 320, height: 320, crop: 'fill', quality: 70, fetch_format: 'auto' })
      : null;
    const r = await query(
      'INSERT INTO files (uploader_id,original_name,stored_name,mime_type,size_bytes,url,thumb_url,width,height) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9) RETURNING *',
      [req.user.id, req.file.originalname, result.public_id, req.file.mimetype, req.file.size, result.secure_url, thumbUrl, result.width||null, result.height||null]
    );
    res.json({ file: r.rows[0] });
  } catch (err) { console.error(err); res.status(500).json({ error: err.message }); }
});

router.post('/avatar', upload.single('avatar'), async (req, res) => {
  try {
    if (!req.file) return res.status(400).json({ error: 'Нет файла' });
    const result = await toCloudinary(req.file.buffer, {
      folder: 'gram/avatars',
      public_id: `avatar_${req.user.id}`,
      overwrite: true,
      resource_type: 'image',
      transformation: [{ width: 512, height: 512, crop: 'fill', quality: 'auto' }],
    });
    await query('UPDATE users SET avatar_url=$1 WHERE id=$2', [result.secure_url, req.user.id]);
    res.json({ avatarUrl: result.secure_url });
  } catch (err) { console.error(err); res.status(500).json({ error: err.message }); }
});

module.exports = router;
