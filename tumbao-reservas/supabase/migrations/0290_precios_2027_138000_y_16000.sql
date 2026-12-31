-- 0290 · 30 dic (Damián): «Para el otro año 16.000 clase suelta. Mensualidad 138.000». Rige desde el 1 de enero de 2027; antes no cambia nada.
-- Revertir: volver a 139000 en el cron y a 15000 en precio_suelta_de.
create or replace function public.precio_suelta_de(p_fecha date)
returns int language sql immutable set search_path to 'public', 'pg_temp' as $f$
  select case when p_fecha >= date '2027-01-01' then 16000 else 15000 end
$f$;
revoke all on function public.precio_suelta_de(date) from public, anon, authenticated;
grant execute on function public.precio_suelta_de(date) to service_role;

do $m$
declare d text; n text; f regprocedure;
begin
  select oid::regprocedure into strict f from pg_proc where proname = 'admin_guardar_semana' and pronamespace = 'public'::regnamespace;
  d := pg_get_functiondef(f);
  n := replace(d, $a$coalesce((v_celda->>'precio_cop')::int, 15000)$a$, $a$coalesce((v_celda->>'precio_cop')::int, precio_suelta_de(v_fecha))$a$);
  assert n <> d, 'semana'; execute n;
  select oid::regprocedure into strict f from pg_proc where proname = 'ventas_perfil' and pronamespace = 'public'::regnamespace;
  d := pg_get_functiondef(f);
  n := replace(d, $a$'precio_suelta', 15000$a$, $a$'precio_suelta', precio_suelta_de((now() at time zone 'America/Bogota')::date)$a$);
  assert n <> d, 'perfil'; execute n;
  d := pg_get_functiondef('public.precios_oficiales()'::regprocedure);
  n := replace(d, $a$order by fecha_hora limit 1), 15000)$a$, $a$order by fecha_hora limit 1), precio_suelta_de((now() at time zone 'America/Bogota')::date))$a$);
  assert n <> d, 'oficiales'; execute n;
end $m$;

select cron.schedule('tumbao-precio-mensualidad-2027', '0 5 1 1 *',
$c$update public.ajustes set valor = '138000', nota = coalesce(nota, '') || ' | $138.000 desde el 1 ene 2027 (0290)' where clave = 'mensualidad_valor_cop' and (now() at time zone 'America/Bogota')::date = date '2027-01-01'$c$);
