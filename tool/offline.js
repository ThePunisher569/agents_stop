// Precache the app and the CanvasKit variant actually used in this browser.
const prefix = 'field-journal-' + self.registration.scope + '-';
const current = prefix + 'BUILD_ID';
const files = /*FILE_LIST*/[];
const scope = self.registration.scope;
const asset = path => new URL(path, scope).href;
self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(current);
    const variant = /Chrom(e|ium)\//.test(navigator.userAgent) ? 'chromium/' : '';
    const urls = [...files, 'canvaskit/' + variant + 'canvaskit.js',
      'canvaskit/' + variant + 'canvaskit.wasm'];
    await cache.addAll(urls.map(path => new Request(asset(path), {cache:'reload'})));
  })());
});
self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const names = await caches.keys();
    await Promise.all(names.filter(name => name.startsWith(prefix) && name !== current)
      .map(name => caches.delete(name)));
    await self.clients.claim();
  })());
});
self.addEventListener('fetch', event => {
  const req = event.request;
  if (req.method !== 'GET' || !req.url.startsWith(scope)) return;
  const key = req.mode === 'navigate' ? asset('index.html') : req.url.split('?')[0];
  event.respondWith((async () => {
    const cache = await caches.open(current);
    const hit = await cache.match(key);
    if (hit) return hit;
    const response = await fetch(req);
    if (key.startsWith(asset('canvaskit/')) && response.ok) {
      await cache.put(key, response.clone());
    }
    return response;
  })());
});
