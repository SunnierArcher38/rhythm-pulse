const CACHE_NAME = 'rhythm-pulse-v19';
const APP_SCOPE = self.registration.scope;

self.addEventListener('install', (e) => {
  // Don't skipWaiting here: activate only on the next page load (or explicit SKIP_WAITING)
  // so a deploy can't hard-reload a game that's in progress.
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches.keys().then((keys) =>
      // Only delete caches that belong to this app - the origin is shared with other GitHub Pages projects
      Promise.all(keys.filter((k) => k.startsWith('rhythm-pulse-')).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  );
});

self.addEventListener('message', (e) => {
  if (e.data && e.data.type === 'SKIP_WAITING') {
    self.skipWaiting();
  }
});

self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET') return;
  if (e.request.url.includes('api.audius.co') || e.request.url.includes('api.jamendo.com') || e.request.url.includes('api.deezer.com') || e.request.url.includes('supabase.co')) return;
  if (e.request.headers.get('range')) return;

  const cacheRequest = async (response) => {
    if (!response.ok) return;
    const cache = await caches.open(CACHE_NAME);
    await cache.put(e.request, response.clone());
  };

  e.respondWith(
    fetch(e.request).then(response => {
      e.waitUntil(cacheRequest(response));
      return response;
    }).catch(async () => {
      const cached = await caches.match(e.request, { ignoreSearch: true });
      if (cached) return cached;
      if (e.request.mode === 'navigate') {
        return (await caches.match(APP_SCOPE)) || (await caches.match(APP_SCOPE + 'index.html')) || Response.error();
      }
      return Response.error();
    })
  );
});
