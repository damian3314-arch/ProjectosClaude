-- 0238 · 13 dic (Damián): la página y los mensajes NO pueden decir que la mensualidad sube a $X en 2027: asusta a los clientes. Sí se puede decir
-- «atrapa la tarifa 2026». Cambia la nota de precios_oficiales() para que el asistente no anuncie cifras de 2027 (solo las dice si le preguntan
-- directamente). Aplicada en vivo.
--  · El 29 dic sale la plantilla ultimos_dias_tarifa_26 (sin cifra de 2027) en lugar de ultimos_dias_tarifa_2026. Respaldo: ultimos_dias_45.
do $$ declare d text; n text; begin
select pg_get_functiondef('public.precios_oficiales()'::regprocedure) into d;
assert position('SÍ puedes decirlo, con calidez y sin asustar:' in d) > 0, 'frase no encontrada';
n := replace(d, 'SÍ puedes decirlo, con calidez y sin asustar:', 'NO anuncies ni menciones cifras de 2027 ni que va a subir (asusta a los clientes; solo si te preguntan directamente cuánto vale en enero, di la verdad). Sí puedes decir, con calidez:');
execute n;
assert position('NO anuncies ni menciones cifras de 2027' in pg_get_functiondef('public.precios_oficiales()'::regprocedure)) > 0, 'no quedó';
end $$;

update ajustes set valor = replace(valor, '"plantilla": "ultimos_dias_tarifa_2026"', '"plantilla": "ultimos_dias_tarifa_26"') where clave = 'campanas_calendario' and valor like '%ultimos_dias_tarifa_2026%';
