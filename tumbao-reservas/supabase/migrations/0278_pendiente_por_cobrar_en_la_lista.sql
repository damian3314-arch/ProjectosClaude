-- pendiente por cobrar: reservó para pagar al llegar y no hay un cobro vivo ni un depósito que lo respalde
create or replace function public.reserva_por_cobrar(r reservas) returns boolean
language sql stable security definer set search_path to 'public', 'pg_temp' as $f$
  select coalesce(r.cobra_en_puerta, false) and r.estado = 'confirmada' and r.pago_id is null and r.reprogramada_a is null
     and not exists (select 1 from caja_movimientos m where m.id = r.cobro_mov_id and not m.anulado)
$f$;
revoke all on function public.reserva_por_cobrar(reservas) from public, anon, authenticated;
grant execute on function public.reserva_por_cobrar(reservas) to service_role;

create or replace function public.admin_cobrar_puerta(p_token text, p_codigo text, p_medio text, p_pago_id uuid default null)
returns jsonb language plpgsql security definer set search_path to 'public', 'extensions', 'pg_temp' as $f$
declare v_admin uuid; r reservas%rowtype; v_valor int; v jsonb; v_dep jsonb;
begin
  v_admin := verificar_token_admin(p_token);
  if v_admin is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  select * into r from reservas where codigo = upper(btrim(coalesce(p_codigo, ''))) for update;
  if not found then return jsonb_build_object('ok', false, 'error', 'NO_EXISTE', 'mensaje', 'No encontré esa reserva.'); end if;
  if not reserva_por_cobrar(r) then
    return jsonb_build_object('ok', false, 'error', 'YA_COBRADA', 'mensaje', 'Esa reserva no tiene nada pendiente por cobrar. Recarga la lista.');
  end if;
  if p_medio not in ('efectivo', 'transferencia') then return jsonb_build_object('ok', false, 'error', 'MEDIO_INVALIDO'); end if;
  v_valor := valor_reserva(r.id);

  if p_medio = 'transferencia' and p_pago_id is null then
    select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'remitente', p.remitente, 'valor_cop', p.valor_cop, 'saldo_cop', p.saldo_grupo_cop,
             'cuando', to_char(p.fecha_pago at time zone 'America/Bogota', 'DD/MM HH24:MI')) order by p.fecha_pago desc), '[]'::jsonb)
      into v_dep from pagos_sin_asignar p
     where p.fecha_pago > now() - interval '3 days' and p.saldo_grupo_cop >= v_valor;
    return jsonb_build_object('ok', true, 'cobrada', false, 'valor_cop', v_valor, 'depositos', v_dep);
  end if;

  v := caja_registrar(p_token, 'ingreso', 'clase_suelta', v_valor, p_medio,
         'Reserva ' || r.codigo || ' — ' || r.nombre || ' (pagó al llegar)', case when p_medio = 'transferencia' then p_pago_id end);
  if coalesce((v->>'ok')::boolean, false) is not true then return v; end if;
  update reservas set cobrado_en_puerta_at = now(), cobro_mov_id = (v->>'id')::uuid, updated_at = now() where id = r.id;
  return jsonb_build_object('ok', true, 'cobrada', true, 'valor_cop', v_valor, 'nombre', r.nombre);
end $f$;
revoke all on function public.admin_cobrar_puerta(text, text, text, uuid) from public, anon, authenticated;
grant execute on function public.admin_cobrar_puerta(text, text, text, uuid) to service_role;

do $mig$
declare d text; n text; a int; b int;
begin
  d := pg_get_functiondef('public.admin_lista_clase'::regproc);
  n := replace(d, E'      ''a_mano'',     r.origen = ''recepcion'',', E'      ''a_mano'',     r.origen = ''recepcion'',\n      ''por_cobrar'', reserva_por_cobrar(r),\n      ''valor_cop'',  case when reserva_por_cobrar(r) then valor_reserva(r.id) end,');
  assert n <> d, 'lista 1'; d := n;
  n := replace(d, E'      ''sin_confirmar'',   (', E'      ''por_cobrar_n'',    (select count(*)::int from jsonb_array_elements(v_res) e where (e->>''por_cobrar'')::boolean and not (e->>''no_vino'')::boolean),\n      ''por_cobrar_cop'',  (select coalesce(sum((e->>''valor_cop'')::int), 0)::int from jsonb_array_elements(v_res) e where (e->>''por_cobrar'')::boolean and not (e->>''no_vino'')::boolean),\n      ''sin_confirmar'',   (');
  assert n <> d, 'lista 2'; execute n;

  d := pg_get_functiondef('public.admin_tablero'::regproc);
  n := replace(d, E'      ''por_validar'', n.por_validar,\n      ''esperando''', E'      ''por_validar'', n.por_validar,\n      ''por_cobrar'',  n.por_cobrar,\n      ''esperando''');
  assert n <> d, 'tab 1'; d := n;
  n := replace(d, E'        count(*) filter (where r.estado = ''pendiente_validacion'')::int  as por_validar,', E'        count(*) filter (where r.no_vino_at is null and reserva_por_cobrar(r))::int as por_cobrar,\n        count(*) filter (where r.estado = ''pendiente_validacion'')::int  as por_validar,');
  assert n <> d, 'tab 2'; execute n;

  -- marcar la entrada ya no da por hecho que pagó en efectivo: se cobra aparte
  d := pg_get_functiondef('public.admin_marcar_asistencia'::regproc);
  a := position('      -- ── el cobro de quien pagaba al llegar ──' in d);
  b := position(E'    else\n      delete from asistencias where reserva_id' in d);
  assert a > 0 and b > a, 'marcar';
  n := left(d, a - 1) || E'      -- 28 dic 2026: marcar la entrada no cobra. El cobro lo dice recepción con admin_cobrar_puerta; si no, queda «pendiente por cobrar».\n\n' || substring(d from b);
  execute n;

  -- un cobro anulado devuelve la reserva a pendiente
  d := pg_get_functiondef('public.caja_anular(text, uuid, text)'::regprocedure);
  n := replace(d, E'  if v_mov.pago_id is not null then\n    perform devolver', E'  update reservas set cobrado_en_puerta_at = null, cobro_mov_id = null, updated_at = now() where cobro_mov_id = p_id and cobra_en_puerta;\n\n  if v_mov.pago_id is not null then\n    perform devolver');
  assert n <> d, 'anular'; execute n;

  -- quien no vino y no había pagado no se lleva un crédito
  d := pg_get_functiondef('public.admin_marcar_no_vino'::regproc);
  n := replace(d, E'  -- No vino: si alguien', E'  if reserva_por_cobrar(v_res) then\n    delete from asistencias where reserva_id = v_res.id and clase_id = p_clase_id;\n    update reservas set no_vino_at = now(), credito_vence = null, updated_at = now() where id = v_res.id;\n    return jsonb_build_object(''ok'', true, ''no_vino'', true, ''sin_credito'', true, ''codigo'', v_res.codigo, ''nombre'', v_res.nombre,\n      ''entraron'', (select count(*)::int from asistencias where clase_id = p_clase_id),\n      ''mensaje'', ''Anotado. No había pagado, así que no le queda clase guardada.'');\n  end if;\n\n  -- No vino: si alguien');
  assert n <> d, 'novino'; execute n;
  d := pg_get_functiondef('public.admin_reprogramar'::regproc);
  n := replace(d, E'  if v_res.reprogramada_a is not null then', E'  if reserva_por_cobrar(v_res) then\n    return jsonb_build_object(''ok'', false, ''error'', ''SIN_PAGO'', ''mensaje'', ''Esa reserva nunca se pagó: no hay clase que mover.'');\n  end if;\n  if v_res.reprogramada_a is not null then');
  assert n <> d, 'reprog'; execute n;
end $mig$;
