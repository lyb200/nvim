// 轻量实时预览服务器（零依赖，Node 内置模块）
// 用法: node live-server.js <根目录> <端口>
// 特性: 静态文件服务 + 保存后浏览器自动刷新（SSE）

const http = require('http');
const fs = require('fs');
const path = require('path');
const nodeUrl = require('url');

const root = path.resolve(process.argv[2] || process.cwd());
const port = parseInt(process.argv[3] || '3999', 10);
const clients = new Set();

const mime = {
  '.html': 'text/html; charset=utf-8',
  '.htm': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.ttf': 'font/ttf',
  '.map': 'application/json; charset=utf-8',
};

const inject = [
  '<script>',
  '(function(){',
  '  try {',
  '    var es = new EventSource("/__reload");',
  '    es.onmessage = function(e){ if (e.data === "reload") { location.reload(); } };',
  '  } catch (err) { console.log("live reload unavailable", err); }',
  '})();',
  '</script>',
].join('\n');

function broadcast() {
  for (const res of clients) {
    try { res.write('data: reload\n\n'); } catch (e) { clients.delete(res); }
  }
}

const server = http.createServer((req, res) => {
  const parsed = nodeUrl.parse(req.url);
  let rel = decodeURIComponent(parsed.pathname || '/');

  if (rel === '/__reload') {
    res.writeHead(200, {
      'Content-Type': 'text/event-stream',
      'Cache-Control': 'no-cache',
      'Connection': 'keep-alive',
      'Access-Control-Allow-Origin': '*',
    });
    res.write('retry: 500\n\n');
    clients.add(res);
    req.on('close', () => clients.delete(res));
    return;
  }

  let file = path.join(root, rel);
  // 防目录穿越
  if (!file.startsWith(root)) {
    res.writeHead(403, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('403 forbidden');
    return;
  }

  fs.stat(file, (err, st) => {
    if (!err && st.isDirectory()) {
      file = path.join(file, 'index.html');
    }
    fs.stat(file, (err2, st2) => {
      if (err2 || !st2.isFile()) {
        // 目录列表，方便挑选文件
        if (!err && st.isDirectory()) {
          fs.readdir(file, (e3, names) => {
            if (e3) { res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' }); res.end('404'); return; }
            const items = names.map(n => {
              const p2 = path.join(file, n);
              let isDir = false;
              try { isDir = fs.statSync(p2).isDirectory(); } catch (e) {}
              return `<li><a href="${encodeURIComponent(n)}${isDir ? '/' : ''}">${n}${isDir ? '/' : ''}</a></li>`;
            }).join('');
            res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
            res.end(`<!doctype html><meta charset="utf-8"><title>${rel}</title><h3>${rel}</h3><ul>${items}</ul>`);
          });
          return;
        }
        res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
        res.end('404 ' + rel);
        return;
      }

      const ext = path.extname(file).toLowerCase();
      const type = mime[ext] || 'application/octet-stream';

      if (ext === '.html' || ext === '.htm') {
        fs.readFile(file, 'utf8', (e4, data) => {
          if (e4) { res.writeHead(500); res.end('read error'); return; }
          let out = data;
          const idx = out.toLowerCase().lastIndexOf('</body>');
          out = idx >= 0 ? out.slice(0, idx) + inject + out.slice(idx) : out + inject;
          res.writeHead(200, { 'Content-Type': type, 'Cache-Control': 'no-cache' });
          res.end(out);
        });
      } else {
        res.writeHead(200, { 'Content-Type': type, 'Cache-Control': 'no-cache' });
        fs.createReadStream(file).pipe(res);
      }
    });
  });
});

// 监听文件变化
let timer = null;
function scheduleBroadcast() {
  if (timer) clearTimeout(timer);
  timer = setTimeout(broadcast, 120);
}

try {
  fs.watch(root, { recursive: true }, (evt, filename) => {
    if (!filename) return;
    if (!/\.(html?|css|js|json|svg)$/i.test(filename)) return;
    if (/[\\/]node_modules[\\/]|[\\/]\.git[\\/]/.test(filename)) return;
    scheduleBroadcast();
  });
} catch (e) {
  // recursive 不受支持时退回非递归
  try {
    fs.watch(root, (evt, filename) => {
      if (filename && /\.(html?|css|js|json|svg)$/i.test(filename)) scheduleBroadcast();
    });
  } catch (e2) { /* 忽略 */ }
}

server.on('error', (e) => {
  console.log('LIVE_SERVER_ERROR ' + e.code + ' ' + e.message);
  process.exit(1);
});

server.listen(port, '127.0.0.1', () => {
  console.log('LIVE_SERVER_READY http://127.0.0.1:' + port + '/  root=' + root);
});