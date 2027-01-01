/* El salón, puesto por puesto (sale del tablero de recepción). Lo usan mi-puesto.html y admin.html. Medidas en un plano de 662 x 824. */
window.PUESTOS = [[511,137],[431,137],[348,137],[262,137],[176,137],[89,137],[132,236],[225,236],[392,236],[473,236],[511,335],[431,335],[343,415],[255,335],[176,335],[89,335],[89,428],[176,428],[255,428],[343,509],[431,428],[511,428],[511,529],[431,529],[255,529],[176,529],[89,529],[89,632],[176,632],[255,632],[365,632],[398,735],[310,735],[219,735],[127,735]];
window.mapaPuestos = function (pinta) {
  const pc = (v, t) => (v * 100 / t).toFixed(2) + '%';
  const caja = (n, x, y, w) => `<span class="rot" style="left:${pc(x, 662)};top:${pc(y, 824)};width:${pc(w, 662)}">${n}</span>`;
  return '<div class="salon">' + caja('Sonido', 18, 26, 100) + caja('Espejo', 138, 26, 290) + caja('Acceso', 530, 26, 110)
    + '<i class="colu" style="left:50.45%;top:41.26%"></i><i class="colu" style="left:48.94%;top:72.09%"></i>'
    + window.PUESTOS.map(([x, y], i) => pinta(i + 1, `left:${pc(x, 662)};top:${pc(y, 824)}`)).join('')
    + caja('Lockers', 500, 694, 140) + caja('Baño', 500, 752, 140) + '</div>';
};
