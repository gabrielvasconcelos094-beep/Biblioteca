// O que o Biblio pede ao iPhone. A parte em Dart está em lib/web/page.dart.
(() => {
  'use strict';
  const doc = document;
  const apple = /iPhone|iPad|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  const installed = navigator.standalone === true || matchMedia('(display-mode: standalone)').matches;
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));

  // Do iOS 26 em diante, qualquer site da Tela de Início abre como aplicativo. Com
  // manifesto ou etiquetas de barra de status, ele usa um caminho antigo em que a
  // página desce e o toque não (WebKit 301994). Antes do 26, sem isto ela abriria
  // como uma aba. No app já instalado, nada disso é preciso.
  // O 26 ainda se apresenta como 18: quem o entrega é o que ele sabe fazer.
  const modern = !!window.CSS?.supports?.('animation-timeline', 'scroll()');
  if (!installed && (!apple || !modern)) {
    const link = doc.createElement('link');
    link.rel = 'manifest';
    link.href = 'manifest.json';
    const app = doc.createElement('meta');
    app.name = 'apple-mobile-web-app-capable';
    app.content = 'yes';
    doc.head.append(link, app);
  }

  // Sem um ouvinte de toque, o Safari às vezes não entrega os toques à página.
  for (const t of [window, doc, doc.body]) t.addEventListener('touchstart', () => {}, { passive: true, capture: true });

  // Ao fechar o teclado, o iPhone pode deixar a página rolada: ela parece no lugar,
  // mas o toque cai em outro ponto.
  const typing = () => /^(INPUT|TEXTAREA)$/.test(doc.activeElement?.tagName ?? '');
  function settle() {
    if (typing()) return;
    if (window.scrollX || window.scrollY) window.scrollTo(0, 0);
    for (const e of [doc.documentElement, doc.body]) if (e.scrollTop) e.scrollTop = 0;
    // No 26, a parte visível às vezes não volta ao topo depois do teclado (WebKit
    // 297779), e só uma rolagem de verdade a acorda.
    const v = window.visualViewport;
    if (apple && v && v.offsetTop > .5 && nudges < 3) {
      nudges++;
      doc.documentElement.style.height = 'calc(100% + 1px)';
      window.scrollTo(0, 1);
      window.scrollTo(0, 0);
      doc.documentElement.style.height = '';
    }
  }
  let nudges = 0;
  for (const type of ['focusout', 'orientationchange']) window.addEventListener(type, () => { nudges = 0; }, true);
  const settleSoon = () => { for (const ms of [0, 100, 350, 800]) setTimeout(settle, ms); };
  for (const type of ['pageshow', 'resize', 'orientationchange', 'focusout', 'scroll']) window.addEventListener(type, settleSoon, true);
  doc.addEventListener('visibilitychange', settleSoon);
  window.visualViewport?.addEventListener('resize', settleSoon);

  // Uma folha sobre o app, em HTML: o toque num botão dela vale, para o iPhone,
  // como pedido da pessoa (o compartilhar exige isso).
  function sheet(html, whole = false) {
    const el = doc.createElement('div');
    el.className = whole ? 'folha inteira' : 'folha';
    el.innerHTML = '<div role="dialog" aria-modal="true">' + html + '</div>';
    for (const type of ['pointerdown', 'pointerup', 'touchstart', 'touchend', 'wheel']) el.addEventListener(type, (e) => e.stopPropagation());
    doc.body.append(el);
    el.querySelector('button')?.focus();
    return el;
  }

  // ── abertura ──────────────────────────────────────────────────────────────
  const shareIcon = '<svg viewBox="0 0 24 24" fill="none" stroke="#6b2c5c" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 15V3m0 0L8 7m4-4 4 4M7 11H5v10h14V11h-2"/></svg>';

  function ready(go) {
    if (!apple || installed || sessionStorage.getItem('no-navegador')) return go();
    // O ícone guarda este endereço: assim se sabe de que versão ele é.
    history.replaceState(null, '', '?icone=2');
    // Os livros anotados no Safari não passam para o app instalado: instala-se antes.
    const el = sheet(`<h1>Ponha o Biblio na Tela de Início</h1>
      <p>Assim ele abre como um aplicativo, em tela cheia e sem internet.</p>
      <ol><li>No Safari, toque em Compartilhar ${shareIcon}</li>
      <li>Escolha <b>Adicionar à Tela de Início</b></li>
      <li>Abra o Biblio pelo ícone novo e comece por lá</li></ol>
      <p>O que for anotado aqui no navegador não aparece no aplicativo.</p>
      <button class="leve">Só experimentar aqui</button><p class="versao">Versão {{VERSAO}}</p>`, true);
    el.querySelector('button').onclick = () => {
      sessionStorage.setItem('no-navegador', '1');
      el.remove();
      go();
    };
  }
  window.addEventListener('flutter-first-frame', () => doc.getElementById('abertura')?.remove());

  // Só uma página de cada vez mexe no banco. Ao recarregar, a anterior demora um
  // instante para soltar a trava.
  async function own() {
    if (!navigator.locks) return true;
    const hold = () => new Promise((said) => {
      navigator.locks.request('biblio', { ifAvailable: true }, (lock) => {
        said(!!lock);
        return lock ? new Promise(() => {}) : undefined;
      });
    });
    for (let i = 0; i < 15; i++) {
      if (await hold()) return true;
      await wait(200);
    }
    sheet(`<h1>O Biblio já está aberto</h1><p>Ele está em outra aba deste navegador. Feche a outra para continuar aqui: assim os dados não se misturam.</p><button>Tentar de novo</button>`, true)
      .querySelector('button').onclick = () => location.reload();
    return false;
  }

  // Pede ao navegador que não apague os dados por conta própria.
  const persist = () => { navigator.storage?.persist?.().catch(() => {}); };

  let lost = false;
  function reload() {
    lost = true;
    if (doc.visibilityState === 'visible') location.reload();
  }
  doc.addEventListener('visibilitychange', () => {
    if (doc.visibilityState !== 'visible') return;
    if (lost) return location.reload();
    if (awake) keepOn(true);
    navigator.serviceWorker?.getRegistration().then((r) => r?.update()).catch(() => {});
  });

  // ── bordas da tela ────────────────────────────────────────────────────────
  const probe = doc.createElement('div');
  probe.style.cssText = 'position:fixed;visibility:hidden;pointer-events:none;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
  doc.body.append(probe);
  const insets = () => {
    const s = getComputedStyle(probe);
    return [s.paddingTop, s.paddingRight, s.paddingBottom, s.paddingLeft].map((v) => parseFloat(v) || 0);
  };
  const api = { onInsets: null };
  let before = '';
  const moved = () => {
    const now = insets().join();
    if (now !== before) { before = now; api.onInsets?.(); }
  };
  window.addEventListener('resize', moved);
  window.addEventListener('orientationchange', () => setTimeout(moved, 300));

  // ── arquivos ──────────────────────────────────────────────────────────────
  function download(files) {
    for (const f of files) {
      const a = doc.createElement('a');
      a.href = URL.createObjectURL(f);
      a.download = f.name;
      doc.body.append(a);
      a.click();
      a.remove();
      setTimeout(() => URL.revokeObjectURL(a.href), 60000);
    }
    return true;
  }

  async function share(items, text, title) {
    const files = [...items].map((i) => new File([i.bytes], i.name, { type: i.type }));
    const data = {};
    if (files.length) data.files = files;
    if (text) data.text = text;
    if (title && !files.length) data.title = title;
    if (!navigator.share || (files.length && !navigator.canShare?.({ files }))) {
      if (files.length) return download(files);
      await navigator.clipboard.writeText(text);
      return true;
    }
    const attempt = async () => {
      try {
        await navigator.share(data);
        return true;
      } catch (e) {
        if (e.name === 'AbortError') return false;
        throw e;
      }
    };
    try {
      return await attempt();
    } catch (e) {
      if (e.name !== 'NotAllowedError') throw e;
    }
    // Montar o arquivo demorou e o toque já não vale: pede outro.
    return new Promise((done, fail) => {
      const el = sheet(`<h1>${files.length > 1 ? 'Os arquivos estão prontos' : files.length ? 'O arquivo está pronto' : 'Está pronto'}</h1>
        <p>Dá para mandar a outro app${files.length ? ' ou guardar no iPhone' : ''}.</p><button>Enviar ou salvar</button><button class="leve">Cancelar</button>`);
      const [go, no] = el.querySelectorAll('button');
      go.onclick = () => attempt().then(done, fail).finally(() => el.remove());
      no.onclick = () => { el.remove(); done(false); };
    });
  }

  function pick() {
    return new Promise((done, fail) => {
      const i = doc.createElement('input');
      i.type = 'file';
      i.style.display = 'none';
      const end = (v) => { i.remove(); done(v); };
      i.onchange = () => {
        const f = i.files[0];
        if (!f) return end(null);
        f.arrayBuffer().then((b) => end(new Uint8Array(b)), (e) => { i.remove(); fail(e); });
      };
      i.oncancel = () => end(null);
      doc.body.append(i);
      i.click();
    });
  }

  const openUrl = (url) => {
    const w = window.open(url, '_blank');
    if (w) w.opener = null;
    return !!w;
  };

  // ── perguntas ao Google ───────────────────────────────────────────────────
  // "Que livro é este ISBN?" o Google só responde a outro site como um script. Ele
  // roda numa moldura isolada, sem acesso à página nem aos livros guardados, e de lá
  // só volta um texto. Nulo = sem resposta.
  function askScript(url) {
    return new Promise((done) => {
      const f = doc.createElement('iframe');
      f.setAttribute('sandbox', 'allow-scripts');
      f.setAttribute('aria-hidden', 'true');
      f.style.display = 'none';
      const end = (text) => {
        clearTimeout(late);
        window.removeEventListener('message', heard);
        f.remove();
        done(text);
      };
      const heard = (e) => { if (e.source === f.contentWindow) end(typeof e.data === 'string' ? e.data : null); };
      const late = setTimeout(() => end(null), 10000);
      window.addEventListener('message', heard);
      const src = url.replaceAll('&', '&amp;').replaceAll('"', '&quot;').replaceAll('<', '&lt;');
      f.srcdoc = `<meta name="referrer" content="no-referrer"><script>const say = (d) => parent.postMessage(d, '*'); function biblioOuve(d) { say(JSON.stringify(d)); }</script><script src="${src}" onload="say(null)" onerror="say(null)"></script>`;
      doc.body.append(f);
    });
  }

  // ── tela acesa e bipe ─────────────────────────────────────────────────────
  let awake = false, lock = null;
  async function keepOn(on) {
    awake = on;
    try {
      if (on && !(lock && !lock.released)) lock = await navigator.wakeLock?.request('screen') ?? null;
      if (!awake) { lock?.release(); lock = null; }
    } catch { /* bateria fraca ou iPhone antigo: a tela apaga como sempre */ }
  }

  let audio = null;
  // O iPhone só deixa tocar som depois de um toque na tela.
  window.addEventListener('pointerdown', () => { if (audio?.state === 'suspended') audio.resume(); }, true);
  window.addEventListener('pointerup', () => { audio ??= window.AudioContext ? new AudioContext() : null; }, { capture: true, once: true });
  function beep() {
    if (!audio || audio.state !== 'running') return;
    const o = audio.createOscillator(), g = audio.createGain(), t = audio.currentTime;
    o.frequency.value = 1050;
    g.gain.setValueAtTime(.18, t);
    g.gain.exponentialRampToValueAtTime(.001, t + .13);
    o.connect(g).connect(audio.destination);
    o.start(t);
    o.stop(t + .14);
  }

  // ── câmera e fotos ────────────────────────────────────────────────────────
  // O leitor é o ZXing, servido daqui mesmo. O identificador é o que o leitor ao
  // vivo procura: com ele, não vai buscar outro na internet.
  function script(src, id) {
    return new Promise((done, fail) => {
      const s = doc.createElement('script');
      if (id) s.id = id;
      s.src = src;
      s.onload = () => done();
      s.onerror = () => { s.remove(); fail(new Error('não carregou ' + src)); };
      doc.head.append(s);
    });
  }
  let zxing = null;
  const reader = () => (zxing ??= script('leitor/zxing.js', 'mobile-scanner-zxing-wasm').then(() => {
    const base = new URL('leitor/', doc.baseURI).href;
    ZXingWASM.prepareZXingModule({ overrides: { locateFile: (path) => base + path } });
  }).catch((e) => { zxing = null; throw e; }));
  reader().catch(() => {});

  async function barcodes(url) {
    await reader();
    const photo = await (await fetch(url)).blob();
    const found = await ZXingWASM.readBarcodes(photo, { tryHarder: true, tryRotate: true, tryInvert: true, formats: ['EAN13'], maxNumberOfSymbols: 8 });
    return found.filter((r) => r.isValid).map((r) => r.text);
  }

  // Congelada = o vídeo diz que toca, mas não anda, ou só manda preto.
  let last = { t: -1, since: 0, dark: 0 };
  const speck = doc.createElement('canvas');
  speck.width = speck.height = 12;
  function cameraStuck() {
    const v = doc.querySelector('video');
    const track = v?.srcObject?.getVideoTracks?.()[0];
    const now = performance.now();
    if (!v || !track || v.paused || doc.visibilityState !== 'visible') { last = { t: -1, since: now, dark: now }; return false; }
    if (track.readyState === 'ended') return true;
    if (v.currentTime !== last.t) { last.t = v.currentTime; last.since = now; }
    let light = true;
    if (v.videoWidth) {
      const c = speck.getContext('2d', { willReadFrequently: true });
      c.drawImage(v, 0, 0, 12, 12);
      light = c.getImageData(0, 0, 12, 12).data.some((x, i) => i % 4 !== 3 && x > 0);
    }
    if (light) last.dark = now;
    if (now - last.since < 3500 && now - last.dark < 5000) return false;
    last = { t: -1, since: now, dark: now };
    return true;
  }

  // Texto de uma foto: Tesseract, também daqui. Só desce na primeira vez.
  let ocr = null;
  const words = () => (ocr ??= script('leitor/tesseract.js').then(() => {
    const base = new URL('leitor/', doc.baseURI).href;
    return Tesseract.createWorker(['por', 'eng'], 1, { workerPath: base + 'tesseract-worker.js', corePath: base + 'nucleo', langPath: base + 'idiomas', gzip: true });
  }).catch((e) => { ocr = null; throw e; }));

  async function read(url) {
    try {
      const w = await words();
      const bitmap = await createImageBitmap(await (await fetch(url)).blob());
      const { data } = await w.recognize(url, {}, { blocks: true, text: false });
      const out = { width: bitmap.width, height: bitmap.height, words: [], boxes: [] };
      bitmap.close();
      let line = 0;
      for (const [b, block] of (data.blocks ?? []).entries()) {
        for (const par of block.paragraphs) {
          for (const l of par.lines) {
            for (const word of l.words) {
              if (word.confidence < 25 || !word.text.trim()) continue;
              out.words.push(word.text);
              out.boxes.push(word.bbox.x0, word.bbox.y0, word.bbox.x1, word.bbox.y1, line, b);
            }
            line++;
          }
        }
      }
      return out;
    } catch (e) {
      console.warn('leitura da foto', e);
      return null;
    }
  }

  window.biblio = Object.assign(api, { sheet, apple, installed, modern, version: '{{VERSAO}}', ready, own, persist, reload, insets, share, pick, openUrl, askScript, keepOn, beep, barcodes, read, cameraStuck });

  if ('serviceWorker' in navigator) {
    window.addEventListener('load', () => navigator.serviceWorker.register('sw.js').catch(() => {}));
    // Chegou uma versão nova. Ela entra na próxima abertura, ou agora, se a pessoa quiser:
    // recarregar sem perguntar perderia o que ela estivesse escrevendo.
    let fresh = false;
    let had = !!navigator.serviceWorker.controller; // a primeira troca é só a instalação
    const offer = () => {
      if (!fresh || doc.visibilityState !== 'visible' || typing() || doc.querySelector('.folha')) return;
      fresh = false;
      const el = sheet(`<h1>Chegou uma versão nova</h1><p>Seus livros continuam aqui. Se estiver no meio de um cadastro ou de uma nota, salve antes.</p>
        <button>Abrir a versão nova</button><button class="leve">Depois</button>`);
      const [now, later] = el.querySelectorAll('button');
      now.onclick = () => location.reload();
      later.onclick = () => el.remove();
    };
    navigator.serviceWorker.addEventListener('controllerchange', () => {
      if (had) { fresh = true; offer(); }
      had = true;
    });
    doc.addEventListener('visibilitychange', offer);
    doc.addEventListener('focusout', () => setTimeout(offer, 1500));
  }
})();
