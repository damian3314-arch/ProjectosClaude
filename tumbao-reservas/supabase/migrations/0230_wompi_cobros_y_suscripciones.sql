-- 0230 · Pagos con Wompi (PSE, tarjeta, Nequi) y cobro automático mensual (Damián, 8 dic 2026).
--
-- NACE APAGADO: ajustes.wompi_activo = 'apagado'. Mientras esté apagado la página no muestra nada nuevo y el Worker no llama a Wompi.
-- Se enciende cuando Damián tenga la cuenta de Wompi, las llaves guardadas como secretos del Worker y haya probado en sandbox.
--
-- Qué guarda:
--   · wompi_cobros: cada intento de cobro, con una referencia única que viaja a Wompi y vuelve en el aviso (webhook).
--   · wompi_suscripciones: quién autorizó el cobro automático (fuente de pago de Wompi, cuándo y con qué texto de términos).
--   · wompi_eventos: cada aviso de Wompi que llegó, con su checksum único: el mismo aviso nunca se procesa dos veces.
--
-- Cómo cuadra con lo que ya existe: un cobro aprobado queda como un `pagos` más (banco = 'wompi', consumido) unido a la
-- solicitud de mensualidad, que pasa a «pagada»; recepción la activa en AdminGym como siempre. Un cobro recurrente aprobado
-- le avisa a recepción que renueve en AdminGym; uno rechazado se reintenta y, agotados los intentos, se avisa a recepción.
-- La plata de Wompi llega al banco en depósitos agrupados: no se confunden con pagos de clientes (ver LEEME del Worker).
--
-- Las tablas solo las toca el Worker (llave de servicio): RLS sin políticas y sin permisos para anon ni authenticated.

-- ═══ Parte 1 · tablas e interruptores ═══
create table if not exists public.wompi_suscripciones (
  id                uuid primary key default gen_random_uuid(),
  solicitud_id      uuid references public.mensualidad_solicitudes(id),
  nombre            text not null,
  celular           text not null,
  correo            text not null,
  hora              time,
  metodo            text not null check (metodo in ('CARD', 'NEQUI', 'BANCOLOMBIA_TRANSFER')),
  payment_source_id bigint not null,
  estado            text not null default 'activa' check (estado in ('activa', 'pausada', 'cancelada', 'fallida')),
  proximo_cobro     date,
  intentos          int not null default 0,
  ultimo_error      text,
  permanencia_hasta date,
  aceptado_at       timestamptz not null default now(),
  aceptado_ip       text,
  terminos_version  text not null,
  creado_at         timestamptz not null default now(),
  actualizado_at    timestamptz not null default now()
);

create table if not exists public.wompi_cobros (
  id             uuid primary key default gen_random_uuid(),
  referencia     text not null unique,
  solicitud_id   uuid references public.mensualidad_solicitudes(id),
  suscripcion_id uuid references public.wompi_suscripciones(id),
  tipo           text not null check (tipo in ('unico', 'primero', 'recurrente')),
  valor_cop      int not null check (valor_cop > 0),
  estado         text not null default 'creado' check (estado in ('creado', 'pendiente', 'aprobado', 'rechazado', 'error', 'anulado')),
  wompi_tx_id    text,
  metodo         text,
  detalle        jsonb,
  creado_at      timestamptz not null default now(),
  actualizado_at timestamptz not null default now()
);
create index if not exists wompi_cobros_por_suscripcion on public.wompi_cobros (suscripcion_id, creado_at desc);
create index if not exists wompi_suscripciones_por_cobrar on public.wompi_suscripciones (proximo_cobro) where estado = 'activa';

create table if not exists public.wompi_eventos (
  id         uuid primary key default gen_random_uuid(),
  checksum   text not null unique,
  tipo       text,
  referencia text,
  datos      jsonb,
  creado_at  timestamptz not null default now()
);

alter table public.wompi_suscripciones enable row level security;
alter table public.wompi_cobros        enable row level security;
alter table public.wompi_eventos       enable row level security;
revoke all on table public.wompi_suscripciones, public.wompi_cobros, public.wompi_eventos from anon, authenticated;

insert into ajustes (clave, valor, nota) values
  ('wompi_activo', 'apagado',
   'Pagos con Wompi en la página de mensualidad. apagado / encendido. Necesita los secretos WOMPI_* en el Worker. 0230.'),
  ('wompi_recurrente', 'apagado',
   'Cobro automático mensual con Wompi (fuente de pago). apagado / encendido. Solo funciona con wompi_activo encendido. 0230.'),
  ('wompi_ambiente', 'sandbox',
   'sandbox o produccion: decide a qué URL de Wompi llama el Worker. 0230.'),
  ('wompi_reintentos', '3', 'Cuántas veces se reintenta un cobro automático rechazado antes de avisar a recepción. 0230.')
on conflict (clave) do nothing;

-- ═══ Parte 2 · configuración, inicio de un cobro y avisos de Wompi ═══
create or replace function public.wompi_config()
returns jsonb
language sql
stable security definer
set search_path to 'public', 'pg_temp'
as $function$
  select jsonb_build_object(
    'activo',     coalesce((select valor from ajustes where clave = 'wompi_activo'), 'apagado') = 'encendido',
    'recurrente', coalesce((select valor from ajustes where clave = 'wompi_recurrente'), 'apagado') = 'encendido',
    'ambiente',   case when (select valor from ajustes where clave = 'wompi_ambiente') = 'produccion' then 'produccion' else 'sandbox' end,
    'reintentos', coalesce(nullif((select valor from ajustes where clave = 'wompi_reintentos'), '')::int, 3));
$function$;

-- Abre un cobro para una solicitud que espera pago. El valor sale de la solicitud (nunca del navegador).
create or replace function public.wompi_iniciar(p_solicitud uuid, p_tipo text default 'unico')
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_s mensualidad_solicitudes; v_ref text;
begin
  if p_tipo not in ('unico', 'primero') then return jsonb_build_object('ok', false, 'error', 'TIPO_INVALIDO'); end if;
  select * into v_s from mensualidad_solicitudes where id = p_solicitud;
  if not found then return jsonb_build_object('ok', false, 'error', 'NO_EXISTE'); end if;
  if v_s.estado <> 'esperando_pago' then
    return jsonb_build_object('ok', false, 'error', 'ESTADO_' || upper(v_s.estado),
      'mensaje', 'Esta solicitud no está esperando pago.');
  end if;
  if coalesce(v_s.valor_cop, 0) <= 0 then return jsonb_build_object('ok', false, 'error', 'SIN_VALOR'); end if;

  v_ref := 'tum-' || to_char(now() at time zone 'America/Bogota', 'YYMMDD') || '-'
        || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10);
  insert into wompi_cobros (referencia, solicitud_id, tipo, valor_cop) values (v_ref, v_s.id, p_tipo, v_s.valor_cop);

  return jsonb_build_object('ok', true, 'referencia', v_ref, 'valor_cop', v_s.valor_cop, 'nombre', v_s.nombre,
                            'correo', v_s.correo, 'celular', v_s.celular, 'solicitud_id', v_s.id);
end;
$function$;

-- Un aviso de Wompi ya verificado por el Worker (checksum). Idempotente: el mismo checksum no se procesa dos veces.
create or replace function public.wompi_evento(
  p_checksum text, p_tipo text, p_referencia text, p_estado text, p_tx_id text, p_valor_cop int, p_metodo text, p_datos jsonb)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare
  n int; v_c wompi_cobros; v_est text; v_s wompi_suscripciones; v_sol mensualidad_solicitudes; v_pago uuid;
  v_ciclo int; v_max int; v_nombre text; v_hora text;
begin
  insert into wompi_eventos (checksum, tipo, referencia, datos) values (p_checksum, p_tipo, p_referencia, p_datos)
  on conflict (checksum) do nothing;
  get diagnostics n = row_count;
  if n = 0 then return jsonb_build_object('ok', true, 'accion', 'duplicado'); end if;
  if p_tipo is distinct from 'transaction.updated' then return jsonb_build_object('ok', true, 'accion', 'ignorado'); end if;

  select * into v_c from wompi_cobros where referencia = p_referencia for update;
  if not found then return jsonb_build_object('ok', true, 'accion', 'referencia_desconocida'); end if;
  if v_c.estado = 'aprobado' then return jsonb_build_object('ok', true, 'accion', 'ya_estaba'); end if;

  v_est := case upper(coalesce(p_estado, ''))
             when 'APPROVED' then 'aprobado' when 'DECLINED' then 'rechazado' when 'ERROR' then 'error'
             when 'VOIDED' then 'anulado' when 'PENDING' then 'pendiente' else null end;
  if v_est is null then return jsonb_build_object('ok', true, 'accion', 'estado_desconocido'); end if;

  -- El valor que Wompi dice haber cobrado tiene que ser el de la referencia: si no, no se da por pagado.
  if v_est = 'aprobado' and p_valor_cop is distinct from v_c.valor_cop then
    update wompi_cobros set estado = 'error', wompi_tx_id = p_tx_id, metodo = p_metodo, detalle = p_datos, actualizado_at = now()
     where id = v_c.id;
    perform nota_recepcion('⚠️ Wompi: el valor no coincide',
      'Wompi aprobó la referencia ' || p_referencia || ' por $' || coalesce(p_valor_cop::text, '?') ||
      ' y la solicitud era de $' || v_c.valor_cop || '. No se marcó como pagada: revísalo en el panel de Wompi.',
      'wompi-valor:' || p_referencia);
    return jsonb_build_object('ok', true, 'accion', 'valor_no_coincide');
  end if;

  update wompi_cobros set estado = v_est, wompi_tx_id = coalesce(p_tx_id, wompi_tx_id),
         metodo = coalesce(p_metodo, metodo), detalle = p_datos, actualizado_at = now()
   where id = v_c.id;

  select coalesce(nullif((select valor from ajustes where clave = 'wompi_reintentos'), '')::int, 3) into v_max;

  if v_est = 'aprobado' then
    if v_c.suscripcion_id is not null then select * into v_s from wompi_suscripciones where id = v_c.suscripcion_id; end if;
    v_nombre := coalesce(v_s.nombre, (select nombre from mensualidad_solicitudes where id = v_c.solicitud_id), 'Cliente Wompi');

    -- Queda como un pago más: consumido, para que no salga como «sin asignar» en caja.
    insert into pagos (banco, valor_cop, fecha_pago, referencia, remitente, hoja_fila, consumido, usado_cop)
    values ('wompi', v_c.valor_cop, now(), p_tx_id, v_nombre, 'wompi:' || coalesce(p_tx_id, p_referencia), true, v_c.valor_cop)
    on conflict (hoja_fila) where hoja_fila is not null do nothing
    returning id into v_pago;

    if v_c.tipo in ('unico', 'primero') and v_c.solicitud_id is not null then
      perform mensualidad_reportar_pago(v_c.solicitud_id, 'wompi:' || coalesce(p_tx_id, p_referencia));
      update mensualidad_solicitudes
         set pago_id = coalesce(pago_id, v_pago),
             nota = btrim(coalesce(nota || ' · ', '') || 'Pagada con Wompi (' || coalesce(p_metodo, '?') || ')')
       where id = v_c.solicitud_id;
    end if;

    if v_c.tipo = 'primero' and v_s.id is not null then
      -- Compras de fin de año: 45 días de vigencia; después, ciclos de 30.
      v_ciclo := case when (now() at time zone 'America/Bogota')::date <= date '2026-12-31' then 45 else 30 end;
      update wompi_suscripciones
         set proximo_cobro = (now() at time zone 'America/Bogota')::date + v_ciclo, intentos = 0, ultimo_error = null,
             actualizado_at = now()
       where id = v_s.id;
    elsif v_c.tipo = 'recurrente' and v_s.id is not null then
      update wompi_suscripciones
         set proximo_cobro = (now() at time zone 'America/Bogota')::date + 30, intentos = 0, ultimo_error = null,
             actualizado_at = now()
       where id = v_s.id;
      v_hora := coalesce(to_char(v_s.hora, 'HH24:MI'), '?');
      perform nota_recepcion('🔁 Renovación cobrada con Wompi',
        v_s.nombre || ' · ' || v_s.celular || ' · horario ' || v_hora || ' · $' || v_c.valor_cop ||
        E'\nSe cobró sola. Renuévala en AdminGym.', 'wompi-renueva:' || p_referencia);
    end if;
    return jsonb_build_object('ok', true, 'accion', 'aprobado', 'tipo', v_c.tipo);
  end if;

  if v_est in ('rechazado', 'error') and v_c.tipo = 'recurrente' and v_c.suscripcion_id is not null then
    update wompi_suscripciones
       set intentos = intentos + 1, ultimo_error = v_est, actualizado_at = now(),
           proximo_cobro = (now() at time zone 'America/Bogota')::date + 1,
           estado = case when intentos + 1 >= v_max then 'fallida' else estado end
     where id = v_c.suscripcion_id
    returning * into v_s;
    if v_s.estado = 'fallida' then
      perform nota_recepcion('⚠️ Cobro automático fallido',
        v_s.nombre || ' · ' || v_s.celular || ' · $' || v_c.valor_cop || E'\nSe rechazó ' || v_s.intentos ||
        E' veces seguidas. Escríbele para que pague o cambie su medio de pago.', 'wompi-fallido:' || v_s.id::text);
    end if;
  end if;
  return jsonb_build_object('ok', true, 'accion', v_est);
end;
$function$;

-- ═══ Parte 3 · suscripciones y cobro automático ═══
-- Crea la suscripción cuando la persona autorizó el cobro y Wompi ya creó su fuente de pago.
create or replace function public.wompi_suscribir(
  p_referencia text, p_payment_source_id bigint, p_metodo text, p_correo text, p_ip text, p_terminos text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_c wompi_cobros; v_sol mensualidad_solicitudes; v_id uuid;
begin
  select * into v_c from wompi_cobros where referencia = p_referencia for update;
  if not found or v_c.tipo <> 'primero' then return jsonb_build_object('ok', false, 'error', 'COBRO_INVALIDO'); end if;
  if v_c.suscripcion_id is not null then
    return jsonb_build_object('ok', true, 'suscripcion_id', v_c.suscripcion_id, 'ya_estaba', true);
  end if;
  if p_metodo not in ('CARD', 'NEQUI', 'BANCOLOMBIA_TRANSFER') then return jsonb_build_object('ok', false, 'error', 'METODO_INVALIDO'); end if;
  if coalesce(p_correo, '') !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then return jsonb_build_object('ok', false, 'error', 'CORREO_INVALIDO'); end if;
  if length(btrim(coalesce(p_terminos, ''))) < 2 then return jsonb_build_object('ok', false, 'error', 'SIN_TERMINOS'); end if;
  select * into v_sol from mensualidad_solicitudes where id = v_c.solicitud_id;
  if not found then return jsonb_build_object('ok', false, 'error', 'NO_EXISTE'); end if;

  insert into wompi_suscripciones (solicitud_id, nombre, celular, correo, hora, metodo, payment_source_id, aceptado_ip, terminos_version)
  values (v_sol.id, v_sol.nombre, v_sol.celular, lower(btrim(p_correo)), v_sol.hora, p_metodo, p_payment_source_id, left(p_ip, 60), p_terminos)
  returning id into v_id;
  update wompi_cobros set suscripcion_id = v_id, actualizado_at = now() where id = v_c.id;
  return jsonb_build_object('ok', true, 'suscripcion_id', v_id, 'valor_cop', v_c.valor_cop, 'nombre', v_sol.nombre);
end;
$function$;

-- Las suscripciones que hoy toca cobrar (solo si el cobro automático está encendido).
create or replace function public.wompi_por_cobrar()
returns jsonb
language sql
stable security definer
set search_path to 'public', 'pg_temp'
as $function$
  select case when coalesce((select valor from ajustes where clave = 'wompi_recurrente'), 'apagado') <> 'encendido'
              then '[]'::jsonb
         else coalesce((select jsonb_agg(jsonb_build_object('id', s.id, 'payment_source_id', s.payment_source_id, 'correo', s.correo,
                                                            'nombre', s.nombre, 'celular', s.celular, 'intentos', s.intentos) order by s.proximo_cobro)
                          from wompi_suscripciones s
                         where s.estado = 'activa' and s.proximo_cobro <= (now() at time zone 'America/Bogota')::date
                           and not exists (select 1 from wompi_cobros c
                                            where c.suscripcion_id = s.id and c.tipo = 'recurrente'
                                              and c.estado in ('creado', 'pendiente')
                                              and c.creado_at > now() - interval '20 hours')), '[]'::jsonb) end;
$function$;

-- Abre el cobro de hoy de una suscripción. El valor es el de la mensualidad VIGENTE en ese momento (140.000 desde el 1 de enero).
create or replace function public.wompi_cobro_recurrente(p_suscripcion uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_s wompi_suscripciones; v_valor int; v_ref text;
begin
  select * into v_s from wompi_suscripciones where id = p_suscripcion for update;
  if not found or v_s.estado <> 'activa' then return jsonb_build_object('ok', false, 'error', 'NO_ACTIVA'); end if;
  select coalesce(nullif((select valor from ajustes where clave = 'mensualidad_valor_cop'), '')::int, 125000) into v_valor;
  v_ref := 'susc-' || substr(replace(v_s.id::text, '-', ''), 1, 8) || '-' || to_char(now() at time zone 'America/Bogota', 'YYMMDD')
        || '-' || (v_s.intentos + 1);
  insert into wompi_cobros (referencia, solicitud_id, suscripcion_id, tipo, valor_cop)
  values (v_ref, v_s.solicitud_id, v_s.id, 'recurrente', v_valor)
  on conflict (referencia) do nothing;
  return jsonb_build_object('ok', true, 'referencia', v_ref, 'valor_cop', v_valor, 'payment_source_id', v_s.payment_source_id,
                            'correo', v_s.correo);
end;
$function$;

revoke all on function public.wompi_config() from public, anon, authenticated;
revoke all on function public.wompi_iniciar(uuid, text) from public, anon, authenticated;
revoke all on function public.wompi_evento(text, text, text, text, text, int, text, jsonb) from public, anon, authenticated;
revoke all on function public.wompi_suscribir(text, bigint, text, text, text, text) from public, anon, authenticated;
revoke all on function public.wompi_por_cobrar() from public, anon, authenticated;
revoke all on function public.wompi_cobro_recurrente(uuid) from public, anon, authenticated;
grant execute on function public.wompi_config() to service_role;
grant execute on function public.wompi_iniciar(uuid, text) to service_role;
grant execute on function public.wompi_evento(text, text, text, text, text, int, text, jsonb) to service_role;
grant execute on function public.wompi_suscribir(text, bigint, text, text, text, text) to service_role;
grant execute on function public.wompi_por_cobrar() to service_role;
grant execute on function public.wompi_cobro_recurrente(uuid) to service_role;
