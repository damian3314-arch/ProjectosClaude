-- 0252 · Calendario PROPUESTO de campañas calientes (Tumbao, 22 dic 2026). INERTE: vive en ajustes.campanas_calendario_propuesto,
-- una clave que NINGUNA función lee. Para activarlo, Damián aprueba (ver tumbao-caja/CAMPANAS.md) y se copian las entradas
-- que quiera a ajustes.campanas_calendario, después de que Meta apruebe las plantillas y se agreguen a wa_plantillas_aprobadas.
-- Sin «respaldo» a propósito: si la plantilla nueva no está aprobada, NO se envía nada (con respaldo mandaría la plantilla vieja).
-- «max» = tope de mensajes de esa campaña (campanas_del_dia lo respeta desde 0250).
insert into ajustes (clave, valor, nota)
values ('campanas_calendario_propuesto',
$j$[
 {"clave":"receso-fin-de-anio","fecha":"2026-12-23","publico":"con_plan","plantilla":"receso_fin_de_ano","max":400,
  "nota":"UTILITY ($3). Aviso de servicio a quien tiene plan: sin clase 25, 26 y 31 dic; receso 1-5 ene; regresamos el 6 ene."},
 {"clave":"segunda-vuelta-prima","fecha":"2026-12-23","publico":"caliente_leyeron","plantilla":"timba_segunda_vuelta","max":120,
  "nota":"Quienes LEYERON la prima/navidad y no compraron. 1 CTA: «Cuéntame cómo» (abre chat con Timba, ventana gratis). Cobro automático hasta el 31 dic."},
 {"clave":"cuenta-tiquetera-sueltas","fecha":"2026-12-29","publico":"caliente_sueltas_3","plantilla":"timba_cuenta_tiquetera","max":40,
  "nota":"3+ sueltas en 45 días sin plan: la cuenta real de la tiquetera de 8. Última semana de la vigencia de 45 días."},
 {"clave":"vuelve-semanas-enero","fecha":"2027-01-07","publico":"caliente_ex_21_60","plantilla":"timba_vuelve_semanas","max":80,
  "nota":"Ex alumnas con última clase hace 21-60 días. Primer jueves tras el regreso del 6 de enero. Sin cifras de 2027."}
]$j$,
'0252 · Propuesta INERTE (ninguna función la lee). Activar = copiar entradas a campanas_calendario con aprobación de Damián. Ver tumbao-caja/CAMPANAS.md.')
on conflict (clave) do nothing;
