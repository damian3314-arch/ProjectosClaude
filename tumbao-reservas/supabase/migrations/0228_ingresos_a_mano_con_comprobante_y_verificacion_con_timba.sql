-- 0228 · Ingresos por transferencia anotados a mano: comprobante obligatorio y verificación al día siguiente con Timba.
--
-- Por qué (Damián, 1 dic 2026): al conciliar noviembre con el extracto, 9 de las 19 mensualidades que recepción apuntó a mano
-- (47 %) no tenían transferencia en el banco. La caja decía que había entrado plata que nunca llegó.
--
-- Cómo queda:
--   1. Un ingreso por transferencia SIN depósito enlazado exige el número del comprobante (en la nota). Sin él no se guarda.
--   2. Esa fila nace «pendiente» de verificar. Cada mañana la base intenta cruzarla sola con un aviso del banco (mismo valor,
--      ±1 día); si no hay cruce, Timba le manda a Tania la lista y ella confirma en la app del banco: «todas entraron»,
--      «1 y 3 sí, 2 no». Lo que Tania dice que sí entró queda «verificado»; lo que dice que no, «no_llego» y se le avisa a
--      Damián (no se anula sola: decide una persona).
--   3. El cierre del día suma lo de días anteriores que sigue sin verificar.
--
-- Solo aplica a filas nuevas. Las de antes quedan como están (verificacion = null).
-- Se aplicó en tres partes (apply_migration es atómico y la pasarela se cae con migraciones grandes).

-- ═══ Parte 1 · columnas, marca automática y comprobante obligatorio ═══
alter table public.caja_movimientos
  add column if not exists comprobante text,
  add column if not exists verificacion text,
  add column if not exists verificado_at timestamptz,
  add column if not exists verificado_por text,
  add column if not exists verificado_pago_id uuid;

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'caja_verificacion_ck') then
    alter table public.caja_movimientos add constraint caja_verificacion_ck
      check (verificacion is null or verificacion in ('pendiente', 'verificado', 'no_llego'));
  end if;
end $$;

create index if not exists caja_por_verificar on public.caja_movimientos (dia)
  where verificacion in ('pendiente', 'no_llego') and not anulado;

create or replace function public.caja_marcar_por_verificar()
returns trigger
language plpgsql
as $function$
begin
  if new.sentido = 'ingreso' and new.medio = 'transferencia' and new.pago_id is null
     and new.verificacion is null and coalesce(new.concepto, '') <> 'ajuste_conciliacion' then
    new.verificacion := 'pendiente';
    new.comprobante := nullif(btrim(coalesce(new.nota, '')), '');
  end if;
  return new;
end;
$function$;

create or replace trigger caja_por_verificar_trg
  before insert on public.caja_movimientos
  for each row execute function public.caja_marcar_por_verificar();

do $$
declare v_def text; v_nuevo text; v_marca text;
begin
  select pg_get_functiondef(p.oid) into v_def from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'caja_registrar';
  v_marca := E'  if p_pago_id is not null then\n    if p_sentido <> ''ingreso'' or p_medio <> ''transferencia'' then';
  if position(v_marca in v_def) = 0 then raise exception 'caja_registrar: no encuentro el punto de inserción'; end if;
  v_nuevo := replace(v_def, v_marca,
    E'  -- 0228: una transferencia sin depósito del banco necesita el comprobante; mañana se verifica contra el banco.\n' ||
    E'  if p_sentido = ''ingreso'' and p_medio = ''transferencia'' and p_pago_id is null\n' ||
    E'     and length(btrim(coalesce(p_nota, ''''))) < 4 then\n' ||
    E'    return jsonb_build_object(''ok'', false, ''error'', ''COMPROBANTE_REQUERIDO'',\n' ||
    E'      ''mensaje'', ''Una transferencia sin depósito del banco necesita el número del comprobante y el nombre o celular de quien pagó: escríbelos en la nota. '' ||\n' ||
    E'                   ''Mañana Timba le pide a Tania confirmar en el banco que entró.'');\n' ||
    E'  end if;\n\n' || v_marca);
  if v_nuevo = v_def then raise exception 'caja_registrar: el cambio no se aplicó'; end if;
  execute v_nuevo;
end $$;

-- ═══ Parte 2 · la verificación diaria ═══
-- Cruce automático: un aviso del banco con el mismo valor (±1 día) que nadie más reclamó verifica la fila.
create or replace function public.ingresos_verificar_auto()
returns int
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare r record; v_pago uuid; n int := 0;
begin
  for r in select id, valor_cop, dia from caja_movimientos
            where verificacion = 'pendiente' and not anulado
              and dia <= (now() at time zone 'America/Bogota')::date
            order by dia, created_at loop
    v_pago := null;
    select x.id into v_pago from pagos x
     where x.fusionado_en is null and x.valor_cop = r.valor_cop
       and (x.fecha_pago at time zone 'America/Bogota')::date between r.dia - 1 and r.dia + 1
       and not exists (select 1 from caja_movimientos c
                        where not c.anulado and (c.pago_id = x.id or c.verificado_pago_id = x.id))
       and not exists (select 1 from reservas rs where rs.pago_id = x.id)
     order by abs((x.fecha_pago at time zone 'America/Bogota')::date - r.dia), x.fecha_pago
     limit 1;
    if v_pago is not null then
      update caja_movimientos set verificacion = 'verificado', verificado_at = now(),
             verificado_por = 'banco', verificado_pago_id = v_pago
       where id = r.id;
      n := n + 1;
    end if;
  end loop;
  return n;
end;
$function$;

-- Lo que Tania tiene que mirar en el banco: lo pendiente de días anteriores, hasta 8, en orden.
create or replace function public.ingresos_por_verificar_lista(p_max int default 8)
returns jsonb
language sql
stable
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
  select coalesce(jsonb_agg(jsonb_build_object(
           'n', t.n, 'id', t.id, 'valor_cop', t.valor_cop, 'concepto', t.concepto,
           'dia', to_char(t.dia, 'DD/MM'), 'comprobante', t.comprobante) order by t.n), '[]'::jsonb)
    from (select row_number() over (order by m.dia, m.created_at) as n,
                 m.id, m.valor_cop, m.concepto, m.dia, m.comprobante
            from caja_movimientos m
           where m.verificacion = 'pendiente' and not m.anulado
             and m.dia < (now() at time zone 'America/Bogota')::date
           order by m.dia, m.created_at
           limit greatest(coalesce(p_max, 8), 1)) t;
$function$;

create or replace function public.ingresos_preguntar_a_tania()
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_tel text; v_hoy date; v_lista jsonb; v_cuantas int; v_texto text; v_lineas text := ''; v_auto int; r jsonb;
begin
  if coalesce((select valor from ajustes where clave = 'ingresos_timba'), 'apagado') <> 'encendido' then
    return jsonb_build_object('ok', true, 'activo', false);
  end if;
  v_tel := nullif(btrim(coalesce((select valor from ajustes where clave = 'salidas_tania_tel'), '')), '');
  if v_tel is null or v_tel !~ '^3[0-9]{9}$' then
    return jsonb_build_object('ok', true, 'activo', false, 'motivo', 'sin_telefono');
  end if;
  v_hoy := (now() at time zone 'America/Bogota')::date;

  -- Primero lo que el banco ya confirmó solo: a Tania solo le llega lo que de verdad hay que mirar.
  v_auto := ingresos_verificar_auto();

  if extract(isodow from v_hoy) = 7 then return jsonb_build_object('ok', true, 'domingo', true, 'verificadas_solas', v_auto); end if;
  if exists (select 1 from ajustes where clave = 'ingresos_pregunta_abierta' and valor <> ''
                and (valor::jsonb ->> 'at')::timestamptz > now() - interval '20 hours') then
    return jsonb_build_object('ok', true, 'ya_abierta', true, 'verificadas_solas', v_auto);
  end if;

  v_lista := ingresos_por_verificar_lista(8);
  if jsonb_array_length(v_lista) = 0 then
    return jsonb_build_object('ok', true, 'nada', true, 'verificadas_solas', v_auto);
  end if;
  select count(*) into v_cuantas from caja_movimientos
   where verificacion = 'pendiente' and not anulado and dia < v_hoy;

  for r in select * from jsonb_array_elements(v_lista) loop
    v_lineas := v_lineas || (r ->> 'n') || ') *$' || replace(to_char((r ->> 'valor_cop')::int, 'FM999G999G999'), ',', '.') || '* · '
             || coalesce(replace(r ->> 'concepto', '_', ' '), 'ingreso') || ' · ' || (r ->> 'dia')
             || coalesce(' · comprobante ' || nullif(r ->> 'comprobante', ''), '') || E'\n';
  end loop;

  v_texto := 'Hola Tania 👋 Soy Timba. Estas transferencias las anotaron a mano en caja y ningún aviso del banco las respalda. '
          || '¿Puedes mirar en la app del banco si entraron?' || E'\n\n' || v_lineas
          || case when v_cuantas > 8 then E'\n(Hay ' || v_cuantas || E' en total; te pregunto el resto después.)\n' else '' end
          || E'\nContéstame «todas entraron» o, por ejemplo, «1 y 3 sí, 2 no».';

  insert into ajustes (clave, valor, nota) values ('ingresos_pregunta_abierta', '',
    'Pregunta abierta de Timba a Tania sobre ingresos por verificar. 0228.') on conflict (clave) do nothing;
  update ajustes set valor = jsonb_build_object('ids', (select jsonb_agg(e ->> 'id' order by (e ->> 'n')::int) from jsonb_array_elements(v_lista) e),
                                                'at', now())::text
   where clave = 'ingresos_pregunta_abierta';

  perform nota_a(v_tel, 'Ingresos por verificar', v_texto, 'ingresos-tania:' || v_hoy::text);
  return jsonb_build_object('ok', true, 'preguntadas', jsonb_array_length(v_lista), 'pendientes', v_cuantas, 'verificadas_solas', v_auto);
end;
$function$;

-- La pregunta abierta, solo para el celular de Tania y solo si sigue habiendo algo pendiente en ella.
create or replace function public.ingresos_pregunta_actual(p_tel text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_tania text; v_abierta jsonb; v_items jsonb;
begin
  if coalesce((select valor from ajustes where clave = 'ingresos_timba'), 'apagado') <> 'encendido' then return null; end if;
  v_tania := nullif(btrim(coalesce((select valor from ajustes where clave = 'salidas_tania_tel'), '')), '');
  if v_tania is null or right(regexp_replace(coalesce(p_tel, ''), '\D', '', 'g'), 10) <> v_tania then return null; end if;
  begin v_abierta := nullif((select valor from ajustes where clave = 'ingresos_pregunta_abierta'), '')::jsonb;
  exception when others then v_abierta := null; end;
  if v_abierta is null then return null; end if;
  if (v_abierta ->> 'at')::timestamptz < now() - interval '3 days' then return null; end if;

  select jsonb_agg(jsonb_build_object('n', t.n, 'id', t.id, 'valor_cop', t.valor_cop, 'concepto', t.concepto,
                                      'dia', to_char(t.dia, 'DD/MM'), 'comprobante', t.comprobante) order by t.n)
    into v_items
    from (select o.n, m.id, m.valor_cop, m.concepto, m.dia, m.comprobante
            from jsonb_array_elements_text(v_abierta -> 'ids') with ordinality o(id, n)
            join caja_movimientos m on m.id = o.id::uuid
           where m.verificacion = 'pendiente' and not m.anulado) t;
  if v_items is null then return null; end if;
  return jsonb_build_object('at', v_abierta ->> 'at', 'items', v_items);
end;
$function$;

-- Lo que Tania contestó. Solo toca filas de SU pregunta abierta que sigan pendientes; el valor sale de la caja, nunca del mensaje.
create or replace function public.ingresos_verificar_timba(p_resultados jsonb)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_abierta jsonb; v_id uuid; r jsonb; v_si int := 0; v_no int := 0; v_ids uuid[] := '{}'; v_noes text := ''; v_m caja_movimientos; v_quedan jsonb;
begin
  begin v_abierta := nullif((select valor from ajustes where clave = 'ingresos_pregunta_abierta'), '')::jsonb;
  exception when others then v_abierta := null; end;
  if v_abierta is null then return jsonb_build_object('ok', false, 'error', 'SIN_PREGUNTA'); end if;
  if jsonb_typeof(p_resultados) <> 'array' then return jsonb_build_object('ok', false, 'error', 'FORMA_INVALIDA'); end if;

  for r in select * from jsonb_array_elements(p_resultados) loop
    if (r ->> 'n') !~ '^\d+$' or (r ->> 'resultado') not in ('si', 'no') then continue; end if;
    begin v_id := (v_abierta -> 'ids' ->> ((r ->> 'n')::int - 1))::uuid; exception when others then v_id := null; end;
    if v_id is null or v_id = any (v_ids) then continue; end if;
    select * into v_m from caja_movimientos where id = v_id and verificacion = 'pendiente' and not anulado for update;
    if not found then continue; end if;
    v_ids := v_ids || v_id;
    if r ->> 'resultado' = 'si' then
      update caja_movimientos set verificacion = 'verificado', verificado_at = now(), verificado_por = 'tania' where id = v_id;
      v_si := v_si + 1;
    else
      update caja_movimientos set verificacion = 'no_llego', verificado_at = now(), verificado_por = 'tania' where id = v_id;
      v_no := v_no + 1;
      v_noes := v_noes || '• $' || replace(to_char(v_m.valor_cop, 'FM999G999G999'), ',', '.') || ' · ' || replace(v_m.concepto, '_', ' ') || ' · '
             || to_char(v_m.dia, 'DD/MM') || coalesce(' · comprobante ' || nullif(v_m.comprobante, ''), '') || E'\n';
    end if;
  end loop;

  if v_no > 0 then
    perform nota_asistente('⚠️ Ingreso anotado en caja que NO llegó al banco',
      'Tania revisó el banco y dice que no entraron:' || E'\n' || v_noes ||
      E'\nSiguen en la caja como «no llegó». Hay que aclararlo con quien pagó: escríbele o llámalo para saber si el pago fue a otra cuenta o si no lo hizo. Si no pagó, anula el ingreso en caja; si aparece el depósito, enlázalo.',
      'ingreso-no-llego:' || to_char(now() at time zone 'America/Bogota', 'YYYY-MM-DD-HH24MI'));
  end if;

  v_quedan := ingresos_pregunta_actual((select valor from ajustes where clave = 'salidas_tania_tel'));
  if v_quedan is null then
    update ajustes set valor = '' where clave = 'ingresos_pregunta_abierta';
  end if;
  return jsonb_build_object('ok', true, 'verificadas', v_si, 'no_llegaron', v_no, 'quedan', coalesce(v_quedan -> 'items', '[]'::jsonb));
end;
$function$;

create or replace function public.ingresos_saltar_timba()
returns void
language sql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
  update ajustes set valor = '' where clave = 'ingresos_pregunta_abierta';
$function$;

revoke all on function public.ingresos_verificar_auto() from public, anon, authenticated;
revoke all on function public.ingresos_por_verificar_lista(int) from public, anon, authenticated;
revoke all on function public.ingresos_preguntar_a_tania() from public, anon, authenticated;
revoke all on function public.ingresos_pregunta_actual(text) from public, anon, authenticated;
revoke all on function public.ingresos_verificar_timba(jsonb) from public, anon, authenticated;
revoke all on function public.ingresos_saltar_timba() from public, anon, authenticated;

-- ═══ Parte 3 · interruptor, cron y el cierre del día ═══
insert into ajustes (clave, valor, nota) values
  ('ingresos_timba', 'encendido',
   'Timba le pide a Tania verificar en el banco los ingresos por transferencia anotados a mano. apagado / encendido. Usa el celular de salidas_tania_tel. 0228.'),
  ('ingresos_pregunta_abierta', '', 'Pregunta abierta de Timba a Tania sobre ingresos por verificar. 0228.')
on conflict (clave) do nothing;

-- 9:10 am Bogotá, lunes a sábado (la de las salidas es a las 9:30).
select cron.schedule('tumbao-ingresos-tania', '10 14 * * 1-6', 'select public.ingresos_preguntar_a_tania()');

-- El cierre suma lo de días anteriores que sigue sin verificar (pendiente o «no llegó»).
do $$
declare v_def text; v_nuevo text; v_marca text;
begin
  select pg_get_functiondef(p.oid) into v_def from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'caja_del_dia';
  v_marca := '''sin_respaldo_cop'', v_sin_resp, ''sin_respaldo_n'', v_sin_resp_n,';
  if position(v_marca in v_def) = 0 then raise exception 'caja_del_dia: no encuentro sin_respaldo'; end if;
  v_nuevo := replace(v_def, v_marca, v_marca ||
    E'\n      ''sin_verificar_cop'', (select coalesce(sum(m.valor_cop), 0) from caja_movimientos m where m.verificacion in (''pendiente'', ''no_llego'') and not m.anulado and m.dia < v_dia),' ||
    E'\n      ''sin_verificar_n'',   (select count(*) from caja_movimientos m where m.verificacion in (''pendiente'', ''no_llego'') and not m.anulado and m.dia < v_dia),' ||
    E'\n      ''no_llego_n'',        (select count(*) from caja_movimientos m where m.verificacion = ''no_llego'' and not m.anulado and m.dia < v_dia),');
  if v_nuevo = v_def then raise exception 'caja_del_dia: el cambio no se aplicó'; end if;
  execute v_nuevo;
end $$;

-- ═══ Parte 4 · lo que no llegó se le manda a recepción para que valide con quien pagó (Damián, 2 dic) ═══
-- Tania dice «no entró» → Timba le escribe a recepción (wa_recepcion_para) con el detalle: que escriba o llame a quien pagó,
-- pida el comprobante correcto y lo enlace, o cobre / anule el ingreso. Mientras siga sin aclararse, se le recuerda cada mañana.
do $$
declare v_def text; v_n text; m1 text; m2 text;
begin
  select pg_get_functiondef(p.oid) into v_def from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='ingresos_verificar_timba';
  m1 := '  v_quedan := ingresos_pregunta_actual(';
  if position(m1 in v_def) = 0 then raise exception 'm1'; end if;
  v_n := replace(v_def, m1,
    E'  if v_no > 0 then\n' ||
    E'    perform nota_recepcion(''⚠️ Plata anotada en caja que NO llegó al banco'',\n' ||
    E'      ''Tania revisó el banco y estas transferencias NO entraron:'' || E''\\n'' || v_noes ||\n' ||
    E'      E''\\nPor favor valida qué pasó: escríbele o llama a quien pagó. Si pagó a otra cuenta, pide el comprobante correcto y enlázalo en caja; si no pagó, cóbrale o anula el ingreso. Mientras no se aclare, sale marcado en el cierre.'',\n' ||
    E'      ''ingreso-no-llego-recepcion:'' || to_char(now() at time zone ''America/Bogota'', ''YYYY-MM-DD-HH24MI''));\n' ||
    E'  end if;\n\n' || m1);
  if v_n = v_def then raise exception 'sin cambio verificar'; end if;
  execute v_n;

  select pg_get_functiondef(p.oid) into v_def from pg_proc p where p.pronamespace='public'::regnamespace and p.proname='ingresos_preguntar_a_tania';
  m2 := E'  if exists (select 1 from ajustes where clave = ''ingresos_pregunta_abierta'' and valor <> ''''';
  if position(m2 in v_def) = 0 then raise exception 'm2'; end if;
  v_n := replace(v_def, m2,
    E'  -- Lo que Tania dijo que no llegó y sigue sin aclararse: se le recuerda a recepción una vez al día.\n' ||
    E'  select count(*), coalesce(string_agg(''• $'' || replace(to_char(valor_cop, ''FM999G999G999''), '','', ''.'') || '' · '' || replace(concepto, ''_'', '' '') || '' · '' || to_char(dia, ''DD/MM'')\n' ||
    E'                                   || coalesce('' · comprobante '' || nullif(comprobante, ''''), ''''), E''\\n'' order by dia), '''')\n' ||
    E'    into v_cuantas, v_texto from caja_movimientos\n' ||
    E'   where verificacion = ''no_llego'' and not anulado and verificado_at < now() - interval ''20 hours'';\n' ||
    E'  if v_cuantas > 0 then\n' ||
    E'    perform nota_recepcion(''Plata que no llegó al banco: falta aclarar'',\n' ||
    E'      ''Siguen sin aclararse estas transferencias que Tania no encontró en el banco:'' || E''\\n'' || v_texto ||\n' ||
    E'      E''\\nEscríbele o llama a quien pagó y resuélvelo en caja (enlazar el depósito o anular el ingreso).'',\n' ||
    E'      ''ingresos-no-llego-recordar:'' || v_hoy::text);\n' ||
    E'  end if;\n\n' || m2);
  if v_n = v_def then raise exception 'sin cambio preguntar'; end if;
  execute v_n;
end $$;
