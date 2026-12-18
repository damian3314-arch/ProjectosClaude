-- 0229 · La mensualidad sube a $140.000 el 1 de enero de 2027 (Damián, 8 dic 2026).
--
-- Cómo: el precio vive en ajustes.mensualidad_valor_cop y de ahí lo leen la página, la solicitud de mensualidad, los cupos, el
-- asistente y los informes. Un cron a las 00:00 de Bogotá (05:00 UTC) del 1 de enero lo cambia a 140000. El `where` con la fecha
-- hace que, si el cron corriera otro año, no haga nada. Las solicitudes hechas antes conservan el valor con que se pidieron.
--
-- Mensaje al cliente (decisión de Damián): sin miedo y sin anunciar la subida. Solo «cada año todo sube, el mejor momento es ahora:
-- tarifa 2026 y plan más largo, y empieza 2027 con el hábito hecho» (promo-fin-de-ano.js). El asistente solo dice el valor de 2027
-- si le preguntan directo; precios_oficiales() lo lleva hasta el 31 de diciembre para que la revisión de cifras no lo marque.
select cron.schedule('tumbao-precio-mensualidad-2027', '0 5 1 1 *',
  $job$update public.ajustes set valor = '140000', nota = coalesce(nota, '') || ' | Sube a $140.000 el 1 ene 2027 (0229)' where clave = 'mensualidad_valor_cop' and (now() at time zone 'America/Bogota')::date = date '2027-01-01'$job$);

create or replace function public.precios_oficiales()
returns jsonb
language sql
stable security definer
set search_path to 'public', 'pg_temp'
as $function$
  select jsonb_build_object(
    'mensualidad_plan_completo_cop', coalesce(nullif((select valor from ajustes where clave = 'mensualidad_valor_cop'), '')::int, 125000),
    'clase_suelta_cop', coalesce((select precio_cop from clases where activa and fecha_hora >= now() order by fecha_hora limit 1), 15000),
    'tiquetera_paquetes', tiquetera_paquetes(),
    'nota', 'El precio de la mensualidad es el de plan_completo. «Media mensualidad» se cobra por un monto variable; el promedio de lo cobrado en el mes NO es el precio.')
  || case when (now() at time zone 'America/Bogota')::date < date '2027-01-01'
          then jsonb_build_object('mensualidad_desde_2027_cop', 140000,
                 'mensualidad_desde_2027_nota', 'Desde el 1 de enero de 2027 la mensualidad vale 140000; hasta el 31 de diciembre de 2026 rige la tarifa 2026. No lo anuncies por tu cuenta: dilo solo si te preguntan directamente.')
          else '{}'::jsonb end
$function$;
revoke all on function public.precios_oficiales() from public, anon, authenticated;
grant execute on function public.precios_oficiales() to service_role;
