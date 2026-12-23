-- 0253 · 22 dic 2026 (Damián): la mensualidad desde el 1 de enero de 2027 es $139.000 (antes 140.000). Aún NO se habla de esa tarifa con nadie.
do $$
begin
  perform cron.unschedule('tumbao-precio-mensualidad-2027');
  perform cron.schedule('tumbao-precio-mensualidad-2027', '0 5 1 1 *',
    $job$update public.ajustes set valor = '139000', nota = coalesce(nota, '') || ' | $139.000 desde el 1 ene 2027 (0253)' where clave = 'mensualidad_valor_cop' and (now() at time zone 'America/Bogota')::date = date '2027-01-01'$job$);
  assert (select command from cron.job where jobname = 'tumbao-precio-mensualidad-2027') like '%139000%';
end $$;

-- El contexto del asistente y de ventas ya no lleva NINGUNA cifra de 2027: si preguntan por enero, «rige la tarifa vigente».
create or replace function public.precios_oficiales()
returns jsonb language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select jsonb_build_object(
    'mensualidad_plan_completo_cop', coalesce(nullif((select valor from ajustes where clave = 'mensualidad_valor_cop'), '')::int, 125000),
    'clase_suelta_cop', coalesce((select precio_cop from clases where activa and fecha_hora >= now() order by fecha_hora limit 1), 15000),
    'tiquetera_paquetes', tiquetera_paquetes(),
    'nota', 'El precio de la mensualidad es el de plan_completo. «Media mensualidad» se cobra por un monto variable; el promedio de lo cobrado en el mes NO es el precio.')
  || case when (now() at time zone 'America/Bogota')::date < date '2027-01-01'
          then jsonb_build_object('tarifa_enero_nota', 'NO menciones ninguna cifra de 2027 ni que va a subir. Si preguntan por enero, di solo que rige la tarifa vigente. Sí puedes invitar a atrapar la tarifa 2026 de 125000 hasta el 31 de diciembre. No anuncies precio nuevo de la clase suelta.')
          else '{}'::jsonb end
$f$;
do $$ begin assert (select not (precios_oficiales())::text like '%140000%' and not (precios_oficiales())::text like '%139000%'); end $$;
