import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';

const files = new Map([
  ['/index.html', 'text/html'],
  ['/styles.css', 'text/css'],
  ['/ride-map.js', 'text/javascript'],
  ['/demo-data.js', 'text/javascript'],
  ['/vendor/maplibre-gl.css', 'text/css'],
  ['/vendor/maplibre-gl.js', 'text/javascript']
]);

const preview = createServer(async (request, response) => {
  const pathname = new URL(request.url, 'http://127.0.0.1').pathname;
  const file = pathname === '/' ? '/index.html' : pathname;
  const type = files.get(file);
  if (!type) {
    response.writeHead(404).end();
    return;
  }

  try {
    const body = await readFile(new URL('.' + file, import.meta.url));
    response.writeHead(200, { 'Content-Type': type + '; charset=utf-8' }).end(body);
  } catch {
    response.writeHead(404).end();
  }
});

// 仅监听本机，定位权限可在浏览器的安全上下文中体验。
preview.listen(0, '127.0.0.1', () => {
  console.log('http://127.0.0.1:' + preview.address().port + '/');
});
