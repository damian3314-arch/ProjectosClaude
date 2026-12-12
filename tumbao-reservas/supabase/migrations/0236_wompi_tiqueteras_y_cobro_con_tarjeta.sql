-- 0236 · Wompi también para TIQUETERAS, y cobro único con tarjeta desde la página (Damián, 12 dic 2026: «que sea sencillo, que el cliente elija cómo pagar y avance»).
--  · wompi_cobros.tiquetera_id: un cobro puede ser de una tiquetera (antes solo de una solicitud de mensualidad).
--  · wompi_iniciar_tiquetera(codigo): abre el cobro de una tiquetera pendiente de pago; el valor sale de la tiquetera, nunca del navegador.
--  · wompi_cobro_info(referencia): lo mínimo que necesita el Worker para cobrar con tarjeta una referencia ya abierta (valor, estado, tipo).
--  · wompi_evento: al aprobarse el cobro de una tiquetera queda confirmada (igual que cuando se cruza un depósito); si ya había expirado,
--    NO se confirma sola y se avisa a recepción para que no se pierda la plata.
-- Aplicada en vivo. Solo el servicio puede llamarlas.
alter table public.wompi_cobros add column if not exists tiquetera_id bigint references public.tiqueteras(id);

create or replace function public.wompi_iniciar_tiquetera(p_codigo text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_t tiqueteras%rowtype; v_ref text;
begin
  select * into v_t from tiqueteras where upper(btrim(codigo)) = upper(btrim(coalesce(p_codigo, '')));
  if not found then return jsonb_build_object('ok', false, 'error', 'NO_EXISTE'); end if;
  if v_t.estado <> 'pendiente_pago' then
    return jsonb_build_object('ok', false, 'error', 'ESTADO_' || upper(v_t.estado), 'mensaje', 'Esta tiquetera no está esperando pago.');
  end if;
  if coalesce(v_t.precio_cop, 0) <= 0 then return jsonb_build_object('ok', false, 'error', 'SIN_VALOR'); end if;
  v_ref := 'tum-' || to_char(now() at time zone 'America/Bogota', 'YYMMDD') || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10);
  insert into wompi_cobros (referencia, tiquetera_id, tipo, valor_cop) values (v_ref, v_t.id, 'unico', v_t.precio_cop);
  return jsonb_build_object('ok', true, 'referencia', v_ref, 'valor_cop', v_t.precio_cop, 'nombre', v_t.nombre, 'celular', v_t.telefono, 'codigo', v_t.codigo);
end;
$function$;

create or replace function public.wompi_cobro_info(p_referencia text)
returns jsonb
language sql
stable security definer
set search_path to 'public', 'pg_temp'
as $function$
  select coalesce((select jsonb_build_object('ok', true, 'valor_cop', c.valor_cop, 'estado', c.estado, 'tipo', c.tipo,
                                             'tiquetera_id', c.tiquetera_id, 'solicitud_id', c.solicitud_id)
                     from wompi_cobros c where c.referencia = p_referencia), jsonb_build_object('ok', false, 'error', 'NO_EXISTE'));
$function$;

do $$
declare d text; n text;
begin
  select pg_get_functiondef('public.wompi_evento(text, text, text, text, text, integer, text, jsonb)'::regprocedure) into d;
  n := replace(d, E'    if v_c.tipo = ''primero'' and v_c.solicitud_id is not null then\n      update mensualidad_solicitudes set valor_cop',
    E'    if v_c.tiquetera_id is not null then\n      update tiqueteras set estado = ''confirmada'', pago_id = coalesce(pago_id, v_pago), pagado_en = coalesce(pagado_en, now()),\n             referencia = coalesce(referencia, p_tx_id)\n       where id = v_c.tiquetera_id and estado = ''pendiente_pago'';\n      get diagnostics n = row_count;\n      if n = 0 then\n        perform nota_recepcion(''⚠️ Pago Wompi de una tiquetera que no estaba esperando pago'',\n          ''Wompi aprobó $'' || v_c.valor_cop || '' (ref '' || p_referencia || '') para la tiquetera '' || coalesce((select codigo from tiqueteras where id = v_c.tiquetera_id), ''?'') ||\n          '' pero ya no estaba pendiente (¿expiró?). Actívala a mano o devuelve el pago desde el panel de Wompi.'', ''wompi-tiq:'' || p_referencia);\n      end if;\n    end if;\n    if v_c.tipo = ''primero'' and v_c.solicitud_id is not null then\n      update mensualidad_solicitudes set valor_cop');
  assert n <> d, 'wompi_evento (tiquetera) no se pudo parchar';
  d := n;
  n := replace(d, '''Cliente Wompi'')', '(select nombre from tiqueteras where id = v_c.tiquetera_id), ''Cliente Wompi'')');
  assert n <> d, 'wompi_evento (nombre) no se pudo parchar';
  execute n;
end $$;

revoke all on function public.wompi_iniciar_tiquetera(text) from public, anon, authenticated;
revoke all on function public.wompi_cobro_info(text) from public, anon, authenticated;
grant execute on function public.wompi_iniciar_tiquetera(text) to service_role;
grant execute on function public.wompi_cobro_info(text) to service_role;
