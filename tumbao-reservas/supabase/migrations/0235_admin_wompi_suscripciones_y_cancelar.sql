-- 0235 · Panel de admin: ver las suscripciones con cobro automático (Wompi) y solicitar su cancelación (Damián, 12 dic 2026).
-- La cancelación respeta la permanencia: si la suscripción tiene permanencia y aún no completa sus 3 cobros, el cobro sigue hasta
-- completarlos; si no, el próximo cobro ya no se hace (ver wompi_cobro_recurrente, 0234). Queda auditada. Solo las llama el Worker.
create or replace function public.admin_wompi_suscripciones(p_token text)
returns jsonb
language plpgsql
stable security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
begin
  if verificar_token_admin(p_token) is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  return jsonb_build_object('ok', true, 'permanencia_meses', coalesce(nullif((select valor from ajustes where clave = 'wompi_permanencia_meses'), '')::int, 3),
    'suscripciones', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', s.id, 'nombre', s.nombre, 'celular', s.celular, 'hora', to_char(s.hora, 'HH24:MI'), 'estado', s.estado,
               'proximo_cobro', s.proximo_cobro, 'permanencia_hasta', s.permanencia_hasta, 'intentos', s.intentos,
               'cancelacion_solicitada_at', s.cancelacion_solicitada_at, 'creada', s.creado_at,
               'cobros_pagados', (select count(*) from wompi_cobros c where c.suscripcion_id = s.id and c.estado = 'aprobado'))
             order by (s.estado = 'activa') desc, s.proximo_cobro nulls last)
        from wompi_suscripciones s where s.creado_at > now() - interval '2 years'), '[]'::jsonb));
end;
$function$;

create or replace function public.admin_wompi_cancelar(p_token text, p_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_admin uuid; v_s wompi_suscripciones; v_pagados int; v_min int; v_pendientes int;
begin
  v_admin := verificar_token_admin(p_token);
  if v_admin is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  select * into v_s from wompi_suscripciones where id = p_id for update;
  if not found then return jsonb_build_object('ok', false, 'error', 'NO_EXISTE'); end if;
  if v_s.estado not in ('activa', 'pausada', 'fallida') then
    return jsonb_build_object('ok', false, 'error', 'YA_CANCELADA', 'mensaje', 'Esa suscripción ya no está activa.');
  end if;
  select coalesce(nullif((select valor from ajustes where clave = 'wompi_permanencia_meses'), '')::int, 3) into v_min;
  select count(*) into v_pagados from wompi_cobros where suscripcion_id = v_s.id and estado = 'aprobado';
  v_pendientes := case when v_s.permanencia_hasta is null then 0 else greatest(v_min - v_pagados, 0) end;
  if v_pendientes = 0 then
    update wompi_suscripciones set cancelacion_solicitada_at = coalesce(cancelacion_solicitada_at, now()), estado = 'cancelada',
           ultimo_error = coalesce(ultimo_error, 'Cancelada por solicitud de la persona'), actualizado_at = now() where id = v_s.id;
  else
    update wompi_suscripciones set cancelacion_solicitada_at = coalesce(cancelacion_solicitada_at, now()), actualizado_at = now() where id = v_s.id;
  end if;
  perform auditar(v_admin, 'wompi_cancelar', v_s.id::text, null, v_s.nombre, null,
                  case when v_pendientes = 0 then 'Cancelación del cobro automático: efectiva ya' else 'Cancelación solicitada: faltan ' || v_pendientes || ' cobros de la permanencia' end,
                  jsonb_build_object('cobros_pagados', v_pagados, 'pendientes', v_pendientes));
  return jsonb_build_object('ok', true, 'nombre', v_s.nombre, 'efectiva_ya', v_pendientes = 0, 'cobros_pendientes', v_pendientes,
    'mensaje', case when v_pendientes = 0 then 'Listo: no se le cobrará más.'
                    else 'Quedó solicitada. Debe completar su permanencia: faltan ' || v_pendientes || ' cobro(s), y después no se le cobra más.' end);
end;
$function$;

revoke all on function public.admin_wompi_suscripciones(text) from public, anon, authenticated;
revoke all on function public.admin_wompi_cancelar(text, uuid) from public, anon, authenticated;
grant execute on function public.admin_wompi_suscripciones(text) to service_role;
grant execute on function public.admin_wompi_cancelar(text, uuid) to service_role;
