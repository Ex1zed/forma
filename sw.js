const prefix = `forma-web:${self.registration.scope}:`;
const release = '7';
const cacheName = prefix + release;
const assets = [
  './', './styles.css', './app.mjs', './domain.mjs', './backup.mjs',
  './manifest.webmanifest', './icon-192.png', './icon-512.png',
].map(path => new URL(path, self.registration.scope).href);
const home = assets[0];
const index = new URL('index.html', home).href;

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    try {
      const cache = await caches.open(cacheName);
      await cache.addAll(assets.map(url => new Request(url, { cache: 'reload' })));
      const shell = await cache.match(home);
      const html = await shell?.text();
      const modules = await Promise.all(assets.filter(url => url.endsWith('.mjs')).map(url => cache.match(url)));
      if (!html?.includes(`name="forma-release" content="${release}"`) ||
          modules.some(response => !/^(?:text|application)\/javascript\b/i.test(response?.headers.get('Content-Type') ?? ''))) {
        throw new Error('The offline cache did not receive a complete matching release.');
      }
    } catch (error) {
      await caches.delete(cacheName);
      throw error;
    }
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', event => {
  event.waitUntil(caches.keys().then(keys => Promise.all(keys
    .filter(key => key.startsWith(prefix) && key !== cacheName)
    .map(key => caches.delete(key)))).then(() => self.clients.claim()));
});

self.addEventListener('message', event => {
  const port = event.ports[0];
  if (event.data !== 'forma-offline-status' || !port) return;
  event.waitUntil((async () => {
    try {
      const cache = await caches.open(cacheName);
      const responses = await Promise.all(assets.map(url => cache.match(url)));
      port.postMessage(responses.every(response => Boolean(response?.ok)));
    } catch {
      port.postMessage(false);
    }
  })());
});

self.addEventListener('fetch', event => {
  const { request } = event;
  const url = new URL(request.url);
  const navigation = request.mode === 'navigate' &&
    (url.origin + url.pathname === home || url.origin + url.pathname === index);
  if (request.method !== 'GET' || (!navigation && !assets.includes(request.url))) return;
  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    const key = navigation ? home : request.url;
    const saved = await cache.match(key);
    if (saved) return saved;
    const response = await fetch(request);
    if (response.ok && response.type === 'basic') {
      await cache.put(key, response.clone());
    }
    return response;
  })());
});
