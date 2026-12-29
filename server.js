#!/usr/bin/env node
// Runs the JBT invoice maker on this computer and keeps everything in this folder.
//   node server.js            then open http://localhost:4173
// Invoice details are saved in data/, PDFs in invoices/. No packages to install.
const http = require('http'), fs = require('fs'), path = require('path');

const ROOT = __dirname;
const APP = path.join(ROOT, 'app');
const DATA = path.join(ROOT, 'data');
const INVOICE_DATA = path.join(DATA, 'invoices');
const DELETED = path.join(DATA, 'deleted');
const PDFS = path.join(ROOT, 'invoices');
const BUSINESS = path.join(DATA, 'business.json');
const PORT = Number(process.env.PORT) || 4173;
const TYPES = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.json': 'application/json' };
const ID = /^[A-Za-z0-9_-]{1,80}$/;

for (const d of [INVOICE_DATA, DELETED, PDFS]) fs.mkdirSync(d, { recursive: true });

const readJson = (file, fallback) => {
  try { return JSON.parse(fs.readFileSync(file, 'utf8')); }
  catch (e) { if (e.code === 'ENOENT') return fallback; throw e; }
};
// Write to a temporary file first so a crash never leaves half an invoice behind.
const writeFile = (file, data) => { const tmp = file + '.tmp'; fs.writeFileSync(tmp, data); fs.renameSync(tmp, file); };

function body(req, limit) {
  return new Promise((resolve, reject) => {
    const parts = []; let size = 0;
    req.on('data', c => { size += c.length; if (size > limit) { reject(Object.assign(new Error('too large'), { status: 413 })); req.destroy(); } else parts.push(c); });
    req.on('end', () => resolve(Buffer.concat(parts)));
    req.on('error', reject);
  });
}

function send(res, status, value) {
  const out = typeof value === 'string' || Buffer.isBuffer(value) ? value : JSON.stringify(value);
  res.writeHead(status, { 'Content-Type': typeof value === 'object' && !Buffer.isBuffer(value) ? TYPES['.json'] : 'text/plain; charset=utf-8', 'Cache-Control': 'no-store' });
  res.end(out);
}

async function api(req, res, url) {
  const [, , what, id] = url.pathname.split('/');
  if (req.method === 'GET' && what === 'state') {
    const invoices = {};
    for (const f of fs.readdirSync(INVOICE_DATA)) if (f.endsWith('.json')) invoices[f.slice(0, -5)] = readJson(path.join(INVOICE_DATA, f), {});
    return send(res, 200, { invoices, business: readJson(BUSINESS, {}) });
  }
  // Changes must come from the app's own page, not from another website open in the browser.
  if (req.headers['x-jbt'] !== '1') return send(res, 403, 'Forbidden');
  if (what === 'business' && req.method === 'PUT') {
    writeFile(BUSINESS, JSON.stringify(JSON.parse(await body(req, 1e6)), null, 2) + '\n');
    return send(res, 200, { ok: true });
  }
  if (what === 'invoices' && ID.test(id || '')) {
    const file = path.join(INVOICE_DATA, id + '.json');
    if (req.method === 'PUT') {
      writeFile(file, JSON.stringify(JSON.parse(await body(req, 5e6)), null, 2) + '\n');
      return send(res, 200, { ok: true });
    }
    if (req.method === 'DELETE') {
      // Deleted invoices are moved aside, not erased.
      if (fs.existsSync(file)) fs.renameSync(file, path.join(DELETED, id + '-' + Date.now() + '.json'));
      return send(res, 200, { ok: true });
    }
  }
  if (what === 'pdf' && req.method === 'POST') {
    const name = path.basename(String(url.searchParams.get('name') || '')).replace(/[\\/:*?"<>|\x00-\x1f]+/g, ' ').trim();
    if (!/^[^.].*\.pdf$/i.test(name) || name.length > 200) return send(res, 400, 'Bad file name');
    const data = await body(req, 50e6);
    if (data.subarray(0, 5).toString() !== '%PDF-') return send(res, 400, 'Not a PDF');
    writeFile(path.join(PDFS, name), data);
    return send(res, 200, { path: 'invoices/' + name });
  }
  send(res, 404, 'Not found');
}

const server = http.createServer(async (req, res) => {
  try {
    // Only answer requests addressed to this computer.
    if (!/^(localhost|127\.0\.0\.1)(:\d+)?$/.test(req.headers.host || '')) return send(res, 403, 'Forbidden');
    const url = new URL(req.url, 'http://localhost');
    if (url.pathname.startsWith('/api/')) return await api(req, res, url);
    if (req.method !== 'GET') return send(res, 405, 'Method not allowed');
    const file = path.join(APP, path.normalize(decodeURIComponent(url.pathname === '/' ? '/index.html' : url.pathname)));
    if (!file.startsWith(APP + path.sep) || !TYPES[path.extname(file)] || !fs.existsSync(file)) return send(res, 404, 'Not found');
    res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)], 'Cache-Control': 'no-store' });
    fs.createReadStream(file).pipe(res);
  } catch (e) {
    if (!res.headersSent) send(res, e.status || (e instanceof SyntaxError ? 400 : 500), e.status || e instanceof SyntaxError ? 'Bad request' : 'Something went wrong');
    if (!e.status && !(e instanceof SyntaxError)) console.error(e);
  }
});

server.on('error', e => {
  console.error(e.code === 'EADDRINUSE' ? `Port ${PORT} is already in use. The invoice maker may already be running, or try: PORT=4174 node server.js` : e.message);
  process.exit(1);
});
server.listen(PORT, '127.0.0.1', () => {
  const link = `http://localhost:${PORT}`;
  console.log(`JBT invoice maker is running at ${link}\nPress Ctrl+C to stop.`);
  if (!process.argv.includes('--no-open')) {
    const cmd = process.platform === 'darwin' ? 'open' : process.platform === 'win32' ? 'explorer' : 'xdg-open';
    try { require('child_process').spawn(cmd, [link], { stdio: 'ignore', detached: true }).on('error', () => {}).unref(); } catch {}
  }
});
