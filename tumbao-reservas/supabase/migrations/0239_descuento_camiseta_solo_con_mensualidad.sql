-- 0239 · 13 dic (Damián): el descuento de la camiseta aplica SOLO a clientes con mensualidad (ya no con tiquetera).
-- «Con mensualidad» = una membresía vigente en el reporte de AdminGym con ese celular, o una mensualidad pagada por la página en los últimos
-- 45 días que aún no aparece en el reporte. Aplicada en vivo.
create or replace function public.camiseta_tiene_plan(p_telefono text)
returns boolean language sql stable security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $$
  select exists (
           select 1 from membresias m
            where right(regexp_replace(coalesce(m.celular, ''), '\D', '', 'g'), 10) = solo_digitos(p_telefono)
              and (now() at time zone 'America/Bogota')::date between m.inicio and m.fin)
      or exists (
           select 1 from mensualidad_solicitudes s
            where right(regexp_replace(s.celular, '\D', '', 'g'), 10) = solo_digitos(p_telefono)
              and s.estado in ('pagada', 'atendida')
              and s.creado_at >= now() - interval '45 days');
$$;
revoke all on function public.camiseta_tiene_plan(text) from public, anon, authenticated;
grant execute on function public.camiseta_tiene_plan(text) to service_role;

do $$ declare d text; n text; begin
  select pg_get_functiondef('public.iniciar_pedido_camiseta(text,text,text,text,text,text,text)'::regprocedure) into d;
  n := replace(d, 'No encontramos un plan vigente con ese celular. Paga el precio normal o saca tu plan y vuelve a apartar.',
                  'No encontramos una mensualidad vigente con ese celular. El descuento es solo para clientes con mensualidad: paga el precio normal o saca tu mensualidad y vuelve a apartar.');
  assert n <> d, 'mensaje no encontrado';
  execute n;
end $$;
