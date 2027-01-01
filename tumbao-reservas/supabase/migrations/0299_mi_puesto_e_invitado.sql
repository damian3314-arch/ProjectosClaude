-- 0299 · Con mensualidad: apartar el puesto en la pista y traer a un invitado al mes (Damián, 1 ene 2027).
-- El puesto NO toca cupos: entre semana la mensualidad ya tiene su lugar contado (activos_plan). El sábado hay que tener la reserva.
-- El invitado entra por tomar_cupo como 'miembro' (igual que «plan a mano»): gasta cupo, no genera cobro ni aparece como pago pendiente.
-- Apagar todo: update ajustes set valor = 'apagado' where clave = 'puestos_mensualidad'; (o 'invitado_mensualidad').
create table if not exists public.puestos_apartados (
  id bigint generated always as identity primary key, clase_id uuid not null references public.clases(id), puesto int not null check (puesto between 1 and 35),
  telefono text not null, nombre text not null, apartado_at timestamptz not null default clock_timestamp(), liberado_at timestamptz,
  marcado_at timestamptz, marcado_por text, borrado_at timestamptz);
create unique index if not exists puestos_uno_por_clase on public.puestos_apartados (clase_id, puesto) where liberado_at is null;
create unique index if not exists puestos_uno_por_persona on public.puestos_apartados (clase_id, telefono) where liberado_at is null;
create table if not exists public.invitados_mensualidad (
  id bigint generated always as identity primary key, anfitrion_tel text not null, anfitrion text not null, invitado_tel text not null, invitado text not null,
  clase_id uuid not null references public.clases(id), reserva_id uuid not null references public.reservas(id), mes text not null, created_at timestamptz not null default now());
create index if not exists invitados_anfitrion on public.invitados_mensualidad (anfitrion_tel, mes);
create index if not exists invitados_tel on public.invitados_mensualidad (invitado_tel);
create index if not exists invitados_clase on public.invitados_mensualidad (clase_id);
alter table public.puestos_apartados enable row level security;
alter table public.invitados_mensualidad enable row level security;
revoke all on public.puestos_apartados, public.invitados_mensualidad from public, anon, authenticated;
insert into ajustes (clave, valor) values ('puestos_mensualidad', 'encendido'), ('invitado_mensualidad', 'encendido'), ('invitados_por_clase', '3') on conflict (clave) do nothing;

-- Las clases de los próximos 7 días donde esta persona ya tiene lugar.
create or replace function public.puesto_clases(p_tel text) returns table(id uuid, fecha_hora timestamptz, nombre text, profesor text, persona text)
language sql stable security definer set search_path to 'public', 'pg_temp' as $$
  select c.id, c.fecha_hora, c.nombre, c.profesor, initcap(btrim(coalesce(m.afiliado, r.nombre)))
    from clases c
    left join lateral (select x.afiliado from membresias x where right(solo_digitos(x.celular), 10) = p_tel and x.hora = (c.fecha_hora at time zone 'America/Bogota')::time
         and (c.fecha_hora at time zone 'America/Bogota')::date between x.inicio and x.fin
         and c.cupo_miembros is null and extract(isodow from c.fecha_hora at time zone 'America/Bogota') < 6 order by x.fin desc limit 1) m on true
    left join lateral (select y.nombre from reservas y where y.clase_id = c.id and right(solo_digitos(y.telefono), 10) = p_tel
         and y.tipo in ('miembro', 'cambio') and y.estado = 'confirmada' and y.origen <> 'invitado' and y.reprogramada_a is null limit 1) r on true
   where length(p_tel) = 10 and c.activa and c.fecha_hora > now() and (c.fecha_hora at time zone 'America/Bogota')::date < (now() at time zone 'America/Bogota')::date + 8
     and (m.afiliado is not null or r.nombre is not null)
$$;

create or replace function public.puesto_ver(p_celular text) returns jsonb
language plpgsql stable security definer set search_path to 'public', 'pg_temp' as $$
declare v_tel text := right(solo_digitos(p_celular), 10); v_cl jsonb; v_nom text; v_plan boolean; v_mes text := to_char(now() at time zone 'America/Bogota', 'YYYY-MM');
  v_inv boolean := coalesce((select valor from ajustes where clave = 'invitado_mensualidad'), '') = 'encendido'; v_tope int := coalesce((select valor::int from ajustes where clave = 'invitados_por_clase'), 3);
begin
  if coalesce((select valor from ajustes where clave = 'puestos_mensualidad'), '') <> 'encendido' then
    return jsonb_build_object('ok', false, 'error', 'APAGADO', 'mensaje', 'Por ahora los puestos se escogen al llegar.'); end if;
  select exists (select 1 from membresias m where right(solo_digitos(m.celular), 10) = v_tel and m.fin >= (now() at time zone 'America/Bogota')::date) into v_plan;
  select min(q.persona), jsonb_agg(jsonb_build_object('id', q.id, 'fecha_hora', q.fecha_hora, 'profesor', nullif(q.profesor, 'Por asignar'), 'cerrada', q.fecha_hora < now() + interval '30 minutes',
      'mio', (select p.puesto from puestos_apartados p where p.clase_id = q.id and p.telefono = v_tel and p.liberado_at is null),
      'ocupados', (select coalesce(jsonb_agg(p.puesto order by p.puesto), '[]'::jsonb) from puestos_apartados p where p.clase_id = q.id and p.telefono <> v_tel and p.liberado_at is null),
      'invitado', (select split_part(initcap(i.invitado), ' ', 1) from invitados_mensualidad i join reservas r on r.id = i.reserva_id and r.estado not in ('rechazada', 'expirada') where i.anfitrion_tel = v_tel and i.clase_id = q.id limit 1),
      'invita', v_inv and v_plan
        and (select c.cupo_tomado < c.cupo_total from clases c where c.id = q.id)
        and (select count(*) from invitados_mensualidad i join reservas r on r.id = i.reserva_id and r.estado not in ('rechazada', 'expirada') where i.clase_id = q.id) < v_tope
        and not exists (select 1 from invitados_mensualidad i join reservas r on r.id = i.reserva_id and r.estado not in ('rechazada', 'expirada')
                         where i.anfitrion_tel = v_tel and i.mes = to_char(q.fecha_hora at time zone 'America/Bogota', 'YYYY-MM'))) order by q.fecha_hora)
    into v_nom, v_cl from puesto_clases(v_tel) q;
  if v_cl is null then
    return jsonb_build_object('ok', false, 'error', case when v_plan then 'SIN_CLASES' else 'SIN_PLAN' end, 'mensaje', case when v_plan
      then 'Tu mensualidad está activa, pero no tienes clases en los próximos días.' else 'No encontramos una mensualidad activa con ese celular. Revisa el número o escríbenos por WhatsApp.' end); end if;
  return jsonb_build_object('ok', true, 'nombre', split_part(v_nom, ' ', 1), 'clases', v_cl, 'invitado_activo', v_inv and v_plan);
end $$;

create or replace function public.puesto_apartar(p_celular text, p_clase_id uuid, p_puesto int) returns jsonb
language plpgsql security definer set search_path to 'public', 'pg_temp' as $$
declare v_tel text := right(solo_digitos(p_celular), 10); q record; v_act int;
begin
  if coalesce((select valor from ajustes where clave = 'puestos_mensualidad'), '') <> 'encendido' then return jsonb_build_object('ok', false, 'error', 'APAGADO', 'mensaje', 'Por ahora los puestos se escogen al llegar.'); end if;
  select * into q from puesto_clases(v_tel) z where z.id = p_clase_id;
  if q.id is null then return jsonb_build_object('ok', false, 'error', 'SIN_LUGAR', 'mensaje', 'Esa clase no está en tu mensualidad.'); end if;
  if q.fecha_hora < now() + interval '30 minutes' then return jsonb_build_object('ok', false, 'error', 'CERRADA', 'mensaje', 'Falta menos de media hora: escoge tu puesto al llegar.'); end if;
  if p_puesto is not null and p_puesto not between 1 and 35 then return jsonb_build_object('ok', false, 'error', 'PUESTO_INVALIDO', 'mensaje', 'Ese puesto no existe.'); end if;
  perform pg_advisory_xact_lock(hashtext('puestos:' || p_clase_id::text));
  select puesto into v_act from puestos_apartados where clase_id = p_clase_id and telefono = v_tel and liberado_at is null;
  if p_puesto is not null and v_act = p_puesto then return jsonb_build_object('ok', true, 'puesto', p_puesto); end if;
  if p_puesto is not null and exists (select 1 from puestos_apartados where clase_id = p_clase_id and puesto = p_puesto and liberado_at is null) then
    return jsonb_build_object('ok', false, 'error', 'OCUPADO', 'mensaje', 'Ese puesto lo acaban de apartar. Escoge otro.'); end if;
  update puestos_apartados set liberado_at = clock_timestamp() where clase_id = p_clase_id and telefono = v_tel and liberado_at is null;
  if p_puesto is not null then insert into puestos_apartados (clase_id, puesto, telefono, nombre) values (p_clase_id, p_puesto, v_tel, q.persona); end if;
  return jsonb_build_object('ok', true, 'puesto', p_puesto);
end $$;

create or replace function public.invitado_apuntar(p_celular text, p_clase_id uuid, p_nombre text, p_invitado text) returns jsonb
language plpgsql security definer set search_path to 'public', 'extensions', 'pg_temp' as $$
declare v_tel text := right(solo_digitos(p_celular), 10); v_inv text := right(solo_digitos(p_invitado), 10); q record; r jsonb; v_mes text; v_memb bigint;
begin
  if coalesce((select valor from ajustes where clave = 'invitado_mensualidad'), '') <> 'encendido' then return jsonb_build_object('ok', false, 'error', 'APAGADO', 'mensaje', 'Por ahora no hay clase para invitados.'); end if;
  if length(btrim(coalesce(p_nombre, ''))) < 2 or v_inv !~ '^3[0-9]{9}$' then return jsonb_build_object('ok', false, 'error', 'DATOS', 'mensaje', 'Escribe el nombre y el celular de tu invitado.'); end if;
  if v_inv = v_tel then return jsonb_build_object('ok', false, 'error', 'MISMO', 'mensaje', 'Ese es tu celular. Escribe el de tu invitado.'); end if;
  select * into q from puesto_clases(v_tel) z where z.id = p_clase_id;
  if q.id is null then return jsonb_build_object('ok', false, 'error', 'SIN_LUGAR', 'mensaje', 'Invita a una clase de tu mensualidad.'); end if;
  select m.id into v_memb from membresias m where right(solo_digitos(m.celular), 10) = v_tel and (q.fecha_hora at time zone 'America/Bogota')::date between m.inicio and m.fin order by m.fin desc limit 1;
  if v_memb is null then return jsonb_build_object('ok', false, 'error', 'SIN_PLAN', 'mensaje', 'Para invitar necesitas tu mensualidad activa ese día.'); end if;
  v_mes := to_char(q.fecha_hora at time zone 'America/Bogota', 'YYYY-MM');
  perform pg_advisory_xact_lock(hashtext('invitados_mensualidad'));
  if exists (select 1 from invitados_mensualidad i join reservas x on x.id = i.reserva_id and x.estado not in ('rechazada', 'expirada') where i.anfitrion_tel = v_tel and i.mes = v_mes) then
    return jsonb_build_object('ok', false, 'error', 'YA_INVITO', 'mensaje', 'Ya usaste tu invitación de este mes.'); end if;
  if exists (select 1 from invitados_mensualidad i join reservas x on x.id = i.reserva_id and x.estado not in ('rechazada', 'expirada') where i.invitado_tel = v_inv) then
    return jsonb_build_object('ok', false, 'error', 'YA_FUE_INVITADO', 'mensaje', 'Esa persona ya vino como invitada. Esta vez invita a alguien más.'); end if;
  if exists (select 1 from membresias m where right(solo_digitos(m.celular), 10) = v_inv and (q.fecha_hora at time zone 'America/Bogota')::date between m.inicio and m.fin) then
    return jsonb_build_object('ok', false, 'error', 'YA_TIENE_PLAN', 'mensaje', 'Esa persona ya tiene mensualidad.'); end if;
  if exists (select 1 from reservas x where x.clase_id = p_clase_id and right(solo_digitos(x.telefono), 10) = v_inv and x.estado not in ('rechazada', 'expirada')) then
    return jsonb_build_object('ok', false, 'error', 'YA_RESERVO', 'mensaje', 'Esa persona ya tiene reserva para esta clase.'); end if;
  if (select count(*) from invitados_mensualidad i join reservas x on x.id = i.reserva_id and x.estado not in ('rechazada', 'expirada') where i.clase_id = p_clase_id)
     >= coalesce((select valor::int from ajustes where clave = 'invitados_por_clase'), 3) then
    return jsonb_build_object('ok', false, 'error', 'INVITADOS_LLENO', 'mensaje', 'Ya se llenaron los invitados de esa clase. Prueba otro día.'); end if;
  perform set_config('tumbao.plan_manual', '1', true);
  r := tomar_cupo(p_clase_id, initcap(btrim(left(p_nombre, 80))), v_inv, null, 'invitado', 'miembro');
  perform set_config('tumbao.plan_manual', '', true);
  if (r->>'ok')::boolean is not true then return r; end if;
  update reservas set pagador_nombre = left('Invitado de ' || q.persona, 80) where id = (r->>'reserva_id')::uuid;
  insert into invitados_mensualidad (anfitrion_tel, anfitrion, invitado_tel, invitado, clase_id, reserva_id, mes)
  values (v_tel, q.persona, v_inv, initcap(btrim(left(p_nombre, 80))), p_clase_id, (r->>'reserva_id')::uuid, v_mes);
  return jsonb_build_object('ok', true, 'invitado', split_part(initcap(btrim(p_nombre)), ' ', 1), 'codigo', r->>'codigo');
end $$;

-- Lo que recepción copia al tablero del salón. Hoy, o el próximo día con clase.
create or replace function public.admin_puestos(p_token text) returns jsonb
language plpgsql security definer set search_path to 'public', 'extensions', 'pg_temp' as $$
declare v_dia date; v_cl jsonb;
begin
  if verificar_token_admin(p_token) is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  select min((fecha_hora at time zone 'America/Bogota')::date) into v_dia from clases where activa and fecha_hora > now() - interval '20 minutes';
  select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'fecha_hora', c.fecha_hora,
      'puestos', (select coalesce(jsonb_agg(jsonb_build_object('puesto', p.puesto, 'nombre', p.nombre, 'marcado', p.marcado_at is not null) order by p.puesto), '[]'::jsonb) from puestos_apartados p where p.clase_id = c.id and p.liberado_at is null),
      'borrar', (select coalesce(jsonb_agg(distinct p.puesto), '[]'::jsonb) from puestos_apartados p where p.clase_id = c.id and p.liberado_at is not null and p.marcado_at is not null and p.borrado_at is null
                   and not exists (select 1 from puestos_apartados o where o.clase_id = c.id and o.puesto = p.puesto and o.liberado_at is null)),
      'invitados', (select coalesce(jsonb_agg(jsonb_build_object('nombre', i.invitado, 'de', i.anfitrion) order by i.id), '[]'::jsonb) from invitados_mensualidad i join reservas r on r.id = i.reserva_id and r.estado not in ('rechazada', 'expirada') where i.clase_id = c.id)) order by c.fecha_hora), '[]'::jsonb)
    into v_cl from clases c where c.activa and (c.fecha_hora at time zone 'America/Bogota')::date = v_dia and c.fecha_hora > now() - interval '20 minutes';
  return jsonb_build_object('ok', true, 'dia', v_dia, 'hoy', v_dia = (now() at time zone 'America/Bogota')::date, 'leido_at', clock_timestamp(), 'clases', v_cl);
end $$;

-- p_hasta: solo marca lo que la pantalla alcanzó a mostrar; lo que llegó después sigue pendiente.
create or replace function public.admin_puestos_marcar(p_token text, p_clase_id uuid, p_hasta timestamptz) returns jsonb
language plpgsql security definer set search_path to 'public', 'extensions', 'pg_temp' as $$
declare v record;
begin
  select * into v from verificar_token_admin_rol(p_token);
  if v.id is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  update puestos_apartados set marcado_at = now(), marcado_por = v.nombre where clase_id = p_clase_id and liberado_at is null and marcado_at is null and apartado_at <= p_hasta;
  update puestos_apartados set borrado_at = now() where clase_id = p_clase_id and liberado_at <= p_hasta and marcado_at is not null and borrado_at is null;
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.puesto_clases(text), public.puesto_ver(text), public.puesto_apartar(text, uuid, int), public.invitado_apuntar(text, uuid, text, text), public.admin_puestos(text), public.admin_puestos_marcar(text, uuid, timestamptz) from public, anon, authenticated;
grant execute on function public.puesto_ver(text), public.puesto_apartar(text, uuid, int), public.invitado_apuntar(text, uuid, text, text), public.admin_puestos(text), public.admin_puestos_marcar(text, uuid, timestamptz) to service_role;
