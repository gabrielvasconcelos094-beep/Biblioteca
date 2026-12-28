// Guarda o app no aparelho, para abrir sem internet. Cada versão tem a sua gaveta. A
// nova toma o lugar assim que termina de baixar: a página aberta já tem na memória tudo
// o que usa e segue como está, e a próxima abertura é na versão nova. Até a 1.29.0 era
// preciso fechar o app por completo, e quem só saía dele ficava meses na antiga.
// montar.py preenche a versão e a lista.
const DRAWER = 'biblio-{{VERSAO}}';
const CORE = {{LISTA}};

// 1.20.0 e 1.20.0-2, em que o toque falhava ou caía fora do lugar em alguns iPhones:
// quem está nelas mal consegue usar o app, então a página recarrega na hora.
const BROKEN = ['biblio-c75c6febd5ee', 'biblio-489f49c905b6'];
const rescue = async () => (await caches.keys()).some((k) => BROKEN.includes(k));

self.addEventListener('install', (e) => e.waitUntil((async () => {
  const c = await caches.open(DRAWER);
  await c.addAll(CORE.map((u) => new Request(u, { cache: 'reload' })));
  await self.skipWaiting();
})()));
self.addEventListener('activate', (e) => e.waitUntil((async () => {
  const again = await rescue();
  for (const k of await caches.keys()) if (k.startsWith('biblio-') && k !== DRAWER && k !== 'biblio-letras') await caches.delete(k);
  await self.clients.claim();
  if (again) for (const w of await self.clients.matchAll({ type: 'window' })) w.navigate(w.url).catch(() => {});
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
  if (u.origin !== location.origin || u.pathname.startsWith('/_fontes/') || !u.href.startsWith(self.registration.scope)) return;
  if (e.request.mode === 'navigate') return e.respondWith(kept(new Request('./'), DRAWER));
  e.respondWith(kept(e.request, DRAWER));
});
