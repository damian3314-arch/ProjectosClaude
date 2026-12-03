-- 0229 · Camiseta Tumbao 2027: preventa que se COBRA EN LA PÁGINA y llega sola al admin.
--
-- Damián (3 dic): «la página debe cobrar de una y pasar a la de admin todo, así como la de Reservas: la persona paga en la página».
--
-- MISMO MOTOR QUE LA TIQUETERA EN LÍNEA (0098/0112), SIN TOCAR NINGUNA FUNCIÓN QUE YA CORRE
--   1. La página crea el pedido (`pendiente_pago`, 30 min) y muestra los datos de transferencia.
--   2. «Ya pagué» solo anota la hora y la referencia.
--   3. La página pregunta sola (conciliar_camiseta): ¿llegó un depósito del banco, sin dueño, del mismo valor y de esa hora? Si hay uno y
--      solo uno que le calce, el pedido queda `pagada` y el depósito se gasta.
--   4. Si pasan los minutos sin cruzar, queda `pendiente_validacion`: recepción la valida a mano en el admin («Camisetas»), con el
--      depósito o con la referencia del comprobante. Igual que una tiquetera.
--   · registrar_pago_y_conciliar (la función más delicada) NO se modifica: el cruce de camisetas lo hace conciliar_camiseta, que además
--     no le quita el depósito a una reserva ni a una tiquetera pendiente del mismo valor.
--   · Al quedar pagada entra a la caja del día como ingreso, concepto 'camiseta', transferencia (disparador, una sola vez).
--
-- EL PRECIO NUNCA LO MANDA EL NAVEGADOR
--   Kits, precios, descuento, tope de letras, tallas y cierre viven en el ajuste `camiseta_preventa`. La página solo manda la CLAVE del kit.
--   El descuento (kit con plan) solo se da si el celular tiene un plan vigente: una tiquetera confirmada con saldo o una mensualidad pagada
--   en los últimos 45 días. Si no lo encuentra, el servidor lo dice y la página ofrece pagar sin descuento o sacar el plan primero.
--
-- RIESGO: no se probó contra la base. Revisar con una compra de $1 de prueba (cambiar el ajuste en un entorno de pruebas) antes de abrir.

-- ── 1. configuración editable sin migración ─────────────────────────
insert into ajustes (clave, valor, nota) values (
  'camiseta_preventa',
  '{"abierta":true,"cierre":"2026-12-31","entrega":"finales de enero","descuento_pct":15,"max_nombre":12,
    "tallas":["XS","S","M","L","XL"],
    "kits":[{"clave":"camiseta","nombre":"La camiseta","precio_cop":65000},
            {"clave":"sabor","nombre":"Kit Sabor","precio_cop":85000},
            {"clave":"completo","nombre":"Kit Tumbao Completo","precio_cop":135000}]}',
  'Preventa de la camiseta 2027: kits y precios (PROVISIONALES hasta que Damián los confirme), descuento por plan, cierre, tallas y tope '
  || 'de letras del nombre. El navegador solo manda la clave del kit. 0229.'
) on conflict (clave) do nothing;

-- ── 2. la tabla de pedidos ──────────────────────────────────────────
create table if not exists camisetas_pedidos (
  id            bigserial primary key,
  codigo        text not null unique,
  creada_en     timestamptz not null default now(),
  nombre        text not null,           -- quién hace el pedido (y paga)
  telefono      text not null,
  nombre_espalda text not null,
  talla         text not null,
  kit           text not null,
  kit_nombre    text not null,
  palabra       text,                    -- «Este 2027 elijo…»
  plan          text not null default 'ninguno',
  precio_base   int  not null check (precio_base > 0),
  descuento_cop int  not null default 0 check (descuento_cop >= 0),
  total_cop     int  not null check (total_cop > 0),
  estado        text not null default 'pendiente_pago',
  expira_en     timestamptz,
  pagado_en     timestamptz,             -- cuando dijo «ya pagué»
  referencia    text,
  pago_id       uuid references pagos(id),
  confirmada_en timestamptz,
  entregada_en  timestamptz,
  nota          text,
  constraint camisetas_estado_ck
    check (estado in ('pendiente_pago', 'pendiente_validacion', 'pagada', 'descartada'))
);
create index if not exists camisetas_por_estado on camisetas_pedidos (estado, creada_en desc);
create index if not exists camisetas_por_telefono on camisetas_pedidos (telefono);

-- Solo el Worker (service_role) y las funciones del admin tocan la tabla.
alter table camisetas_pedidos enable row level security;
revoke all on camisetas_pedidos from public, anon, authenticated;
revoke all on sequence camisetas_pedidos_id_seq from public, anon, authenticated;

-- ── 3. configuración pública (sin precios de otros ni datos internos) ─
create or replace function public.camiseta_config()
returns jsonb language sql stable
set search_path to 'public', 'extensions', 'pg_temp'
as $$
  select coalesce((select valor::jsonb from ajustes where clave = 'camiseta_preventa'), '{}'::jsonb);
$$;
revoke all on function public.camiseta_config() from public, anon, authenticated;
grant execute on function public.camiseta_config() to service_role;

-- ¿Este celular tiene un plan vigente? (para el descuento)
create or replace function public.camiseta_tiene_plan(p_telefono text)
returns boolean language sql stable security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $$
  select exists (
           select 1 from tiqueteras t
            where solo_digitos(t.telefono) = solo_digitos(p_telefono)
              and t.activa and t.estado = 'confirmada'
              and t.vence_el >= (now() at time zone 'America/Bogota')::date
              and t.clases_usadas < t.clases_totales)
      or exists (
           select 1 from mensualidad_solicitudes m
            where right(regexp_replace(m.celular, '\D', '', 'g'), 10) = solo_digitos(p_telefono)
              and m.estado in ('pagada', 'atendida')
              and m.creado_at >= now() - interval '45 days');
$$;
revoke all on function public.camiseta_tiene_plan(text) from public, anon, authenticated;
grant execute on function public.camiseta_tiene_plan(text) to service_role;

-- ── 4. crear el pedido ──────────────────────────────────────────────
create or replace function public.iniciar_pedido_camiseta(
  p_nombre text, p_telefono text, p_espalda text, p_talla text,
  p_kit text, p_palabra text, p_plan text
) returns jsonb
language plpgsql security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare
  v_cfg      jsonb := camiseta_config();
  v_nombre   text := trim(coalesce(p_nombre, ''));
  v_tel      text := solo_digitos(coalesce(p_telefono, ''));
  v_esp      text := upper(regexp_replace(trim(coalesce(p_espalda, '')), '\s+', ' ', 'g'));
  v_max      int  := coalesce((v_cfg->>'max_nombre')::int, 12);
  v_kit      jsonb;
  v_base     int;
  v_dto      int := 0;
  v_plan     text := case when p_plan in ('activo', 'comprando') then p_plan else 'ninguno' end;
  v_codigo   text;
  v_intentos int := 0;
  v_id       bigint;
begin
  if coalesce((v_cfg->>'abierta')::boolean, false) is not true
     or (v_cfg->>'cierre') is null
     or (now() at time zone 'America/Bogota')::date > (v_cfg->>'cierre')::date then
    return jsonb_build_object('ok', false, 'error', 'PREVENTA_CERRADA',
      'mensaje', 'La preventa ya cerró. Escríbenos y te avisamos cuando abramos otra tanda.');
  end if;
  if length(v_nombre) < 2 then
    return jsonb_build_object('ok', false, 'error', 'NOMBRE_INVALIDO', 'mensaje', 'Escribe tu nombre completo.');
  end if;
  if length(v_tel) <> 10 then
    return jsonb_build_object('ok', false, 'error', 'CELULAR_INVALIDO', 'mensaje', 'El celular debe tener 10 dígitos.');
  end if;
  if length(v_esp) < 2 or length(v_esp) > v_max or v_esp !~ '^[A-ZÁÉÍÓÚÑÜ ]+$' then
    return jsonb_build_object('ok', false, 'error', 'NOMBRE_ESPALDA_INVALIDO',
      'mensaje', 'El nombre de la espalda lleva solo letras, de 2 a ' || v_max || '.');
  end if;
  if not (v_cfg->'tallas') ? p_talla then
    return jsonb_build_object('ok', false, 'error', 'TALLA_INVALIDA', 'mensaje', 'Elige una talla de la lista.');
  end if;

  select x into v_kit from jsonb_array_elements(v_cfg->'kits') x where x->>'clave' = p_kit;
  if v_kit is null then
    return jsonb_build_object('ok', false, 'error', 'KIT_INVALIDO', 'mensaje', 'Ese kit no existe. Elige uno de la lista.');
  end if;
  v_base := (v_kit->>'precio_cop')::int;

  -- El descuento solo existe si el plan se comprueba. «comprando» no lo recibe: primero se saca el plan y luego se vuelve.
  if v_plan <> 'ninguno' then
    if camiseta_tiene_plan(v_tel) then
      v_dto := v_base - (round((v_base * (100 - coalesce((v_cfg->>'descuento_pct')::int, 0)) / 100.0) / 1000.0) * 1000)::int;
      v_plan := 'activo';
    else
      return jsonb_build_object('ok', false, 'error', 'SIN_PLAN',
        'mensaje', 'No encontramos un plan vigente con ese celular. Paga el precio normal o saca tu plan y vuelve a apartar.');
    end if;
  end if;

  loop
    v_intentos := v_intentos + 1;
    v_codigo := 'CAM' || upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6));
    begin
      insert into camisetas_pedidos (codigo, nombre, telefono, nombre_espalda, talla, kit, kit_nombre, palabra, plan,
                                     precio_base, descuento_cop, total_cop, expira_en)
      values (v_codigo, v_nombre, v_tel, v_esp, p_talla, p_kit, v_kit->>'nombre',
              nullif(left(trim(coalesce(p_palabra, '')), 20), ''), v_plan,
              v_base, v_dto, v_base - v_dto, now() + interval '30 minutes')
      returning id into v_id;
      exit;
    exception when unique_violation then
      if v_intentos >= 5 then raise; end if;
    end;
  end loop;

  return jsonb_build_object('ok', true, 'id', v_id, 'codigo', v_codigo, 'kit', v_kit->>'nombre',
    'precio_base', v_base, 'descuento_cop', v_dto, 'total_cop', v_base - v_dto);
end;
$function$;
revoke all on function public.iniciar_pedido_camiseta(text, text, text, text, text, text, text) from public, anon, authenticated;
grant execute on function public.iniciar_pedido_camiseta(text, text, text, text, text, text, text) to service_role;

-- ── 5. «ya pagué» ───────────────────────────────────────────────────
create or replace function public.camiseta_reportar_pago(p_codigo text, p_referencia text default null)
returns jsonb language plpgsql security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_p camisetas_pedidos%rowtype;
begin
  select * into v_p from camisetas_pedidos where upper(btrim(codigo)) = upper(btrim(p_codigo)) for update;
  if not found then return jsonb_build_object('ok', false, 'error', 'no_encontrada'); end if;
  if v_p.estado <> 'pendiente_pago' then
    return jsonb_build_object('ok', true, 'estado', v_p.estado, 'ya_estaba', true);
  end if;
  update camisetas_pedidos
     set pagado_en = now(), referencia = nullif(btrim(coalesce(p_referencia, '')), '')
   where id = v_p.id;
  return jsonb_build_object('ok', true, 'estado', 'pendiente_pago', 'ya_estaba', false);
end;
$function$;
revoke all on function public.camiseta_reportar_pago(text, text) from public, anon, authenticated;
grant execute on function public.camiseta_reportar_pago(text, text) to service_role;

-- ── 6. cruzar con un depósito del banco que nadie ha reclamado ──────
-- Gana el depósito solo si es ÚNICO por valor y hora, o si el nombre de quien transfiere se parece (≥0.5) y supera a los demás. No le quita
-- el depósito a una reserva ni a una tiquetera pendiente del mismo valor que le calce mejor.
create or replace function public.cruzar_camiseta(p_id bigint)
returns jsonb language plpgsql security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare
  v_p      camisetas_pedidos%rowtype;
  v_corte  timestamptz;
  v_pago   uuid;
  v_desde  timestamptz;
  v_hasta  timestamptz;
  v_pasada int;
begin
  select * into v_p from camisetas_pedidos where id = p_id;
  if not found or v_p.pago_id is not null or v_p.estado <> 'pendiente_pago' then
    return jsonb_build_object('ok', true, 'cruzada', false);
  end if;
  if v_p.expira_en is not null and v_p.expira_en <= now() then
    return jsonb_build_object('ok', true, 'cruzada', false);
  end if;

  v_corte := inicio_produccion()::timestamp at time zone 'America/Bogota';

  for v_pasada in 1..2 loop
    if v_pasada = 1 then
      v_desde := coalesce(v_p.pagado_en, v_p.creada_en) - interval '30 minutes';
      v_hasta := coalesce(v_p.pagado_en, v_p.creada_en) + interval '30 minutes';
    else
      v_desde := v_p.creada_en - interval '15 minutes';
      v_hasta := v_p.creada_en + interval '3 hours';
    end if;

    with cand as (
      select p.id, similitud_nombre(v_p.nombre, p.remitente) as pt,
             coalesce((
               select max(similitud_nombre(coalesce(q.pagador_nombre, q.nombre), p.remitente))
                 from reservas q join clases c on c.id = q.clase_id
                where q.pago_id is null
                  and q.estado in ('pendiente_pago', 'verificando', 'pendiente_validacion')
                  and (q.estado <> 'pendiente_pago' or q.expira_en is null or q.expira_en > now())
                  and c.precio_cop = v_p.total_cop
             ), -1) as pt_reserva,
             coalesce((
               select max(similitud_nombre(w.nombre, p.remitente))
                 from tiqueteras w
                where w.pago_id is null and w.estado = 'pendiente_pago' and w.precio_cop = v_p.total_cop
                  and (w.expira_en is null or w.expira_en > now())
             ), -1) as pt_tiquetera,
             coalesce((
               select max(similitud_nombre(w.nombre, p.remitente))
                 from camisetas_pedidos w
                where w.id <> v_p.id and w.pago_id is null and w.estado = 'pendiente_pago' and w.total_cop = v_p.total_cop
                  and (w.expira_en is null or w.expira_en > now())
             ), -1) as pt_otra
        from pagos p
       where not p.consumido and p.valor_cop = v_p.total_cop
         and p.fecha_pago >= v_corte and p.fecha_pago between v_desde and v_hasta
    ), orden as (
      select id, pt, count(*) over () as n, row_number() over (order by pt desc) as rn, lead(pt) over (order by pt desc) as segundo
        from cand
       where not (pt_reserva  >= 0.5 and pt_reserva  > pt)
         and not (pt_tiquetera >= 0.5 and pt_tiquetera > pt)
         and not (pt_otra     >= 0.5 and pt_otra     > pt)
    )
    select id into v_pago from orden where rn = 1 and (n = 1 or (pt >= 0.5 and pt > coalesce(segundo, -1)));

    exit when v_pago is not null;
  end loop;

  if v_pago is null then return jsonb_build_object('ok', true, 'cruzada', false); end if;

  perform 1 from pagos where id = v_pago and not consumido for update;
  if not found then return jsonb_build_object('ok', true, 'cruzada', false, 'motivo', 'lo_tomaron'); end if;

  update camisetas_pedidos
     set estado = 'pagada', pago_id = v_pago, confirmada_en = now()
   where id = p_id and pago_id is null and estado = 'pendiente_pago';
  if not found then return jsonb_build_object('ok', true, 'cruzada', false, 'motivo', 'ya_no_aplica'); end if;

  update pagos set consumido = true where id = v_pago;
  return jsonb_build_object('ok', true, 'cruzada', true, 'pago_id', v_pago);
end;
$function$;
revoke all on function public.cruzar_camiseta(bigint) from public, anon, authenticated;
grant execute on function public.cruzar_camiseta(bigint) to service_role;

-- La página pregunta «¿ya?» con el código.
create or replace function public.conciliar_camiseta(p_codigo text)
returns jsonb language plpgsql security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_p camisetas_pedidos%rowtype; v_cruce jsonb;
begin
  select * into v_p from camisetas_pedidos where upper(btrim(codigo)) = upper(btrim(p_codigo)) for update;
  if not found then return jsonb_build_object('ok', false, 'error', 'no_encontrada'); end if;

  if v_p.estado <> 'pendiente_pago' then
    return jsonb_build_object('ok', true, 'estado', v_p.estado, 'codigo', v_p.codigo,
      'nombre_espalda', v_p.nombre_espalda, 'total_cop', v_p.total_cop);
  end if;
  if v_p.expira_en is not null and v_p.expira_en <= now() then
    return jsonb_build_object('ok', true, 'estado', 'expirada', 'codigo', v_p.codigo);
  end if;

  v_cruce := cruzar_camiseta(v_p.id);
  if (v_cruce->>'cruzada')::boolean then
    return jsonb_build_object('ok', true, 'estado', 'pagada', 'codigo', v_p.codigo,
      'nombre_espalda', v_p.nombre_espalda, 'total_cop', v_p.total_cop);
  end if;
  return jsonb_build_object('ok', true, 'estado', 'pendiente_pago', 'codigo', v_p.codigo);
end;
$function$;
revoke all on function public.conciliar_camiseta(text) from public, anon, authenticated;
grant execute on function public.conciliar_camiseta(text) to service_role;

-- Se acabaron los minutos: pasa a validación humana, igual que una tiquetera.
create or replace function public.marcar_camiseta_pendiente_validacion(p_codigo text)
returns jsonb language plpgsql security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_p camisetas_pedidos%rowtype;
begin
  update camisetas_pedidos set estado = 'pendiente_validacion'
   where upper(btrim(codigo)) = upper(btrim(p_codigo)) and estado = 'pendiente_pago'
   returning * into v_p;
  if not found then
    select * into v_p from camisetas_pedidos where upper(btrim(codigo)) = upper(btrim(p_codigo));
    if not found then return jsonb_build_object('ok', false, 'error', 'no_encontrada'); end if;
  end if;
  return jsonb_build_object('ok', true, 'estado', v_p.estado, 'codigo', v_p.codigo);
end;
$function$;
revoke all on function public.marcar_camiseta_pendiente_validacion(text) from public, anon, authenticated;
grant execute on function public.marcar_camiseta_pendiente_validacion(text) to service_role;

-- ── 7. al quedar pagada, entra a la caja del día (una sola vez) ─────
create or replace function public.camiseta_ingreso_en_linea()
returns trigger language plpgsql security definer
set search_path to 'public', 'pg_temp'
as $$
declare v_dia date := (now() at time zone 'America/Bogota')::date;
begin
  if new.estado = 'pagada' and coalesce(old.estado, '') <> 'pagada' and new.total_cop > 0
     and not exists (select 1 from caja_movimientos m
                      where m.nota like '%Camiseta ' || new.codigo || '%' and not m.anulado) then
    if exists (select 1 from caja_cierres where dia = v_dia) then v_dia := v_dia + 1; end if;
    insert into caja_movimientos (dia, sentido, concepto, valor_cop, medio, nota, registrado_por, pago_id, cantidad, origen)
    values (v_dia, 'ingreso', 'camiseta', new.total_cop, 'transferencia',
            'Camiseta ' || new.codigo || ' · ' || new.kit_nombre || ' · ' || new.nombre_espalda || ' (' || new.talla || ') · de la página'
              || coalesce(' · ref ' || nullif(btrim(new.referencia), ''), ''),
            null, new.pago_id, 1, 'caja_menor');
  end if;
  return new;
end;
$$;
revoke all on function public.camiseta_ingreso_en_linea() from public, anon, authenticated;
drop trigger if exists camiseta_ingreso on public.camisetas_pedidos;
create trigger camiseta_ingreso
  after insert or update of estado on public.camisetas_pedidos
  for each row execute function public.camiseta_ingreso_en_linea();

-- ── 8. funciones del admin ──────────────────────────────────────────
create or replace function public.admin_camisetas_listar(p_token text, p_estado text default 'activas')
returns jsonb language plpgsql security definer
set search_path = public, extensions, pg_temp
as $function$
declare v_admin uuid; v_lista jsonb;
begin
  v_admin := verificar_token_admin(p_token);
  if v_admin is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', c.id, 'codigo', c.codigo, 'nombre', c.nombre, 'telefono', c.telefono,
           'nombre_espalda', c.nombre_espalda, 'talla', c.talla, 'kit', c.kit, 'kit_nombre', c.kit_nombre,
           'palabra', c.palabra, 'plan', c.plan, 'total_cop', c.total_cop, 'descuento_cop', c.descuento_cop,
           'estado', c.estado, 'creada_en', c.creada_en, 'confirmada_en', c.confirmada_en,
           'entregada_en', c.entregada_en, 'referencia', c.referencia,
           'reporto_pago', c.pagado_en is not null and c.estado <> 'pagada'
         ) order by (c.estado in ('pendiente_validacion', 'pendiente_pago')) desc, c.creada_en desc), '[]'::jsonb)
    into v_lista
    from camisetas_pedidos c
   where case p_estado
           when 'activas' then c.estado in ('pagada', 'pendiente_validacion')
                               or (c.estado = 'pendiente_pago' and c.pagado_en is not null)
           else true end;

  return jsonb_build_object('ok', true, 'pedidos', v_lista,
    'resumen', (select jsonb_build_object(
       'pagadas', count(*) filter (where estado = 'pagada'),
       'por_validar', count(*) filter (where estado in ('pendiente_validacion') or (estado = 'pendiente_pago' and pagado_en is not null)),
       'recaudado_cop', coalesce(sum(total_cop) filter (where estado = 'pagada'), 0))
       from camisetas_pedidos));
end;
$function$;
revoke all on function public.admin_camisetas_listar(text, text) from public, anon, authenticated;

create or replace function public.admin_camiseta_validar(
  p_token text, p_id bigint, p_pago_id uuid default null, p_referencia text default null)
returns jsonb language plpgsql security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_admin uuid; v_p camisetas_pedidos%rowtype;
  v_ref text := nullif(btrim(coalesce(p_referencia, '')), '');
begin
  v_admin := verificar_token_admin(p_token);
  if v_admin is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;

  select * into v_p from camisetas_pedidos where id = p_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'NO_EXISTE', 'mensaje', 'Ese pedido no existe. Recarga la lista.');
  end if;
  if v_p.estado = 'pagada' then
    return jsonb_build_object('ok', false, 'error', 'YA_PAGADA', 'mensaje', 'Ese pedido ya estaba pagado.');
  end if;
  if p_pago_id is null and (v_ref is null or length(v_ref) < 4) then
    return jsonb_build_object('ok', false, 'error', 'SOPORTE_REQUERIDO',
      'mensaje', 'Escoge el depósito del banco o escribe la referencia del comprobante que mandó.');
  end if;

  if p_pago_id is not null then
    perform 1 from pagos where id = p_pago_id for update;
    if not found then
      return jsonb_build_object('ok', false, 'error', 'PAGO_NO_EXISTE', 'mensaje', 'Ese depósito ya no está. Recarga la lista.');
    end if;
    if saldo_grupo(p_pago_id) < v_p.total_cop then
      return jsonb_build_object('ok', false, 'error', 'VALOR_NO_ALCANZA',
        'mensaje', 'A ese depósito le quedan ' || to_char(saldo_grupo(p_pago_id), 'FM999G999G999')
                   || ' y el pedido vale ' || to_char(v_p.total_cop, 'FM999G999G999') || '.');
    end if;
    perform gastar_del_grupo(p_pago_id, v_p.total_cop);
  end if;

  update camisetas_pedidos
     set estado = 'pagada', pago_id = coalesce(p_pago_id, pago_id), referencia = coalesce(v_ref, referencia),
         pagado_en = coalesce(pagado_en, now()), confirmada_en = now()
   where id = p_id returning * into v_p;

  return jsonb_build_object('ok', true, 'id', v_p.id, 'codigo', v_p.codigo, 'nombre', v_p.nombre,
    'telefono', v_p.telefono, 'con_deposito', p_pago_id is not null);
end;
$$;
revoke all on function public.admin_camiseta_validar(text, bigint, uuid, text) from public, anon, authenticated;

create or replace function public.admin_camiseta_descartar(p_token text, p_id bigint, p_motivo text default null)
returns jsonb language plpgsql security definer
set search_path = public, extensions, pg_temp
as $$
declare v_admin uuid; v_p camisetas_pedidos%rowtype;
begin
  v_admin := verificar_token_admin(p_token);
  if v_admin is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  update camisetas_pedidos set estado = 'descartada', nota = coalesce(nullif(btrim(p_motivo), ''), nota)
   where id = p_id and estado in ('pendiente_pago', 'pendiente_validacion') returning * into v_p;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'NO_SE_PUEDE', 'mensaje', 'Solo se descartan pedidos que no se han pagado.');
  end if;
  return jsonb_build_object('ok', true, 'id', v_p.id);
end;
$$;
revoke all on function public.admin_camiseta_descartar(text, bigint, text) from public, anon, authenticated;

-- Marcar entregada (cuando la camiseta ya llegó a su dueña o dueño).
create or replace function public.admin_camiseta_entregar(p_token text, p_id bigint, p_entregada boolean default true)
returns jsonb language plpgsql security definer
set search_path = public, extensions, pg_temp
as $$
declare v_admin uuid; v_p camisetas_pedidos%rowtype;
begin
  v_admin := verificar_token_admin(p_token);
  if v_admin is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  update camisetas_pedidos set entregada_en = case when p_entregada then now() else null end
   where id = p_id and estado = 'pagada' returning * into v_p;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'NO_SE_PUEDE', 'mensaje', 'Solo se entregan pedidos pagados.');
  end if;
  return jsonb_build_object('ok', true, 'id', v_p.id, 'entregada', p_entregada);
end;
$$;
revoke all on function public.admin_camiseta_entregar(text, bigint, boolean) from public, anon, authenticated;
