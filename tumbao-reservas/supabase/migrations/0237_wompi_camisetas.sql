-- 0237 · Wompi también para la CAMISETA 2027 (Damián, 13 dic 2026: «actívale Wompi a la página de la camiseta»).
--  · wompi_cobros.camiseta_id: un cobro puede ser de un pedido de camiseta.
--  · wompi_iniciar_camiseta(codigo): abre el cobro de un pedido pendiente; el valor sale del pedido (que lo calculó el servidor), nunca del navegador.
--  · wompi_evento: al aprobarse, el pedido queda 'pagada' (igual que cuando cruza un depósito; el disparador de caja la registra una sola vez).
--    Si el pedido ya no estaba esperando pago (expiró, o recepción lo descartó) NO se activa sola y se avisa a recepción para no perder la plata.
-- Requiere 0229_camiseta_2027_preventa_en_linea. Solo el servicio puede llamarlas.
alter table public.wompi_cobros add column if not exists camiseta_id bigint references public.camisetas_pedidos(id);

create or replace function public.wompi_iniciar_camiseta(p_codigo text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_p camisetas_pedidos%rowtype; v_ref text;
begin
  select * into v_p from camisetas_pedidos where upper(btrim(codigo)) = upper(btrim(coalesce(p_codigo, '')));
  if not found then return jsonb_build_object('ok', false, 'error', 'NO_EXISTE'); end if;
  if v_p.estado not in ('pendiente_pago', 'pendiente_validacion') then
    return jsonb_build_object('ok', false, 'error', 'ESTADO_' || upper(v_p.estado), 'mensaje', 'Este pedido no está esperando pago.');
  end if;
  if coalesce(v_p.total_cop, 0) <= 0 then return jsonb_build_object('ok', false, 'error', 'SIN_VALOR'); end if;
  v_ref := 'tum-' || to_char(now() at time zone 'America/Bogota', 'YYMMDD') || '-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 10);
  insert into wompi_cobros (referencia, camiseta_id, tipo, valor_cop) values (v_ref, v_p.id, 'unico', v_p.total_cop);
  return jsonb_build_object('ok', true, 'referencia', v_ref, 'valor_cop', v_p.total_cop, 'nombre', v_p.nombre, 'celular', v_p.telefono, 'codigo', v_p.codigo);
end;
$function$;

do $$
declare d text; n text;
begin
  select pg_get_functiondef('public.wompi_evento(text, text, text, text, text, integer, text, jsonb)'::regprocedure) into d;
  n := replace(d, E'    if v_c.tiquetera_id is not null then',
    E'    if v_c.camiseta_id is not null then\n      update camisetas_pedidos set estado = ''pagada'', pago_id = coalesce(pago_id, v_pago), confirmada_en = coalesce(confirmada_en, now()),\n             pagado_en = coalesce(pagado_en, now()), referencia = coalesce(referencia, p_tx_id)\n       where id = v_c.camiseta_id and estado in (''pendiente_pago'', ''pendiente_validacion'');\n      get diagnostics n = row_count;\n      if n = 0 then\n        perform nota_recepcion(''⚠️ Pago Wompi de una camiseta que no estaba esperando pago'',\n          ''Wompi aprobó $'' || v_c.valor_cop || '' (ref '' || p_referencia || '') para el pedido '' || coalesce((select codigo from camisetas_pedidos where id = v_c.camiseta_id), ''?'') ||\n          '' pero ya no estaba pendiente (¿expiró o se descartó?). Actívalo a mano o devuelve el pago desde el panel de Wompi.'', ''wompi-cam:'' || p_referencia);\n      end if;\n    end if;\n    if v_c.tiquetera_id is not null then');
  assert n <> d, 'wompi_evento (camiseta) no se pudo parchar';
  d := n;
  n := replace(d, '(select nombre from tiqueteras where id = v_c.tiquetera_id), ''Cliente Wompi'')',
                  '(select nombre from tiqueteras where id = v_c.tiquetera_id), (select nombre from camisetas_pedidos where id = v_c.camiseta_id), ''Cliente Wompi'')');
  assert n <> d, 'wompi_evento (nombre) no se pudo parchar';
  execute n;
end $$;

revoke all on function public.wompi_iniciar_camiseta(text) from public, anon, authenticated;
grant execute on function public.wompi_iniciar_camiseta(text) to service_role;
