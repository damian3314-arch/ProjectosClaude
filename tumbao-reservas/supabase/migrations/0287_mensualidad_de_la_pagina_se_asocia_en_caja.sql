-- 0287 (Damian, 29 dic 2026): la mensualidad pagada en la pagina cuenta en caja el dia que la persona llega y la cajera la carga en AdminGym.
-- Hasta entonces su deposito aparece en «sin asociar» (Caja y Pendientes); la cajera lo escoge y queda el ingreso de ese dia, una sola vez.
-- La persona sigue activa para reservar desde que paga (0285): esto solo mueve el dia del registro en caja.
-- El candado YA_PAGO_EN_LA_PAGINA sigue para quien la anote a mano SIN escoger el deposito.
insert into public.ajustes (clave, valor, nota)
values ('mensualidad_asociar_desde', '2026-12-26', '0287: desde este dia, lo pagado en la pagina queda por asociar en caja. Revertir: 2099-01-01.')
on conflict (clave) do nothing;

create or replace function public.mensualidades_por_asociar()
returns table (pago_id uuid, valor_cop int, saldo_cop int, fecha_pago timestamptz, remitente text, referencia text, nombres text)
language sql stable security definer set search_path to 'public', 'pg_temp' as $f$
  select q.id, q.valor_cop, (q.debe - q.anotado)::int, q.fecha_pago, q.remitente, q.referencia, q.nombres
    from (
      select p.id, p.valor_cop, p.fecha_pago, p.remitente, p.referencia, s.nombres, s.debe,
             (select coalesce(sum(m.valor_cop), 0) from caja_movimientos m
               where not m.anulado and (m.pago_id = p.id or m.verificado_pago_id = p.id)) as anotado
        from pagos p
        join (select x.pago_id, string_agg(x.nombre, ', ' order by x.nombre) as nombres, sum(coalesce(x.valor_cop, 125000)) as debe
                from mensualidad_solicitudes x
               where x.pago_id is not null and x.estado in ('pagada', 'atendida') and x.nombre !~* 'prueba|vista previa'
               group by x.pago_id) s on s.pago_id = p.id
       where p.fusionado_en is null
         and (p.fecha_pago at time zone 'America/Bogota')::date
             >= coalesce(nullif((select valor from ajustes where clave = 'mensualidad_asociar_desde'), '')::date, date '2099-01-01')) q
   where q.debe > q.anotado
$f$;
revoke all on function public.mensualidades_por_asociar() from public, anon, authenticated;
grant execute on function public.mensualidades_por_asociar() to service_role;

do $p$
declare d text; n text;
begin
  -- 1. Caja del dia: en la lista para escoger, en el contador de «sin identificar», y ya no como ingreso automatico del dia que pago.
  d := pg_get_functiondef('public.caja_del_dia(text,date)'::regprocedure);
  n := replace(d, E'  select coalesce(jsonb_agg(jsonb_build_object(\n           ''id'', m.id, ''sentido'', m.sentido,',
$x$  -- 0287: mensualidades pagadas en la pagina que la cajera todavia no asocia.
  select v_libre_hoy + coalesce(sum(a.saldo_cop) filter (where a.fecha_pago >= v_desde), 0),
         v_libre_hoy_n + count(*) filter (where a.fecha_pago >= v_desde),
         v_libre + coalesce(sum(a.saldo_cop), 0), v_libre_n + count(*),
         coalesce(jsonb_agg(jsonb_build_object(
           'id', a.pago_id, 'valor_cop', a.valor_cop, 'fecha_pago', a.fecha_pago,
           'cuando', to_char(a.fecha_pago at time zone 'America/Bogota', 'DD/MM HH24:MI'),
           'dias', (v_dia - (a.fecha_pago at time zone 'America/Bogota')::date),
           'remitente', a.remitente, 'referencia', a.referencia,
           'usado_cop', a.valor_cop - a.saldo_cop, 'saldo_cop', a.saldo_cop,
           'es_grupo', false, 'partes', '[]'::jsonb, 'de_pagina', a.nombres) order by a.fecha_pago desc), '[]'::jsonb) || v_libres
    into v_libre_hoy, v_libre_hoy_n, v_libre, v_libre_n, v_libres
    from mensualidades_por_asociar() a where a.fecha_pago < v_hasta;

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', m.id, 'sentido', m.sentido,$x$);
  assert n <> d, 'dia 1'; d := n;
  n := replace(d, 'and not exists (select 1 from caja_movimientos m2 where m2.pago_id = p.id and not m2.anulado)',
    'and not exists (select 1 from caja_movimientos m2 where m2.pago_id = p.id and not m2.anulado)
               and not exists (select 1 from mensualidades_por_asociar() a where a.pago_id = p.id)');
  assert n <> d, 'dia 2'; execute n;

  -- 2. Pendientes (tablero).
  d := pg_get_functiondef('public.admin_pendientes(text)'::regprocedure);
  n := replace(d, E'  return jsonb_build_object(''ok'', true, ''reservas'', v_out,',
$x$  -- 0287
  select coalesce(jsonb_agg(jsonb_build_object(
           'pago_id', a.pago_id, 'valor_cop', a.valor_cop, 'fecha_pago', a.fecha_pago, 'remitente', a.remitente,
           'cuando', to_char(a.fecha_pago at time zone 'America/Bogota', 'DD/MM HH24:MI'),
           'saldo_cop', a.saldo_cop, 'es_grupo', false, 'partes', '[]'::jsonb, 'de_pagina', a.nombres)
         order by a.fecha_pago desc), '[]'::jsonb) || v_libres into v_libres from mensualidades_por_asociar() a;

  return jsonb_build_object('ok', true, 'reservas', v_out,$x$);
  assert n <> d, 'pendientes'; execute n;

  -- 3. Registrar el ingreso escogiendo ese deposito.
  d := pg_get_functiondef('public.caja_registrar(text,text,text,integer,text,text,uuid,integer,text)'::regprocedure);
  n := replace(d, E'  v_origen text;    -- 0069: de qué caja salió\n', E'  v_origen text;    -- 0069: de qué caja salió\n  v_asoc record; v_de_pagina boolean := false; v_nota_pag text;   -- 0287\n');
  assert n <> d, 'reg 1'; d := n;
  n := replace(d, E'    if saldo_grupo(p_pago_id) <= 0 then',
$x$    -- 0287: ya tiene dueña (pagó en la página); aquí solo se deja el ingreso del día en que llegó.
    select * into v_asoc from mensualidades_por_asociar() a where a.pago_id = p_pago_id;
    v_de_pagina := found;
    if v_de_pagina then
      if p_concepto not in ('mensualidad', 'media_mensualidad') then
        return jsonb_build_object('ok', false, 'error', 'ES_DE_MENSUALIDAD',
          'mensaje', 'Ese depósito es la mensualidad que ' || v_asoc.nombres || ' pagó en la página. Regístralo como mensualidad.');
      end if;
      if p_valor > v_asoc.saldo_cop then
        return jsonb_build_object('ok', false, 'error', 'VALOR_NO_COINCIDE',
          'mensaje', 'A ese depósito le quedan $' || to_char(v_asoc.saldo_cop, 'FM999G999G999') || ' por asociar.');
      end if;
      v_nota_pag := v_asoc.nombres || ' · pagó en la página el ' || to_char(v_asoc.fecha_pago at time zone 'America/Bogota', 'DD/MM');
    elsif saldo_grupo(p_pago_id) <= 0 then$x$);
  assert n <> d, 'reg 2'; d := n;
  n := replace(d, 'if p_valor > saldo_grupo(p_pago_id) then', 'if not v_de_pagina and p_valor > saldo_grupo(p_pago_id) then');
  assert n <> d, 'reg 3'; d := n;
  n := replace(d, E'  if p_pago_id is not null then\n    -- 0057: se reparte', E'  if p_pago_id is not null and not v_de_pagina then\n    -- 0057: se reparte');
  assert n <> d, 'reg 4'; d := n;
  n := replace(d, 'nullif(btrim(coalesce(p_nota, '''')), ''''), v_admin, p_pago_id,', 'coalesce(nullif(btrim(coalesce(p_nota, '''')), ''''), v_nota_pag), v_admin, p_pago_id,');
  assert n <> d, 'reg 5'; d := n;
  n := replace(d, ''' y ese ingreso ya está contado. No lo anotes otra vez.''', '''. No lo anotes aparte: escoge su depósito en la lista de depósitos sin asociar y queda el ingreso de hoy. Si no sale en la lista, ya se anotó.''');
  assert n <> d, 'reg 6'; execute n;

  -- 4. «Ya lo registre»: enlazar un cobro de hoy.
  d := pg_get_functiondef('public.caja_enlazar_deposito(text,uuid,uuid)'::regprocedure);
  n := replace(d, E'  if not exists (select 1 from pagos_sin_asignar where id = p_pago_id) then',
$x$  -- 0287: la mensualidad pagada en la página no gasta el depósito otra vez.
  select a.saldo_cop into v_saldo from mensualidades_por_asociar() a where a.pago_id = p_pago_id;
  if found then
    if v_mov.concepto not in ('mensualidad', 'media_mensualidad') or v_mov.valor_cop > v_saldo then
      return jsonb_build_object('ok', false, 'error', 'VALORES_DISTINTOS',
        'mensaje', 'Ese depósito es una mensualidad pagada en la página por $' || to_char(v_saldo, 'FM999G999G999') || '. El cobro que escogiste no es ese.');
    end if;
    update caja_movimientos set pago_id = p_pago_id, verificacion = 'verificado', verificado_at = now(), verificado_por = 'banco' where id = p_mov_id;
    return jsonb_build_object('ok', true, 'mov_id', p_mov_id, 'pago_id', p_pago_id, 'concepto', v_mov.concepto,
      'valor_cop', v_mov.valor_cop, 'sobrante_cop', v_saldo - v_mov.valor_cop);
  end if;

  if not exists (select 1 from pagos_sin_asignar where id = p_pago_id) then$x$);
  assert n <> d, 'enlazar'; execute n;

  -- 5. Anular: el deposito sigue siendo de su mensualidad, solo vuelve a quedar por asociar.
  d := pg_get_functiondef((select oid from pg_proc where proname = 'caja_anular' and pronamespace = 'public'::regnamespace and prosrc like '%if v_mov.pago_id is not null then%'));
  n := replace(d, 'if v_mov.pago_id is not null then', 'if v_mov.pago_id is not null and not exists (select 1 from mensualidad_solicitudes s where s.pago_id = v_mov.pago_id) then');
  assert n <> d, 'anular'; execute n;
end $p$;
