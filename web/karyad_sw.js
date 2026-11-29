// Keeps the app's files on the device so repeat visits open instantly and
// work offline. Every deploy writes a new VERSION here (see ci.yml), which
// installs a fresh cache and drops the old one, so files from two builds
// are never mixed.
const VERSION = 'dev';
const CACHE = `karyad-${VERSION}`;

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      for (const key of await caches.keys()) {
        if (key.startsWith('karyad-') && key !== CACHE) await caches.delete(key);
      }
      await self.clients.claim();
    })(),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  // Only our own files; fonts and anything else from other hosts go
  // straight to the network as usual.
  if (url.origin !== self.location.origin) return;
  if (url.pathname.endsWith('karyad_sw.js')) return;
  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE);
      const key = request.mode === 'navigate' ? new URL('./', self.location).href : request;
      const cached = await cache.match(key, { ignoreSearch: true });
      if (cached) return cached;
      const response = await fetch(request);
      if (response.ok && response.type === 'basic') {
        await cache.put(key, response.clone());
      }
      return response;
    })(),
  );
});
