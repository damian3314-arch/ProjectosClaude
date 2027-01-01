-- 0234 · Ajuste de la tarifa del cobro automático (Damián, 12 dic 2026): sin tanto aviso, estilo gimnasio de cadena.
--  · La tarifa especial de $125.000 por 3 cobros es solo para quien compra hasta el 31 de diciembre de 2026 y activa el cobro automático.
--    Pasado el 31, el cobro automático cobra el valor vigente (sin permanencia). Después de los 3 cobros, sigue solo al valor vigente.
--  · La permanencia es obligatoria: la persona debe pagar sus 3 cobros. Para dejar de cobrarle, la persona lo solicita (escribe a Tumbao):
--    se marca cancelacion_solicitada_at y el cobro se detiene recién cuando completa los 3 cobros.
--  · Tumbao no le manda avisos de renovación ni de cancelación: el cobro sigue solo hasta que la persona pida cancelar.
-- Aplicada en vivo. Solo el servicio puede llamarlas.
alter table public.wompi_suscripciones add column if not exists cancelacion_solicitada_at timestamptz;

do $$
declare d text; n text;
begin
  -- wompi_iniciar: la tarifa especial solo hasta el 31 de diciembre de 2026
  select pg_get_functiondef('public.wompi_iniciar(uuid, text)'::regprocedure) into d;
  n := replace(d, E'  if p_tipo = ''primero'' then\n    v_valor :=',
                  E'  if p_tipo = ''primero'' and (now() at time zone ''America/Bogota'')::date <= date ''2026-12-31'' then\n    v_valor :=');
  assert n <> d, 'wompi_iniciar no se pudo parchar';
  execute n;

  -- wompi_evento: la permanencia solo existe si se compró con la tarifa especial (hasta el 31 de diciembre)
  select pg_get_functiondef('public.wompi_evento(text, text, text, text, text, integer, text, jsonb)'::regprocedure) into d;
  n := replace(d, E'permanencia_hasta = (now() at time zone ''America/Bogota'')::date + v_ciclo\n               + 30 * (coalesce(nullif((select valor from ajustes where clave = ''wompi_permanencia_meses''), '''')::int, 3) - 1),',
                  E'permanencia_hasta = case when (now() at time zone ''America/Bogota'')::date <= date ''2026-12-31''\n               then (now() at time zone ''America/Bogota'')::date + v_ciclo\n                    + 30 * (coalesce(nullif((select valor from ajustes where clave = ''wompi_permanencia_meses''), '''')::int, 3) - 1)\n               else null end,');
  assert n <> d, 'wompi_evento no se pudo parchar';
  execute n;

  -- wompi_cobro_recurrente: tarifa especial solo con permanencia; una cancelación solicitada se cumple al completar los 3 cobros
  select pg_get_functiondef('public.wompi_cobro_recurrente(uuid)'::regprocedure) into d;
  n := replace(d, E'  if v_pagados < v_min then v_valor := v_tarifa; end if;',
                  E'  if v_s.cancelacion_solicitada_at is not null and (v_s.permanencia_hasta is null or v_pagados >= v_min) then\n    update wompi_suscripciones set estado = ''cancelada'', actualizado_at = now() where id = v_s.id;\n    return jsonb_build_object(''ok'', false, ''error'', ''CANCELADA'');\n  end if;\n  if v_s.permanencia_hasta is not null and v_pagados < v_min then v_valor := v_tarifa; end if;');
  n := replace(n, '''permanencia'', v_pagados < v_min);', '''permanencia'', v_s.permanencia_hasta is not null and v_pagados < v_min);');
  assert n <> d, 'wompi_cobro_recurrente no se pudo parchar';
  execute n;
end $$;

-- Marca que la persona pidió cancelar (por celular). Si ya completó la permanencia (o no la tenía), el próximo cobro no se hace.
create or replace function public.wompi_solicitar_cancelacion(p_celular text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_tel text := right(regexp_replace(coalesce(p_celular, ''), '\D', '', 'g'), 10); v_s wompi_suscripciones; v_pagados int; v_min int;
begin
  select * into v_s from wompi_suscripciones
   where right(regexp_replace(celular, '\D', '', 'g'), 10) = v_tel and estado = 'activa' order by creado_at desc limit 1 for update;
  if not found then return jsonb_build_object('ok', false, 'error', 'SIN_SUSCRIPCION'); end if;
  select coalesce(nullif((select valor from ajustes where clave = 'wompi_permanencia_meses'), '')::int, 3) into v_min;
  select count(*) into v_pagados from wompi_cobros where suscripcion_id = v_s.id and estado = 'aprobado';
  update wompi_suscripciones set cancelacion_solicitada_at = coalesce(cancelacion_solicitada_at, now()), actualizado_at = now() where id = v_s.id;
  return jsonb_build_object('ok', true, 'suscripcion_id', v_s.id, 'nombre', v_s.nombre, 'cobros_pagados', v_pagados,
    'permanencia_pendiente', greatest(case when v_s.permanencia_hasta is null then 0 else v_min - v_pagados end, 0), 'proximo_cobro', v_s.proximo_cobro);
end;
$function$;
revoke all on function public.wompi_solicitar_cancelacion(text) from public, anon, authenticated;
grant execute on function public.wompi_solicitar_cancelacion(text) to service_role;
