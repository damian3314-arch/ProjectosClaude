/* Tumbao 2027 · qué cara muestra la página según la fecha (hora de Bogotá). Se carga en el <head>, después de los estilos.
 *
 *   30 y 31 de diciembre de 2026 → «fiesta»: fuegos artificiales, gracias y recuento; la tarifa 2026 sigue a la venta.
 *   1 al 5 de enero de 2027      → «fiesta» + «a27»: Feliz 2027, volvemos el 6. Estilo nuevo.
 *   desde el 6 de enero          → «a27»: el estilo nuevo (papel, violeta noche, fucsia y lavanda; Inter Tight).
 *
 * Los precios NO viven aquí: los trae el sistema. Para mirar antes de tiempo: ?ver=gracias | feliz | 2027 | 2026 (solo cambia la cara).
 * Para volver al estilo anterior basta con cambiar ESTILO_DESDE. */
(function () {
  'use strict';
  var ESTILO_DESDE = '2027-01-01', FIESTA_DESDE = '2026-12-30', FIESTA_HASTA = '2027-01-05';
  var html = document.documentElement;
  var hoy = new Intl.DateTimeFormat('en-CA', { timeZone: 'America/Bogota' }).format(new Date());
  var ver = (location.search.match(/[?&]ver=([a-z0-9]+)/) || [])[1];
  var a27 = ver ? (ver === '2027' || ver === 'feliz') : hoy >= ESTILO_DESDE;
  var fiesta = ver ? (ver === 'gracias' || ver === 'feliz') : (hoy >= FIESTA_DESDE && hoy <= FIESTA_HASTA);
  var portada = !!document.currentScript && document.currentScript.hasAttribute('data-portada');

  if (a27) html.classList.add('a27');
  if (fiesta && portada) html.classList.add('fiesta');
  window.TUMBAO_ANIO = { hoy: hoy, a27: a27, fiesta: fiesta && portada };
  var tc = document.querySelector('meta[name="theme-color"]');
  if (tc) tc.content = fiesta && portada ? '#1D0B33' : a27 ? '#FBFAF8' : tc.content;
  // Los valores escritos en la página son solo respaldo mientras responde el sistema: en 2027 el respaldo también es el de 2027.
  if (hoy >= '2027-01-01') document.addEventListener('DOMContentLoaded', function () {
    ['#monto', '#precio', '#pago-monto'].forEach(function (q) {
      var e = document.querySelector(q), t = e && e.textContent.trim();
      if (t === '$125.000') e.textContent = '$138.000'; else if (t === '$15.000') e.textContent = '$16.000';
    });
  });
  if (!(fiesta && portada)) return;

  var MEDIANOCHE = Date.parse('2027-01-01T00:00:00-05:00');
  var VUELTA = Date.parse('2027-01-06T00:00:00-05:00');
  var $ = function (s, r) { return (r || document).querySelector(s); };

  // Personas: 712 celulares distintos con actividad en 2026. Clases y salidas: el sistema las cuenta desde el 28 de julio (367 y 1.864);
  // de enero a julio van con el promedio mensual (Damián, 31 dic): 70 clases/mes → ~845 al año y ~4.360 cupos. Se publican redondeadas hacia abajo.
  function recuento(titulo) {
    return '<div class="f-rec"><h3>' + titulo + '</h3><dl>' +
      '<div><dt>Más de 700</dt><dd>personas pasaron por la pista en 2026</dd></div>' +
      '<div><dt>Más de 800</dt><dd>clases dimos en el año</dd></div>' +
      '<div><dt>Más de 4.000</dt><dd>veces salieron ustedes a bailar</dd></div>' +
      '</dl></div>';
  }
  function gracias() {
    return '<div class="f-txt"><h2 class="f-t">Gracias.<em>Lo bailamos juntos.</em></h2>' +
      '<p class="f-p">Por cada paso, cada risa y cada clase de este año. Tumbao lo hicieron ustedes.</p></div>' +
      recuento('Lo que logramos este año') +
      '<div class="f-ir"><h3>El 2027 lo retomamos <em>con toda.</em></h3>' +
      '<p>Descansa, celebra y vuelve: nos vemos en la pista el <b>miércoles 6 de enero</b>.</p>' +
      '<p class="f-promo">Hasta el <b>31 de diciembre</b> atrapas la <b>tarifa 2026</b> y tu mensualidad o tiquetera dura <b>45 días</b>.</p>' +
      '<p class="f-cuenta" role="timer"><span>Termina en</span> <b id="f-reloj">--:--:--</b></p>' +
      '<a class="f-btn" href="mensualidad.html">Atrapar la tarifa 2026</a>' +
      '<a class="f-sec" href="#t0">Ver las otras opciones</a></div>';
  }
  function feliz() {
    return '<div class="f-txt"><h2 class="f-t">Feliz 2027.<em>Este año me elijo.</em></h2>' +
      '<p class="f-p">Gracias por el año que bailamos juntos. El que empieza lo retomamos con toda.</p></div>' +
      '<div class="f-ir"><h3>Volvemos el <em>miércoles 6 de enero.</em></h3>' +
      '<p id="f-faltan"></p>' +
      '<a class="f-btn" href="#t0" data-dia="2027-01-06">Reservar mi primera clase</a>' +
      '<a class="f-sec" href="mensualidad.html">Ver mensualidad y tiquetera</a></div>' +
      recuento('Lo que logramos juntos en 2026');
  }

  function dos(n) { return (n < 10 ? '0' : '') + n; }
  function montar() {
    var wrap = $('.wrap'); if (!wrap) return;
    var s = document.createElement('div');
    s.className = 'f-noche'; s.id = 'f-noche';
    s.innerHTML = '<canvas aria-hidden="true"></canvas>' +
      '<div class="f-in"><img class="f-logo" src="img/logo-tumbao.png" alt="Tumbao, baila pa\' sanar" width="521" height="196">' +
      '<button type="button" class="f-cielo" aria-label="Lanzar un fuego artificial"><span>Toca el cielo</span></button>' +
      (a27 ? feliz() : gracias()) + '</div>';
    wrap.parentNode.insertBefore(s, wrap);

    s.addEventListener('click', function (e) {
      var a = e.target.closest && e.target.closest('a[href="#t0"]'); if (!a) return;
      e.preventDefault();
      if (a.getAttribute('data-dia')) window.DIA_PREFERIDO = a.getAttribute('data-dia');
      var t = $('#t0'); if (t) t.scrollIntoView({ behavior: quieto ? 'auto' : 'smooth', block: 'start' });
    });
    var f = $('#f-faltan', s);
    if (f) {
      var d = Math.max(1, Math.ceil((VUELTA - Date.now()) / 864e5));
      f.innerHTML = d === 1 ? '<b>Mañana</b> prendemos el sonido otra vez.' : 'Descansamos hasta entonces. Faltan <b>' + d + ' días</b> para prender el sonido.';
    }
    var r = $('#f-reloj', s);
    if (r) (function tic() {
      var ms = MEDIANOCHE - Date.now();
      if (ms <= 0) { if (!ver && !document.body.classList.contains('en-flujo')) location.reload(); return; }   // a medianoche la página amanece en 2027
      var x = Math.floor(ms / 1000);
      r.textContent = dos(Math.floor(x / 3600)) + ':' + dos(Math.floor(x % 3600 / 60)) + ':' + dos(x % 60);
      setTimeout(tic, 1000);
    })();
    cielo(s, $('canvas', s), $('.f-cielo', s));
    if ('IntersectionObserver' in window) new IntersectionObserver(function (es) { html.classList.toggle('f-ahi', es[0].isIntersecting); }, { rootMargin: '0px 0px -35% 0px' }).observe(s);
  }

  /* ───────── fuegos artificiales ─────────
     Un lienzo solo para la noche. Se detiene fuera de la vista o con la pestaña oculta; con movimiento reducido queda una foto fija. */
  var quieto = !!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
  var TONOS = [['#FF4FA3', '#FFD3E8'], ['#CFC6F7', '#FFFFFF'], ['#FF8A3D', '#FFD9BF'], ['#B58CFF', '#E9DFFF'], ['#FF4FA3', '#CFC6F7']];
  function cielo(caja, c, boton) {
    var x = c.getContext('2d'); if (!x) return;
    var W = 0, H = 0, alto = 0, cohetes = [], chispas = [], corre = false, ultimo = 0, proximo = 0, aLaVista = true;
    var TOPE = innerWidth < 600 ? 520 : 900;
    function medir() {
      var k = Math.min(devicePixelRatio || 1, 2), b = caja.getBoundingClientRect();
      W = b.width; H = b.height; alto = Math.min(H, innerHeight);
      c.width = Math.round(W * k); c.height = Math.round(H * k); x.setTransform(k, 0, 0, k, 0, 0);
    }
    function azar(a, b) { return a + Math.random() * (b - a); }
    function lanzar(px, py) {
      var tx = px == null ? azar(W * .12, W * .88) : px, ty = py == null ? azar(alto * .09, alto * .36) : py;
      var x0 = tx + azar(-W * .08, W * .08), y0 = alto * .98;
      cohetes.push({ x: x0, y: y0, x0: x0, y0: y0, tx: tx, ty: ty, t: 0, d: azar(.75, 1), tono: TONOS[Math.random() * TONOS.length | 0] });
    }
    function estallar(o) {
      if (chispas.length > TOPE) return;
      var tipo = Math.random(), n = tipo < .25 ? 34 : azar(70, 105) | 0, fuerza = azar(140, 230) * Math.min(1.25, Math.max(.8, W / 480));
      for (var i = 0; i < n; i++) {
        var a = i / n * 6.2832 + azar(-.06, .06), v = tipo < .25 ? fuerza : fuerza * Math.sqrt(Math.random() * .92 + .08);
        chispas.push({ x: o.tx, y: o.ty, px: o.tx, py: o.ty, vx: Math.cos(a) * v, vy: Math.sin(a) * v, t: 0, d: azar(1.1, 2) * (tipo > .8 ? 1.35 : 1),
          g: tipo > .8 ? 78 : 48, c: Math.random() < .3 ? o.tono[1] : o.tono[0], w: azar(1.5, 2.9), b: Math.random() < .3 });
      }
      chispas.push({ x: o.tx, y: o.ty, t: 0, d: .4, flash: true, c: o.tono[0], r: fuerza * .7 });
    }
    function cuadro(dt) {
      // estela: se borra de a poco, sin pintar fondo, para que se vea el degradado de la noche
      x.globalCompositeOperation = 'destination-out'; x.globalAlpha = 1;
      x.fillStyle = 'rgba(0,0,0,' + Math.min(1, dt * 9) + ')'; x.fillRect(0, 0, W, H);
      x.globalCompositeOperation = 'lighter'; x.lineCap = 'round';
      var i, o, k;
      for (i = cohetes.length - 1; i >= 0; i--) {
        o = cohetes[i]; o.t += dt; k = Math.min(1, o.t / o.d); var e = 1 - Math.pow(1 - k, 2.4), ax = o.x, ay = o.y;
        o.x = o.x0 + (o.tx - o.x0) * e; o.y = o.y0 + (o.ty - o.y0) * e;
        x.globalAlpha = .9 * (1 - k * .5); x.strokeStyle = o.tono[1]; x.lineWidth = 2;
        x.beginPath(); x.moveTo(ax, ay); x.lineTo(o.x, o.y); x.stroke();
        if (k >= 1) { cohetes.splice(i, 1); estallar(o); }
      }
      for (i = chispas.length - 1; i >= 0; i--) {
        o = chispas[i]; o.t += dt; k = o.t / o.d;
        if (k >= 1) { chispas[i] = chispas[chispas.length - 1]; chispas.pop(); continue; }
        if (o.flash) {
          var gr = x.createRadialGradient(o.x, o.y, 0, o.x, o.y, o.r); gr.addColorStop(0, o.c); gr.addColorStop(1, 'rgba(0,0,0,0)');
          x.globalAlpha = .16 * (1 - k); x.fillStyle = gr; x.fillRect(o.x - o.r, o.y - o.r, o.r * 2, o.r * 2); continue;
        }
        var f = Math.exp(-1.9 * dt); o.vx *= f; o.vy = o.vy * f + o.g * dt;
        o.px = o.x; o.py = o.y; o.x += o.vx * dt; o.y += o.vy * dt;
        x.globalAlpha = (1 - k) * (1 - k * .3) * (o.b && k > .45 ? (Math.random() < .5 ? .25 : 1) : 1);
        x.strokeStyle = o.c; x.lineWidth = o.w * (1 - k * .5);
        x.beginPath(); x.moveTo(o.px, o.py); x.lineTo(o.x, o.y); x.stroke();
      }
      x.globalAlpha = 1;
    }
    function paso(t) {
      if (!corre) return;
      var dt = Math.min(.034, (t - ultimo) / 1000 || .016); ultimo = t;
      if (t > proximo && !document.hidden) { lanzar(); if (Math.random() < .3) lanzar(); proximo = t + azar(600, 1200); }
      cuadro(dt); requestAnimationFrame(paso);
    }
    function marcha() {
      var debe = aLaVista && !document.hidden;
      if (debe && !corre) { corre = true; ultimo = performance.now(); requestAnimationFrame(paso); } else if (!debe) corre = false;
    }
    medir();
    var anchoDe = innerWidth;
    addEventListener('resize', function () { if (innerWidth !== anchoDe || quieto) { anchoDe = innerWidth; medir(); if (quieto) foto(); } });
    function foto() {
      x.clearRect(0, 0, W, H);
      [[.24, .16, 0], [.72, .12, 1], [.52, .27, 2]].forEach(function (p) { estallar({ tx: W * p[0], ty: alto * p[1], tono: TONOS[p[2]] }); });
      x.globalCompositeOperation = 'lighter';
      for (var j = 0; j < 26; j++) cuadroSinBorrar(.022);
    }
    function cuadroSinBorrar(dt) {
      chispas.forEach(function (o) {
        if (o.flash) return; var f = Math.exp(-1.9 * dt); o.t += dt; o.vx *= f; o.vy = o.vy * f + o.g * dt;
        var ax = o.x, ay = o.y; o.x += o.vx * dt; o.y += o.vy * dt;
        x.globalAlpha = .75 * Math.min(1, o.t * 2); x.strokeStyle = o.c; x.lineWidth = o.w * .8; x.beginPath(); x.moveTo(ax, ay); x.lineTo(o.x, o.y); x.stroke();
      });
    }
    if (quieto) { foto(); boton.hidden = true; return; }
    boton.addEventListener('click', function (e) {
      var b = c.getBoundingClientRect();
      if (e.clientX || e.clientY) lanzar(e.clientX - b.left, Math.max(30, e.clientY - b.top)); else lanzar();
      caja.classList.add('f-toco');
    });
    if ('IntersectionObserver' in window) new IntersectionObserver(function (es) { aLaVista = es[0].isIntersecting; marcha(); }).observe(boton);
    document.addEventListener('visibilitychange', marcha);
    lanzar(W * .3, alto * .2); setTimeout(function () { lanzar(W * .72, alto * .13); }, 260); setTimeout(function () { lanzar(W * .5, alto * .3); }, 620);
    proximo = performance.now() + 1500; marcha();
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', montar); else montar();
})();
