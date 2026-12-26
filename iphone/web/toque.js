// Em alguns iPhones a página é desenhada num ponto e o toque é ouvido em outro (no
// iOS 26, sobretudo num ícone criado com as etiquetas antigas de aplicativo: WebKit
// 301994). Nenhum número da página denuncia isso. Então o Biblio pergunta uma vez:
// a pessoa toca num círculo, e a diferença é descontada de todos os toques.
(() => {
  'use strict';
  const { sheet, apple, installed, modern, version } = window.biblio;
  const doc = document;
  const KEY = 'biblio-toque', MARK = 'biblio-icone';
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  const saved = () => { try { return JSON.parse(localStorage.getItem(KEY)); } catch { return null; } };
  const keep = (v) => { try { localStorage.setItem(KEY, JSON.stringify(v)); } catch { /* sem espaço: vale só agora */ } };

  // O ícone feito a partir desta versão abre com ?icone=2. Sem isso, é de antes.
  if (new URLSearchParams(location.search).has('icone')) localStorage.setItem(MARK, '2');
  const oldIcon = installed && !localStorage.getItem(MARK);

  // Quanto o toque chega abaixo (positivo) do lugar tocado.
  let shift = installed ? saved()?.d ?? 0 : 0;
  let measuring = false;
  // Antes de todos os outros ouvintes: dedos já cancelados não chegam a ninguém.
  let swallow = () => false;
  for (const t of ['pointerdown', 'pointermove', 'pointerup', 'pointercancel']) {
    window.addEventListener(t, (e) => { if (e.isTrusted && swallow(e)) e.stopImmediatePropagation(); }, true);
  }
  const stray = new Set();
  const upright = () => window.innerHeight >= window.innerWidth;
  const off = () => (measuring || !upright() ? 0 : shift);

  // Os toques agrupados num arrasto nem sempre vêm marcados como da pessoa.
  const real = (e) => !(e instanceof WheelEvent) && (e.isTrusted || (e instanceof PointerEvent && e.pointerType === 'touch'));

  // O Flutter e as folhas leem a posição por estes campos.
  for (const name of ['clientY', 'offsetY', 'pageY', 'y', 'layerY']) {
    const was = Object.getOwnPropertyDescriptor(MouseEvent.prototype, name);
    if (!was?.get || !was.configurable) continue;
    Object.defineProperty(MouseEvent.prototype, name, {
      ...was,
      get() {
        const v = was.get.call(this);
        return shift && real(this) ? v - off() : v;
      },
    });
  }
  // Nas folhas em HTML quem escolhe o botão é o iPhone: escolhe-se de novo.
  window.addEventListener('click', (e) => {
    if (!off() || !e.isTrusted || !e.detail || !e.target.closest?.('.folha:not(.teclado)')) return;
    e.stopImmediatePropagation();
    e.preventDefault();
    doc.elementFromPoint(e.clientX, e.clientY)?.closest('.folha button')?.click();
  }, true);

  // Perto do pé da tela, o toque deslocado cai abaixo da página e não chega a nada:
  // é entregue ao app como se tivesse caído nele.
  for (const type of ['pointerdown', 'pointermove', 'pointerup', 'pointercancel']) {
    window.addEventListener(type, (e) => {
      const view = doc.querySelector('flutter-view');
      if (!off() || !e.isTrusted || !view || view.contains(e.target) || e.target.closest?.('.folha')) return;
      if (type === 'pointermove' && !stray.has(e.pointerId)) return;
      if (type === 'pointerdown') stray.add(e.pointerId);
      else if (type !== 'pointermove' && !stray.delete(e.pointerId)) return;
      e.stopImmediatePropagation();
      view.dispatchEvent(new PointerEvent(type, {
        bubbles: true, cancelable: true, composed: true, view: window,
        pointerId: e.pointerId, pointerType: e.pointerType, isPrimary: e.isPrimary, button: e.button, buttons: e.buttons,
        width: e.width, height: e.height, pressure: e.pressure, screenX: e.screenX, screenY: e.screenY,
        clientX: e.clientX, clientY: e.clientY + off(),
      }));
    }, true);
  }

  /// Um toque no círculo a [at] da altura: quanto ele caiu fora, ou nulo se desistiu.
  function one(el, at) {
    const dot = el.querySelector('.alvo');
    dot.style.top = at * 100 + '%';
    return new Promise((done) => {
      const end = (v) => {
        el.removeEventListener('pointerdown', down);
        el.querySelector('.leve').onclick = null;
        done(v);
      };
      const down = (e) => {
        if (e.target.closest('.leve')) return;
        const r = dot.getBoundingClientRect();
        const dx = e.clientX - (r.left + r.width / 2), dy = e.clientY - (r.top + r.height / 2);
        if (Math.abs(dx) > 48 || Math.abs(dy) > 150) {
          el.querySelector('p').textContent = 'Quase. Toque bem no centro do círculo.';
          return;
        }
        end(dy);
      };
      el.addEventListener('pointerdown', down);
      el.querySelector('.leve').onclick = () => end(null);
    });
  }

  /// Mede, corrige e confere. Devolve o deslocamento, ou nulo se não deu para saber.
  let running = null;
  function measure(title) {
    return (running ??= (async () => {
      const before = shift;
      const el = sheet(`<h1>${title}</h1><p>Toque no centro do círculo. Assim o Biblio acerta o toque neste iPhone.</p><button class="leve">Agora não</button>`, true);
      el.classList.add('mira');
      const dot = doc.createElement('button');
      dot.className = 'alvo';
      dot.setAttribute('aria-label', 'Círculo');
      el.append(dot);
      try {
        for (let i = 0; i < 4; i++) {
          measuring = true;
          const a = await one(el, .42);
          if (a === null) break;
          await wait(250);
          el.querySelector('p').textContent = 'Mais uma vez, no centro do círculo.';
          const b = await one(el, .62);
          if (b === null) break;
          await wait(250);
          if (Math.abs(a - b) > 26) {
            el.querySelector('p').textContent = 'Os dois toques não combinaram. Vamos de novo, bem no centro.';
            continue;
          }
          const d = Math.round((a + b) / 2);
          if (Math.abs(d) < 16) return (shift = 0);
          // Só vale se, com o desconto, o toque cair mesmo no lugar.
          shift = d;
          measuring = false;
          el.querySelector('p').textContent = 'Ajustado. Um último toque, para conferir.';
          const c = await one(el, .5);
          if (c === null) break;
          if (Math.abs(c) <= 22) return d;
          await wait(250);
          el.querySelector('p').textContent = 'Ainda não acertou. Vamos de novo.';
        }
        shift = before;
        return null;
      } finally {
        measuring = false;
        el.remove();
        running = null;
      }
    })());
  }

  const tell = (html) => new Promise((done) => {
    const el = sheet(html + '<button>Entendi</button>');
    el.querySelector('button').onclick = () => { el.remove(); done(); };
  });
  const redo = `<p>Este ícone foi criado por uma versão antiga, e o iPhone guardou nele o defeito. O toque já está ajustado, mas para resolver de vez:</p>
    <ol><li>Em Perfil, Cópia de segurança, envie uma cópia para o app Arquivos</li>
    <li>Abra no Safari o endereço do Biblio e adicione à Tela de Início outra vez</li>
    <li>No ícone novo, em Perfil, escolha Trazer uma biblioteca e use a cópia</li>
    <li>Só depois de ver os seus livros lá, apague o ícone antigo</li></ol>`;

  // Abrir o teclado pode pôr a página no lugar, e aí o desconto passaria a errar.
  // Por isso há dois: o da abertura ([d]) e o de depois do teclado ([after]).
  const typing = () => /^(INPUT|TEXTAREA)$/.test(doc.activeElement?.tagName ?? '');
  let typed = false, asked = false;

  /// Abre e fecha o teclado uma vez. Serve um toque em qualquer lugar da folha.
  function keyboard() {
    return new Promise((done) => {
      const el = sheet('<h1>Agora, o teclado</h1><p>Toque em qualquer lugar. O teclado abre e fecha sozinho, e falta só conferir.</p><input aria-label="Teclado" autocomplete="off" readonly>', true);
      el.classList.add('teclado');
      const field = el.querySelector('input');
      el.addEventListener('click', async () => {
        field.readOnly = false;
        field.focus();
        await wait(1300);
        field.blur();
        el.remove();
        typed = true;
        await wait(700);
        done();
      }, { once: true });
    });
  }

  async function first() {
    await wait(700);
    const d = await measure('Antes de começar');
    if (d === null) return; // pergunta de novo na próxima vez
    let after;
    if (d || (oldIcon && modern)) {
      await keyboard();
      after = await measure('Só mais esta vez');
      if (after === null) return;
    }
    keep({ d, after });
    if ((d || after) && oldIcon && modern) await tell('<h1>O toque foi ajustado</h1>' + redo);
  }
  if (apple && installed && !saved()) window.addEventListener('flutter-first-frame', () => { first(); }, { once: true });

  // Aberto o teclado, passa a valer o segundo.
  window.addEventListener('focusin', () => {
    if (typed || !installed || !typing()) return;
    setTimeout(() => {
      if (!typing() || typed) return;
      typed = true;
      shift = saved()?.after ?? shift;
    }, 500);
  }, true);
  // Se o toque estava certo e a parte visível não voltou ao topo (WebKit 297779),
  // confere-se uma vez, depois que o teclado fecha.
  window.addEventListener('focusout', () => {
    const s = saved();
    if (!typed || asked || !s || s.after !== undefined) return;
    asked = true;
    (async () => {
      do { await wait(900); } while (typing() || running);
      if (!(window.visualViewport?.offsetTop > .5)) return;
      const after = await measure('Confira o toque');
      if (after !== null) keep({ ...s, after });
    })();
  }, true);

  // Dois dedos parados por um segundo, em qualquer lugar: ajusta de novo. Não
  // depende de acertar nenhum botão.
  let hold = 0, from = [];
  // O app não pode tomar esses dedos por um toque no que estava embaixo deles.
  const down = new Set(), dead = new Set();
  const release = () => {
    const view = doc.querySelector('flutter-view');
    for (const pointerId of down) {
      dead.add(pointerId);
      view?.dispatchEvent(new PointerEvent('pointercancel', { bubbles: true, composed: true, pointerId, pointerType: 'touch' }));
    }
  };
  swallow = (e) => {
    const id = e.pointerId, gone = dead.has(id);
    if (e.type === 'pointerdown' && e.pointerType === 'touch') down.add(id);
    if (e.type === 'pointerup' || e.type === 'pointercancel') { down.delete(id); dead.delete(id); }
    return gone;
  };
  const points = (e) => [...e.touches].map((t) => [t.clientX, t.clientY]);
  window.addEventListener('touchstart', (e) => {
    clearTimeout(hold);
    if (e.touches.length !== 2 || running) return;
    from = points(e);
    hold = setTimeout(async () => {
      release();
      await new Promise((r) => window.addEventListener('touchend', () => setTimeout(r, 500), { capture: true, once: true }));
      const v = window.visualViewport;
      const d = await measure('Ajustar o toque');
      if (d !== null) keep(typed ? { d: saved()?.d ?? d, after: d } : { d });
      const facts = [version, `toque ${shift}`, `tela ${screen.width}×${screen.height}`, `página ${innerWidth}×${innerHeight}`,
        `visível ${Math.round(v?.height ?? 0)}+${Math.round(v?.offsetTop ?? 0)}`, oldIcon ? 'ícone antigo' : 'ícone novo', modern ? 'iOS 26 ou mais' : 'iOS até 18'].join(', ');
      await tell(`<h1>${d === null ? 'Nada mudou' : d ? 'O toque foi ajustado' : 'O toque está certo'}</h1>${d && oldIcon && modern ? redo : ''}
        <p class="versao">Se o toque ainda falhar, mande uma captura desta tela a quem fez o Biblio.<br>${facts}</p>`);
    }, 1000);
  }, { capture: true, passive: true });
  window.addEventListener('touchmove', (e) => {
    if (points(e).some(([x, y], i) => !from[i] || Math.hypot(x - from[i][0], y - from[i][1]) > 14)) clearTimeout(hold);
  }, { capture: true, passive: true });
  for (const t of ['touchend', 'touchcancel']) window.addEventListener(t, () => clearTimeout(hold), true);
})();
