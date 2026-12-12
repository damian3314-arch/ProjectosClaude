/* Pago con Wompi · flujo sencillo (Damián, 12 dic 2026).
 *
 * La persona hace UNA cosa por pantalla:
 *   1) elige cómo pagar (tres botones grandes: tarjeta · Nequi/PSE/Bancolombia · transferencia),
 *   2) avanza en lo que eligió y paga.
 *
 * Sirve para la mensualidad y para la tiquetera. Qué hace cada opción:
 *   · Tarjeta  → formulario propio. El número va DIRECTO del navegador a Wompi (POST /tokens/cards con la llave pública) y vuelve un token
 *                de un solo uso: ni el número ni el código de seguridad pasan por nuestro servidor ni se guardan. Solo mensualidad:
 *                pregunta si quiere pagar solo este mes o dejar el cobro automático (con su autorización escrita).
 *   · Nequi, PSE o Bancolombia → la página segura de Wompi (ahí se escoge Nequi, banco o Bancolombia y se paga).
 *   · Transferencia → el QR y los datos de siempre (los pone la página: opciones.transferencia).
 * Si el servidor dice que Wompi no está activo, esto no se muestra y queda solo la transferencia.
 *
 * Qué NO hace: no decide valores (el servidor los saca de la base), no guarda tarjetas, no manda avisos por WhatsApp.
 */
(function () {
  'use strict';

  const pesos = (n) => '$' + Number(n || 0).toLocaleString('es-CO');
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const promoVigente = () => Date.now() < Date.parse('2027-01-01T00:00:00-05:00');

  const CSS = `
  .mp{margin:1.1rem 0 1.4rem;font-size:1.08rem}
  .mp h3{margin:0 0 .7rem;font-size:1.35rem;line-height:1.25}
  .mp-ops{display:grid;gap:.75rem}
  .mp-op{display:flex;align-items:center;gap:.9rem;width:100%;min-height:72px;padding:.8rem 1rem;text-align:left;cursor:pointer;
    border:2px solid var(--line,#4a3d57);border-radius:16px;background:var(--bg-2,#1d1526);color:var(--tx,#fff);font:inherit}
  .mp-op:hover,.mp-op:focus-visible{border-color:var(--neon-2,#ff2e8f)}
  .mp-op .ico{font-size:2rem;line-height:1;flex:none}
  .mp-op b{display:block;font-size:1.15rem}
  .mp-op small{display:block;margin-top:.15rem;font-size:.95rem;color:var(--tx-2,#c9bdd6)}
  .mp-op .fl{margin-left:auto;font-size:1.8rem;color:var(--tx-2,#c9bdd6);flex:none}
  .mp-atras{display:inline-block;margin:0 0 .8rem;padding:.5rem 0;background:none;border:0;color:var(--neon-2,#ff2e8f);font:inherit;font-weight:700;cursor:pointer;text-decoration:underline}
  .mp-titulo{display:flex;align-items:center;gap:.7rem;margin:0 0 .8rem;font-size:1.25rem;font-weight:700}
  .mp-titulo .ico{font-size:1.8rem}
  .mp-campo{margin:.9rem 0}
  .mp-campo label{display:block;margin:0 0 .35rem;font-size:1.02rem;font-weight:600}
  .mp-campo input{width:100%;min-height:56px;padding:.6rem .9rem;font-size:1.2rem;font-family:inherit;border:2px solid var(--line,#4a3d57);border-radius:14px;background:var(--bg-3,#241a2e);color:var(--tx,#fff);box-sizing:border-box}
  .mp-campo input:focus{outline:none;border-color:var(--neon-2,#ff2e8f)}
  .mp-fila{display:flex;gap:.8rem}.mp-fila>.mp-campo{flex:1}
  .mp-nota{margin:.4rem 0 0;font-size:.95rem;color:var(--tx-2,#c9bdd6)}
  .mp-btn{display:block;width:100%;min-height:62px;margin:1.1rem 0 .3rem;font-size:1.25rem;font-weight:800;cursor:pointer;border:0;border-radius:999px;color:#1a1020;
    background:linear-gradient(90deg,#ff7a3d,#ff2e8f);font-family:inherit}
  .mp-btn[disabled]{opacity:.6;cursor:wait}
  .mp-err{min-height:1.4em;margin:.5rem 0 0;color:#ff8aa5;font-size:1.05rem;font-weight:600}
  .mp-ciclo{display:grid;gap:.7rem;margin:.2rem 0 .6rem}
  .mp .mp-ciclo label{display:grid;grid-template-columns:auto 1fr;gap:0 .8rem;align-items:start;margin:0;padding:.9rem 1rem;border:2px solid var(--line,#4a3d57);border-radius:16px;cursor:pointer;background:var(--bg-2,#1d1526);font-weight:400}
  .mp .mp-ciclo label:has(input:checked){border-color:var(--neon-2,#ff2e8f);background:linear-gradient(135deg,rgba(255,46,143,.16),rgba(255,138,0,.10))}
  .mp .mp-ciclo input{width:1.4rem;height:1.4rem;margin:.1rem 0 0;accent-color:var(--neon-2,#ff2e8f)}
  .mp .mp-ciclo .tx{display:block;line-height:1.35}
  .mp .mp-ciclo b{display:block;font-size:1.15rem}
  .mp .mp-ciclo small{display:block;margin:.3rem 0 0;font-size:.98rem;color:var(--tx-2,#c9bdd6);line-height:1.4}
  .mp-reco{display:inline-block;margin:0 0 .3rem;padding:.05rem .6rem;border-radius:99px;font-size:.78rem;font-weight:800;background:#ff2e8f;color:#fff}
  .mp-terminos{display:flex;gap:.7rem;align-items:flex-start;margin:.7rem 0;padding:.8rem;border-radius:14px;background:var(--bg-3,#241a2e);font-size:.98rem;line-height:1.45;cursor:pointer}
  .mp-terminos input{width:1.4rem;height:1.4rem;flex:none;margin-top:.15rem;accent-color:var(--neon-2,#ff2e8f)}
  .mp-seguro{margin:.6rem 0 0;font-size:.92rem;color:var(--tx-2,#c9bdd6);text-align:center}
  .mp-espera{padding:1.2rem 0;text-align:center;font-size:1.2rem}`;

  function css() {
    if (document.getElementById('mp-css')) return;
    const s = document.createElement('style'); s.id = 'mp-css'; s.textContent = CSS; document.head.appendChild(s);
  }

  const luhn = (n) => { let s = 0, alt = false; for (let i = n.length - 1; i >= 0; i--) { let d = +n[i]; if (alt) { d *= 2; if (d > 9) d -= 9; } s += d; alt = !alt; } return s % 10 === 0; };

  /** El token de la tarjeta: va del navegador a Wompi, no a nuestro servidor. */
  async function tokenizar(llavePublica, t) {
    const base = String(llavePublica || '').startsWith('pub_prod_') ? 'https://production.wompi.co/v1' : 'https://sandbox.wompi.co/v1';
    const r = await fetch(base + '/tokens/cards', {
      method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + llavePublica },
      body: JSON.stringify({ number: t.numero, cvc: t.cvc, exp_month: t.mes, exp_year: t.anio, card_holder: t.nombre }),
    });
    const d = await r.json().catch(() => ({}));
    const id = d && d.data && d.data.id;
    if (!r.ok || !id) throw new Error('No pudimos validar tu tarjeta. Revisa los números o prueba con otra tarjeta.');
    return id;
  }

  async function post(api, ruta, cuerpo) {
    const r = await fetch(api + ruta, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(cuerpo) });
    const d = await r.json().catch(() => ({}));
    if (!d || !d.ok) throw new Error((d && d.mensaje) || 'No pudimos completar el pago. Inténtalo otra vez.');
    return d;
  }

  /**
   * montar(raiz, o)
   *   o.api            base del servidor de pagos de Wompi (…/tumbao/pago/wompi)
   *   o.tipo           'mensualidad' | 'tiquetera'
   *   o.valor          valor a mostrar (el servidor igual lo decide)
   *   o.correo         correo conocido (se rellena)
   *   o.nombre/celular datos para Wompi
   *   o.cuerpoIniciar  (auto) => cuerpo para /iniciar  ({id, auto} o {codigo})
   *   o.retorno        (referencia) => URL a la que vuelve la persona desde Wompi
   *   o.transferencia  elemento con el QR y los datos de siempre (se muestra solo con «Transferencia»)
   *   o.alActivo       () => Wompi está activo: la página cambia sus textos de «transfiere…» a «elige cómo pagar»
   *   o.alElegir       (metodo|null) => la persona eligió (o volvió a elegir) una forma de pago
   *   o.alExito        (referencia, estado) => la página muestra «listo / confirmando»
   */
  async function montar(raiz, o) {
    css();
    let cfg = null;
    try { const r = await fetch(o.api + '/config'); const d = await r.json(); cfg = d && d.ok && d.activo ? d : null; } catch (e) { cfg = null; }
    if (!cfg) { raiz.hidden = true; if (o.transferencia) o.transferencia.hidden = false; return; }
    raiz.hidden = false;
    if (o.transferencia) o.transferencia.hidden = true;
    if (o.alActivo) o.alActivo();
    const auto = o.tipo === 'mensualidad' && !!cfg.recurrente;
    let ocupado = false;

    const elegir = () => {
      if (o.transferencia) o.transferencia.hidden = true;
      if (o.alElegir) o.alElegir(null);
      raiz.innerHTML = `<div class="mp">
        <h3>¿Cómo quieres pagar?</h3>
        <div class="mp-ops">
          <button type="button" class="mp-op" data-m="tarjeta"><span class="ico">💳</span><span><b>Tarjeta</b><small>Débito o crédito</small></span><span class="fl">›</span></button>
          <button type="button" class="mp-op" data-m="otros"><span class="ico">📲</span><span><b>Nequi, PSE o Bancolombia</b><small>Desde tu celular o tu banco</small></span><span class="fl">›</span></button>
          <button type="button" class="mp-op" data-m="transferencia"><span class="ico">🏦</span><span><b>Transferencia</b><small>Con el QR o la llave Bre-B</small></span><span class="fl">›</span></button>
        </div></div>`;
      for (const b of raiz.querySelectorAll('.mp-op')) b.addEventListener('click', () => { if (o.alElegir) o.alElegir(b.dataset.m); ({ tarjeta, otros, transferencia })[b.dataset.m](); });
    };

    const atras = '<button type="button" class="mp-atras" data-atras>← Cambiar forma de pago</button>';
    const conAtras = () => { const b = raiz.querySelector('[data-atras]'); if (b) b.addEventListener('click', elegir); };

    function transferencia() {
      raiz.innerHTML = `<div class="mp">${atras}<div class="mp-titulo"><span class="ico">🏦</span>Transferencia</div></div>`;
      conAtras();
      if (o.transferencia) o.transferencia.hidden = false;
      raiz.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }

    /* ── Nequi, PSE o Bancolombia: la página segura de Wompi ── */
    function otros() {
      raiz.innerHTML = `<div class="mp">${atras}<div class="mp-titulo"><span class="ico">📲</span>Nequi, PSE o Bancolombia</div>
        <p>Te llevamos a la página segura de <b>Wompi</b>. Ahí escoges <b>Nequi</b>, tu <b>banco</b> o <b>Bancolombia</b> y pagas <b>${pesos(o.valor)}</b>.</p>
        <button type="button" class="mp-btn" id="mp-ir">Continuar</button><div class="mp-err" id="mp-err" role="alert"></div></div>`;
      conAtras();
      raiz.querySelector('#mp-ir').addEventListener('click', async (ev) => {
        const b = ev.currentTarget; if (ocupado) return;
        ocupado = true; b.disabled = true; b.textContent = 'Abriendo Wompi…';
        try {
          const d = await post(o.api, '/iniciar', o.cuerpoIniciar(false));
          const q = new URLSearchParams({
            'public-key': d.public_key, currency: d.moneda, 'amount-in-cents': String(d.centavos), reference: d.referencia, 'signature:integrity': d.firma,
            'redirect-url': o.retorno(d.referencia),
            'customer-data:full-name': String(o.nombre || '').slice(0, 60), 'customer-data:phone-number': String(o.celular || '').replace(/\D/g, '').slice(-10),
          });
          location.href = 'https://checkout.wompi.co/p/?' + q.toString();
        } catch (e) {
          raiz.querySelector('#mp-err').textContent = e.message; ocupado = false; b.disabled = false; b.textContent = 'Continuar';
        }
      });
    }

    /* ── Tarjeta ── */
    function tarjeta() {
      const promo = promoVigente();
      const cicloHtml = auto ? `
        <div class="mp-campo"><label>¿Cómo quieres pagar?</label>
        <div class="mp-ciclo" role="radiogroup">
          <label><input type="radio" name="mp-ciclo" value="unico"><span class="tx"><b>Solo este mes</b><small>Pagas ${pesos(o.valor)} una vez.</small></span></label>
          <label><input type="radio" name="mp-ciclo" value="auto"><span class="tx">${promo ? '<span class="mp-reco">Recomendado</span>' : ''}<b>Cobro automático cada mes</b>
            <small>${promo ? 'Pagas <b>$125.000 al mes durante 3 meses</b> y después sigue solo a $140.000. No tienes que acordarte de renovar.' : 'Tu mensualidad se paga sola cada mes con tu tarjeta. No tienes que acordarte de renovar.'}</small></span></label>
        </div></div>
`  : '';
      raiz.innerHTML = `<div class="mp">${atras}<div class="mp-titulo"><span class="ico">💳</span>Tarjeta</div>
        ${cicloHtml}
        <div id="mp-form" ${auto ? 'hidden' : ''}>
          <div class="mp-campo"><label for="mp-num">Número de la tarjeta</label><input id="mp-num" type="tel" inputmode="numeric" autocomplete="cc-number" maxlength="23" placeholder="0000 0000 0000 0000"></div>
          <div class="mp-campo"><label for="mp-nom">Nombre como aparece en la tarjeta</label><input id="mp-nom" type="text" autocomplete="cc-name" maxlength="60"></div>
          <div class="mp-fila">
            <div class="mp-campo"><label for="mp-exp">Vence (mes/año)</label><input id="mp-exp" type="tel" inputmode="numeric" autocomplete="cc-exp" maxlength="5" placeholder="MM/AA"></div>
            <div class="mp-campo"><label for="mp-cvc">Código de atrás</label><input id="mp-cvc" type="tel" inputmode="numeric" autocomplete="cc-csc" maxlength="4" placeholder="123"></div>
          </div>
          <div class="mp-campo"><label for="mp-cor">Tu correo</label><input id="mp-cor" type="email" autocomplete="email" inputmode="email" maxlength="120" placeholder="tucorreo@ejemplo.com" value="${esc(o.correo || '')}"><p class="mp-nota">Ahí te llega el comprobante.</p></div>
          ${auto ? '<label class="mp-terminos" id="mp-term" hidden><input type="checkbox" id="mp-acepto"><span id="mp-term-txt"></span></label>' : ''}
          <button type="button" class="mp-btn" id="mp-pagar">Pagar ${pesos(o.valor)}</button>
          <div class="mp-err" id="mp-err" role="alert"></div>
          <p class="mp-seguro">🔒 Pago seguro con Wompi. Tu tarjeta va directo a Wompi: Tumbao no la ve ni la guarda. Solo Visa y Mastercard.</p>
        </div></div>`;
      conAtras();
      const $ = (q) => raiz.querySelector(q);
      let ciclo = auto ? null : 'unico';
      const num = $('#mp-num'), exp = $('#mp-exp');
      num.addEventListener('input', () => { num.value = num.value.replace(/\D/g, '').slice(0, 19).replace(/(.{4})/g, '$1 ').trim(); });
      exp.addEventListener('input', () => { let v = exp.value.replace(/\D/g, '').slice(0, 4); if (v.length > 2) v = v.slice(0, 2) + '/' + v.slice(2); exp.value = v; });
      const pintarBoton = () => {
        const v = ciclo === 'auto' ? (promo ? 125000 : o.valor) : o.valor;
        $('#mp-pagar').textContent = ciclo === 'auto' ? `Activar cobro automático · ${pesos(v)}` : `Pagar ${pesos(o.valor)}`;
      };
      for (const r of raiz.querySelectorAll('input[name="mp-ciclo"]')) {
        r.addEventListener('change', () => {
          ciclo = r.value;
          $('#mp-form').hidden = false;
          $('#mp-term').hidden = ciclo !== 'auto';
          if (ciclo === 'auto') {
            $('#mp-term-txt').textContent = promo
              ? 'Autorizo a Tumbao a cobrar cada mes en mi tarjeta. Acepto una permanencia de 3 meses, en los que pago $125.000 al mes. Después de los 3 meses el cobro sigue automáticamente al valor vigente de la mensualidad ($140.000) cada mes, hasta que yo solicite cancelar escribiendo a Tumbao; la cancelación aplica al terminar el periodo ya pagado.'
              : 'Autorizo a Tumbao a cobrar cada mes en mi tarjeta el valor vigente de la mensualidad. El cobro sigue automáticamente hasta que yo solicite cancelar escribiendo a Tumbao; la cancelación aplica al terminar el periodo ya pagado.';
          }
          pintarBoton();
        });
      }
      $('#mp-pagar').addEventListener('click', async () => {
        if (ocupado) return;
        const err = $('#mp-err'); err.textContent = '';
        const n = num.value.replace(/\D/g, ''), nom = $('#mp-nom').value.trim(), cvc = $('#mp-cvc').value.replace(/\D/g, ''), correo = $('#mp-cor').value.trim();
        const m = /^(\d{2})\/(\d{2})$/.exec(exp.value);
        const hoy = new Date(), aa = hoy.getFullYear() % 100, mm = hoy.getMonth() + 1;
        if (!ciclo) { err.textContent = 'Elige si pagas solo este mes o con cobro automático.'; return; }
        if (n.length < 13 || !luhn(n)) { err.textContent = 'Revisa el número de la tarjeta.'; num.focus(); return; }
        if (!/^[45]/.test(n)) { err.textContent = 'Solo aceptamos tarjetas Visa y Mastercard.'; return; }
        if (nom.length < 3) { err.textContent = 'Escribe tu nombre como aparece en la tarjeta.'; return; }
        if (!m || +m[1] < 1 || +m[1] > 12 || +m[2] < aa || (+m[2] === aa && +m[1] < mm)) { err.textContent = 'Revisa la fecha de vencimiento.'; return; }
        if (cvc.length < 3) { err.textContent = 'Escribe el código de seguridad de atrás de la tarjeta (3 o 4 números).'; return; }
        if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(correo)) { err.textContent = 'Escribe un correo válido para tu comprobante.'; return; }
        if (ciclo === 'auto' && !$('#mp-acepto').checked) { err.textContent = 'Marca la casilla para autorizar el cobro automático.'; return; }
        const btn = $('#mp-pagar'); ocupado = true; btn.disabled = true; btn.textContent = 'Procesando…';
        try {
          const token = await tokenizar(cfg.public_key, { numero: n, cvc, mes: m[1], anio: m[2], nombre: nom });
          const ini = await post(o.api, '/iniciar', o.cuerpoIniciar(ciclo === 'auto'));
          if (ciclo === 'auto') {
            await post(o.api, '/suscribir', { referencia: ini.referencia, token, correo, acepta: true });
            return o.alExito(ini.referencia, 'procesando');
          }
          const t = await post(o.api, '/tarjeta', { referencia: ini.referencia, token, correo });
          const est = await esperarResultado(o.api, ini.referencia, t.estado);
          if (est === 'aprobado') return o.alExito(ini.referencia, 'aprobado');
          if (est === 'pendiente') return o.alExito(ini.referencia, 'procesando');
          throw new Error('Tu banco no aprobó el pago. Revisa los datos, prueba con otra tarjeta o elige otra forma de pago.');
        } catch (e) {
          err.textContent = (e && e.message) || 'No pudimos completar el pago.';
          ocupado = false; btn.disabled = false; pintarBoton();
        }
      });
    }

    elegir();
  }

  /** Espera unos segundos a que Wompi diga «aprobado» o «rechazado»; si sigue pendiente, la página dice «estamos confirmando». */
  async function esperarResultado(api, ref, estadoInicial) {
    const mapa = { APPROVED: 'aprobado', DECLINED: 'rechazado', ERROR: 'rechazado', VOIDED: 'rechazado' };
    if (mapa[estadoInicial]) return mapa[estadoInicial];
    for (let i = 0; i < 20; i++) {
      await new Promise((r) => setTimeout(r, 3000));
      try {
        const r = await fetch(api + '/estado?ref=' + encodeURIComponent(ref)); const d = await r.json();
        if (d && d.estado === 'aprobado') return 'aprobado';
        if (d && (d.estado === 'rechazado' || d.estado === 'error' || d.estado === 'anulado')) return 'rechazado';
      } catch (e) { /* se sigue intentando */ }
    }
    return 'pendiente';
  }

  window.TumbaoPago = { montar };
})();
