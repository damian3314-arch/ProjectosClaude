-- 0285: quien paga su mensualidad en la pagina queda con plan apenas el pago queda verificado (banco, Wompi o validado por la administradora).
-- Antes solo quedaba con plan cuando alguien la pasaba a AdminGym y se importaba; mientras tanto la pagina decia «no encontramos una mensualidad activa».
-- La fila es provisional (membresias.solicitud_id): la importacion de AdminGym la reemplaza por la real y la solicitud sigue «por procesar» hasta entonces.
-- Nunca activa un pago reportado sin verificar (estado por_validar).
-- Revertir: update ajustes set valor='apagado' where clave='plan_provisional_al_pagar';

alter table public.membresias add column if not exists solicitud_id uuid;
create unique index if not exists membresias_solicitud_uq on public.membresias (solicitud_id) where solicitud_id is not null;
comment on column public.membresias.solicitud_id is '0285: plan provisional por pago verificado en la pagina; AdminGym lo reemplaza al importar.';

insert into public.ajustes (clave, valor, nota)
values ('plan_provisional_al_pagar', 'encendido', '0285: quien paga la mensualidad en la pagina queda activa al verificarse el pago, sin esperar a AdminGym.')
on conflict (clave) do nothing;

create or replace function public.plan_provisional(p_id uuid)
returns boolean language plpgsql security definer set search_path to 'public', 'pg_temp' as $f$
declare
  s mensualidad_solicitudes; v_tel text; v_doc text; v_pago date; v_ini date; v_fin_actual date;
  v_hoy date := (now() at time zone 'America/Bogota')::date; v_sirve boolean;
begin
  select * into s from mensualidad_solicitudes where id = p_id;
  if not found then return false; end if;
  v_tel  := right(solo_digitos(s.celular), 10);
  v_doc  := nullif(solo_digitos(s.documento), '');
  v_pago := (coalesce(s.pagado_en, s.creado_at) at time zone 'America/Bogota')::date;

  v_sirve := coalesce((select valor from ajustes where clave = 'plan_provisional_al_pagar'), 'encendido') = 'encendido'
    and s.hora is not null and v_tel ~ '^3[0-9]{9}$'
    and (s.pago_id is not null or coalesce(s.nota, '') ~* 'Pagada con Wompi|Validado en el banco')
    -- pagada, o recien marcada a mano como procesada y todavia sin llegar de AdminGym
    and (s.estado = 'pagada' or (s.estado = 'atendida' and s.atendida_por is not null and s.atendida_at > now() - interval '2 days'))
    and v_pago > v_hoy - 45
    -- ya llego de AdminGym (mismo criterio de mensualidad_cerrar_registradas)
    and not exists (select 1 from membresias m
       where m.solicitud_id is null
         and (right(solo_digitos(m.celular), 10) = v_tel or (v_doc is not null and solo_digitos(m.documento) = v_doc))
         and m.fin >= v_hoy
         and (m.inicio >= (s.creado_at at time zone 'America/Bogota')::date - 2 or m.fin >= (s.creado_at at time zone 'America/Bogota')::date + 25));

  if not v_sirve then
    update membresias set inicio = date '2000-01-01', fin = date '2000-01-01' where solicitud_id = p_id and fin >= v_hoy;
    return false;
  end if;

  -- Si renueva antes de vencer, el plan nuevo empieza cuando termina el que tiene.
  select max(m.fin) into v_fin_actual from membresias m
   where m.solicitud_id is null and m.fin >= v_pago and m.inicio <= v_pago
     and (right(solo_digitos(m.celular), 10) = v_tel or (v_doc is not null and solo_digitos(m.documento) = v_doc));
  v_ini := greatest(v_pago, coalesce(s.inicio_deseado, v_pago), coalesce(v_fin_actual + 1, v_pago));

  insert into membresias (afiliado, membresia, hora, tipo, documento, celular, correo, inicio, fin, solicitud_id)
  values (s.nombre, 'MENSUALIDAD PAGADA EN LA PAGINA', s.hora, 'plan', s.documento, v_tel, s.correo, v_ini, v_ini + 29, p_id)
  on conflict (solicitud_id) where solicitud_id is not null
  do update set hora = excluded.hora, inicio = excluded.inicio, fin = excluded.fin;
  return true;
end $f$;

create or replace function public.planes_provisionales()
returns integer language plpgsql security definer set search_path to 'public', 'pg_temp' as $f$
declare r record; n int := 0;
begin
  for r in select id from mensualidad_solicitudes
            where estado = 'pagada' or (estado = 'atendida' and atendida_por is not null and atendida_at > now() - interval '2 days') loop
    if plan_provisional(r.id) then n := n + 1; end if;
  end loop;
  return n;
end $f$;

create or replace function public.plan_provisional_trg()
returns trigger language plpgsql security definer set search_path to 'public', 'pg_temp' as $f$
begin
  if new.estado = 'pagada' or old.estado = 'pagada' then
    perform plan_provisional(new.id);
    perform recalcular_cupos();
  end if;
  return null;
exception when others then
  raise warning 'plan_provisional_trg: %', sqlerrm; -- activar el plan nunca puede tumbar el registro del pago
  return null;
end $f$;

revoke all on function public.plan_provisional(uuid), public.planes_provisionales(), public.plan_provisional_trg() from public, anon, authenticated;
grant execute on function public.plan_provisional(uuid), public.planes_provisionales() to service_role;

create or replace trigger plan_provisional_aiu after update of estado, pago_id, inicio_deseado, hora on public.mensualidad_solicitudes
  for each row execute function public.plan_provisional_trg();

do $p$
declare d text; n text;
begin
  -- La importacion no arrastra las provisionales como «en gracia», y las vuelve a poner si AdminGym aun no las trae.
  d := pg_get_functiondef('public.importar_membresias(jsonb)'::regprocedure);
  n := replace(d, 'where m.fin < v_hoy and m.fin + v_gracia >= v_hoy;', 'where m.fin < v_hoy and m.fin + v_gracia >= v_hoy and m.solicitud_id is null;');
  assert n <> d, 'importar 1'; d := n;
  n := replace(d, E'  v_recalc := recalcular_cupos();\n  perform mensualidad_cerrar_registradas();\n',
                  E'  perform mensualidad_cerrar_registradas();\n  perform planes_provisionales(); -- 0285\n  v_recalc := recalcular_cupos();\n');
  assert n <> d, 'importar 2'; execute n;

  -- Una fila provisional no es prueba de que ya este en AdminGym.
  d := pg_get_functiondef('public.mensualidad_cerrar_registradas()'::regprocedure);
  n := replace(d, 'where s.estado in (''pagada'', ''esperando_pago'', ''lista_espera'')', 'where m.solicitud_id is null and s.estado in (''pagada'', ''esperando_pago'', ''lista_espera'')');
  assert n <> d, 'cerrar'; execute n;

  -- El cupo se cuenta una sola vez: como activa si la provisional ya rige, como pagada si no.
  d := pg_get_functiondef('public.mensualidad_cupos()'::regprocedure);
  n := replace(d, 'where s.hora = h.hora and s.estado = ''pagada'' and not s.es_renovacion)::int as pagadas,',
    'where s.hora = h.hora and s.estado = ''pagada'' and not s.es_renovacion
               and not exists (select 1 from membresias m where m.solicitud_id = s.id and m.hora = h.hora
                                and current_date between m.inicio and m.fin + v_gracia))::int as pagadas,
           (select count(*) from mensualidad_solicitudes s
             where s.hora = h.hora and s.estado = ''pagada'' and not s.es_renovacion)::int as por_procesar,');
  assert n <> d, 'cupos 1'; d := n;
  n := replace(d, '''por_procesar'', c.pagadas,', '''por_procesar'', c.por_procesar,');
  assert n <> d, 'cupos 2'; execute n;

  -- La fecha de fin provisional no dispara recordatorios de renovacion.
  d := pg_get_functiondef('public.renovacion_automatica()'::regprocedure);
  n := replace(d, E'      from membresias\n     order by', E'      from membresias where solicitud_id is null\n     order by');
  assert n <> d, 'renovacion'; execute n;
end $p$;
