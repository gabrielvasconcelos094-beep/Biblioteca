// Guarda o app no aparelho, para abrir sem internet. Cada versão tem a sua
// gaveta: a nova só entra quando a antiga estiver fechada, e nunca se misturam.
// montar.py preenche a versão e a lista.
const DRAWER = 'biblio-{{VERSAO}}';
const CORE = {{LISTA}};

self.addEventListener('install', (e) => e.waitUntil(caches.open(DRAWER).then((c) => c.addAll(CORE.map((u) => new Request(u, { cache: 'reload' }))))));
self.addEventListener('activate', (e) => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k !== DRAWER && k !== 'biblio-letras') await caches.delete(k);
  await self.clients.claim();
})()));

async function kept(request, drawer) {
  const c = await caches.open(drawer);
  const hit = await c.match(request, { ignoreSearch: true });
  if (hit) return hit;
  const r = await fetch(request);
  if (r.ok) c.put(request, r.clone());
  return r;
}

self.addEventListener('fetch', (e) => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET') return;
  // Letras de alfabetos que o app não traz.
  if (u.host === 'fonts.gstatic.com') return e.respondWith(kept(e.request, 'biblio-letras'));
  if (u.origin !== location.origin || u.pathname.startsWith('/_fontes/')) return;
  if (e.request.mode === 'navigate') return e.respondWith(kept(new Request('./'), DRAWER));
  e.respondWith(kept(e.request, DRAWER));
});
