-- 0233 · Cobro automático con tarifa especial (Damián, 12 dic 2026): quien activa el cobro automático con tarjeta paga $125.000 al mes
-- durante una permanencia mínima de 3 meses (3 cobros), aunque desde el 1 de enero la mensualidad valga $140.000. Pasados los 3 cobros,
-- el cobro pasa al valor vigente de la mensualidad. Quien cancela antes de completar los 3 pierde la tarifa especial (no hay multa).
--  · ajustes.wompi_tarifa_auto_cop (125000) y ajustes.wompi_permanencia_meses (3).
--  · wompi_iniciar: el primer cobro de una suscripción es el MENOR entre el valor de la solicitud y la tarifa especial.
--  · wompi_evento: al aprobarse el primer cobro, la solicitud queda con ese valor (para que cuadre con el pago) y la suscripción guarda
--    permanencia_hasta (fin del tercer ciclo).
--  · wompi_cobro_recurrente: mientras la suscripción lleve menos de 3 cobros aprobados cobra la tarifa especial; después, la vigente.
-- Aplicada en vivo. Conserva grants (create or replace).
insert into ajustes (clave, valor, nota) values
  ('wompi_tarifa_auto_cop', '125000', 'Tarifa mensual especial con cobro automático (tarjeta), durante la permanencia mínima. 0233.'),
  ('wompi_permanencia_meses', '3', 'Cobros mínimos de la permanencia del cobro automático. 0233.')
on conflict (clave) do nothing;

do $$
declare d text; n text;
begin
  -- wompi_iniciar
  select pg_get_functiondef('public.wompi_iniciar(uuid, text)'::regprocedure) into d;
  n := replace(d, 'declare v_s mensualidad_solicitudes; v_ref text;', 'declare v_s mensualidad_solicitudes; v_ref text; v_valor int;');
  n := replace(n, E'  v_ref := ''tum-''', E'  v_valor := v_s.valor_cop;\n  if p_tipo = ''primero'' then\n    v_valor := least(v_s.valor_cop, coalesce(nullif((select valor from ajustes where clave = ''wompi_tarifa_auto_cop''), '''')::int, v_s.valor_cop));\n  end if;\n  v_ref := ''tum-''');
  n := replace(n, 'values (v_ref, v_s.id, p_tipo, v_s.valor_cop);', 'values (v_ref, v_s.id, p_tipo, v_valor);');
  n := replace(n, '''referencia'', v_ref, ''valor_cop'', v_s.valor_cop,', '''referencia'', v_ref, ''valor_cop'', v_valor,');
  assert n <> d and position('v_valor' in n) > 0 and position('v_s.valor_cop, ''nombre''' in n) = 0, 'wompi_iniciar no se pudo parchar';
  execute n;

  -- wompi_evento
  select pg_get_functiondef('public.wompi_evento(text, text, text, text, text, integer, text, jsonb)'::regprocedure) into d;
  n := replace(d, E'    if v_c.tipo in (''unico'', ''primero'') and v_c.solicitud_id is not null then\n      perform mensualidad_reportar_pago',
                  E'    if v_c.tipo = ''primero'' and v_c.solicitud_id is not null then\n      update mensualidad_solicitudes set valor_cop = v_c.valor_cop where id = v_c.solicitud_id;\n    end if;\n    if v_c.tipo in (''unico'', ''primero'') and v_c.solicitud_id is not null then\n      perform mensualidad_reportar_pago');
  assert n <> d, 'wompi_evento (valor) no se pudo parchar';
  d := n;
  n := replace(d, E'set proximo_cobro = (now() at time zone ''America/Bogota'')::date + v_ciclo, intentos = 0, ultimo_error = null,\n             actualizado_at = now()',
                  E'set proximo_cobro = (now() at time zone ''America/Bogota'')::date + v_ciclo, intentos = 0, ultimo_error = null,\n             permanencia_hasta = (now() at time zone ''America/Bogota'')::date + v_ciclo\n               + 30 * (coalesce(nullif((select valor from ajustes where clave = ''wompi_permanencia_meses''), '''')::int, 3) - 1),\n             actualizado_at = now()');
  assert n <> d, 'wompi_evento (permanencia) no se pudo parchar';
  execute n;
end $$;

create or replace function public.wompi_cobro_recurrente(p_suscripcion uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare v_s wompi_suscripciones; v_valor int; v_ref text; v_pagados int; v_min int; v_tarifa int;
begin
  select * into v_s from wompi_suscripciones where id = p_suscripcion for update;
  if not found or v_s.estado <> 'activa' then return jsonb_build_object('ok', false, 'error', 'NO_ACTIVA'); end if;
  select coalesce(nullif((select valor from ajustes where clave = 'mensualidad_valor_cop'), '')::int, 125000) into v_valor;
  select coalesce(nullif((select valor from ajustes where clave = 'wompi_permanencia_meses'), '')::int, 3) into v_min;
  select coalesce(nullif((select valor from ajustes where clave = 'wompi_tarifa_auto_cop'), '')::int, v_valor) into v_tarifa;
  select count(*) into v_pagados from wompi_cobros where suscripcion_id = v_s.id and estado = 'aprobado';
  -- Dentro de la permanencia (menos de 3 cobros aprobados) rige la tarifa especial; después, la mensualidad vigente ese día.
  if v_pagados < v_min then v_valor := v_tarifa; end if;
  v_ref := 'susc-' || substr(replace(v_s.id::text, '-', ''), 1, 8) || '-' || to_char(now() at time zone 'America/Bogota', 'YYMMDD')
        || '-' || (v_s.intentos + 1);
  insert into wompi_cobros (referencia, solicitud_id, suscripcion_id, tipo, valor_cop)
  values (v_ref, v_s.solicitud_id, v_s.id, 'recurrente', v_valor)
  on conflict (referencia) do nothing;
  return jsonb_build_object('ok', true, 'referencia', v_ref, 'valor_cop', v_valor, 'payment_source_id', v_s.payment_source_id,
                            'correo', v_s.correo, 'permanencia', v_pagados < v_min);
end;
$function$;
