-- 0301 · Hora límite para apartar o cambiar el puesto (Damián, 1 ene 2027): cierra antes de que llegue Luisa.
-- Tarde: 4:00 pm (ella llega 4:30). Mañana: una hora antes; la de 7:00 cierra 6:00 (ella llega 6:30).
create or replace function public.puesto_cierre(p_clase timestamptz) returns timestamptz
language sql stable set search_path to 'public', 'pg_temp' as $$
  select case when (p_clase at time zone 'America/Bogota')::time < time '12:00' then p_clase - interval '1 hour'
    else least(p_clase - interval '1 hour', ((p_clase at time zone 'America/Bogota')::date + time '16:00') at time zone 'America/Bogota') end
$$;
revoke all on function public.puesto_cierre(timestamptz) from public, anon, authenticated;
do $$ declare f text; a text; begin
  f := pg_get_functiondef('public.puesto_ver(text)'::regprocedure); a := '''cerrada'', q.fecha_hora < now() + interval ''30 minutes'',';
  if position(a in f) = 0 then raise exception 'ancla ver'; end if;
  execute replace(f, a, '''cerrada'', now() >= puesto_cierre(q.fecha_hora), ''hasta'', puesto_cierre(q.fecha_hora),');
  f := pg_get_functiondef('public.puesto_apartar(text,uuid,integer)'::regprocedure); a := 'if q.fecha_hora < now() + interval ''30 minutes'' then';
  if position(a in f) = 0 or position('Falta menos de media hora: escoge tu puesto al llegar.' in f) = 0 then raise exception 'ancla apartar'; end if;
  execute replace(replace(f, a, 'if now() >= puesto_cierre(q.fecha_hora) then'), 'Falta menos de media hora: escoge tu puesto al llegar.', 'Ya se cerró la hora para apartar puesto en esta clase. Escoge el tuyo al llegar.');
end $$;
