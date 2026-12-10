/* Qirol Shahar - desktop build. The game runs from files inside the app, served on this computer only
   (http://127.0.0.1, a fixed port so saved settings stay), and every script, decoder
   and font the web version takes from a CDN is answered from the copy in vendor/, so nothing streams from the
   internet while playing (only online multiplayer and the AI voice server still need a connection). */
const { app, BrowserWindow, protocol, net, session, Menu, shell } = require('electron');
const path = require('path');
const fs = require('fs');
const http = require('http');

const GAME = path.join(__dirname, 'game');
const VENDOR = path.join(__dirname, 'vendor');
const VENDOR_HOSTS = new Set(['cdn.jsdelivr.net', 'cdnjs.cloudflare.com', 'unpkg.com', 'fonts.googleapis.com', 'fonts.gstatic.com']);

/* the GPU: the discrete card on laptops with two, no blocklist, no throttling when the window loses focus */
app.commandLine.appendSwitch('force_high_performance_gpu');
app.commandLine.appendSwitch('ignore-gpu-blocklist');
app.commandLine.appendSwitch('enable-gpu-rasterization');
app.commandLine.appendSwitch('enable-zero-copy');
app.commandLine.appendSwitch('disable-background-timer-throttling');
app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required');
/* the page reads this to start on the best graphics setting */
app.userAgentFallback = app.userAgentFallback + ' QirolShaharDesktop/' + app.getVersion();

function inside(root, p) { const r = path.resolve(root, p); return r === root || r.startsWith(root + path.sep) ? r : null; }
function vendorFile(u) {
  const f = inside(VENDOR, path.join(u.hostname, decodeURIComponent(u.pathname), u.hostname === 'fonts.googleapis.com' ? 'index.css' : ''));
  return f && fs.existsSync(f) && fs.statSync(f).isFile() ? f : null;
}
const TYPES = { '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'application/javascript', '.mjs': 'application/javascript', '.json': 'application/json', '.wasm': 'application/wasm',
  '.woff2': 'font/woff2', '.woff': 'font/woff', '.glb': 'model/gltf-binary', '.bin': 'application/octet-stream', '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg',
  '.webp': 'image/webp', '.svg': 'image/svg+xml', '.ktx2': 'image/ktx2', '.mp3': 'audio/mpeg', '.ogg': 'audio/ogg', '.m4a': 'audio/mp4', '.wav': 'audio/wav', '.txt': 'text/plain' };
/* the game's own files, with byte ranges for the music and sounds */
function serveGame() {
  const srv = http.createServer((req, res) => {
    let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
    if (p === '/' || p === '') p = '/index.html';
    const f = inside(GAME, '.' + p);
    let st = null; try { st = f && fs.statSync(f); } catch (e) {}
    if (!st || !st.isFile()) { if (process.env.QS_LOG) console.log('404', p); res.writeHead(404); res.end(); return; }
    const type = TYPES[path.extname(f).toLowerCase()] || 'application/octet-stream';
    const m = /bytes=(\d*)-(\d*)/.exec(req.headers.range || '');
    if (m) {
      const a = m[1] ? +m[1] : Math.max(0, st.size - +m[2]), b = m[1] && m[2] ? Math.min(+m[2], st.size - 1) : st.size - 1;
      if (a >= st.size || a > b) { res.writeHead(416, { 'content-range': 'bytes */' + st.size }); res.end(); return; }
      res.writeHead(206, { 'content-type': type, 'content-length': b - a + 1, 'content-range': `bytes ${a}-${b}/${st.size}`, 'accept-ranges': 'bytes' });
      fs.createReadStream(f, { start: a, end: b }).pipe(res);
    } else {
      res.writeHead(200, { 'content-type': type, 'content-length': st.size, 'accept-ranges': 'bytes', 'cache-control': 'no-cache' });
      if (req.method === 'HEAD') res.end(); else fs.createReadStream(f).pipe(res);
    }
  });
  return new Promise(resolve => {
    srv.once('error', () => srv.listen(0, '127.0.0.1', () => resolve(srv.address().port)));
    srv.listen(47321, '127.0.0.1', () => resolve(srv.address().port));
  });
}

app.whenReady().then(async () => {
  const port = await serveGame();
  /* CDN requests: answered from the bundled copy when there is one, otherwise passed on to the network */
  protocol.handle('https', async req => {
    const u = new URL(req.url);
    if (VENDOR_HOSTS.has(u.hostname)) {
      const f = vendorFile(u);
      if (f) {
        const body = fs.readFileSync(f);
        return new Response(body, { headers: { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream', 'access-control-allow-origin': '*' } });
      }
    }
    if (process.env.QS_LOG) console.log('NET', req.url);
    return net.fetch(req, { bypassCustomProtocolHandlers: true });
  });
  /* microphone for the in-game voice chat */
  session.defaultSession.setPermissionRequestHandler((wc, perm, cb) => cb(['media', 'fullscreen', 'pointerLock', 'clipboard-sanitized-write'].includes(perm)));

  Menu.setApplicationMenu(null);
  const win = new BrowserWindow({
    width: 1600, height: 900, show: false, backgroundColor: '#06080c', title: 'Qirol Shahar',
    icon: path.join(__dirname, 'build', 'icon.png'),
    webPreferences: { backgroundThrottling: false, contextIsolation: true, nodeIntegration: false, spellcheck: false }
  });
  win.maximize();
  win.once('ready-to-show', () => win.show());
  win.loadURL(`http://127.0.0.1:${port}/index.html`);
  /* F11 full screen; outside links (Telegram share...) open in the normal browser */
  win.webContents.on('before-input-event', (e, input) => {
    if (input.type === 'keyDown' && input.key === 'F11') { win.setFullScreen(!win.isFullScreen()); e.preventDefault(); }
  });
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https?:/.test(url)) shell.openExternal(url); return { action: 'deny' }; });
});
app.on('window-all-closed', () => app.quit());
