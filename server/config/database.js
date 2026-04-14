const { Pool } = require('pg');
const fs = require('fs');
const path = require('path');

let pool;

function getPool() {
  if (pool) return pool;
  pool = new Pool({
    connectionString: process.env.DATABASE_URL,
    ssl: { rejectUnauthorized: false },
    max: 5,
    idleTimeoutMillis: 30000,
    connectionTimeoutMillis: 10000,
  });
  pool.on('error', err => console.error('PG pool error:', err.message));
  return pool;
}

async function connectDB() {
  const p = getPool();
  for (let i = 0; i < 5; i++) {
    try {
      const client = await p.connect();
      console.log('✅ PostgreSQL connected');
      client.release();
      await runMigrations(p);
      return;
    } catch (err) {
      console.error(`DB connect attempt ${i+1} failed:`, err.message);
      await new Promise(r => setTimeout(r, 3000));
    }
  }
  throw new Error('Cannot connect to PostgreSQL');
}

async function runMigrations(p) {
  try {
    const schema = fs.readFileSync(path.join(__dirname, '../src/models/schema.sql'), 'utf8');
    await p.query(schema);
    console.log('✅ Schema OK');
  } catch (err) {
    if (!err.message.includes('already exists')) console.error('Migration error:', err.message);
  }
}

async function query(text, params) {
  return getPool().query(text, params);
}

async function getClient() {
  return getPool().connect();
}

module.exports = { connectDB, query, getClient };
