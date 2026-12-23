-- 0260 · 23 dic 2026 (Damián, CRÍTICO): «no puede seguir pasando que los clientes digan que envían plata y la plata no esté en la cuenta».
-- 1) pagos_sin_confirmar_avisar(): una solicitud de mensualidad con pago reportado (pagada/atendida) sin depósito enlazado y con más de 24 h
--    recibe UNA vez la plantilla UTILITY `pago_sin_confirmar` («envía el comprobante al WhatsApp de recepción 301 783 3550»). Solo se encola si Meta
--    ya aprobó la plantilla. Clave única por solicitud: nunca se repite.
-- 2) ingresos_sin_deposito_escalar(): cada día revisa los ingresos por transferencia anotados a mano en caja que siguen sin depósito
--    (`verificacion = 'pendiente'`, ≥ 1 día). Le insiste a RECEPCIÓN todos los días con la lista y qué hacer; con ≥ 3 días se lo dice a Damián
--    (descargar el extracto del banco). Cuando aparece el depósito, el verificador automático los saca de la lista.
create or replace function public.pagos_sin_confirmar_avisar(p_enviar boolean default true)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare r record; v_tel text; v_n int := 0; v_lista jsonb := '[]'::jsonb;
        v_aprob boolean := ('pago_sin_confirmar' = any (string_to_array(coalesce((select valor from ajustes where clave = 'wa_plantillas_aprobadas'), ''), ',')));
begin
  perform ingresos_verificar_auto();
  for r in
    select s.id, s.nombre, s.celular, s.valor_cop, s.pagado_en
      from mensualidad_solicitudes s
     where s.estado in ('pagada', 'atendida') and s.pago_id is null and s.pagado_en is not null
       and s.pagado_en < now() - interval '24 hours' and s.pagado_en > now() - interval '45 days'
       and s.nombre !~* 'vista previa'
       and not exists (select 1 from wompi_suscripciones w where w.solicitud_id = s.id)
       and not exists (select 1 from wa_bajas b where right(b.telefono, 10) = right(regexp_replace(coalesce(s.celular, ''), '\D', '', 'g'), 10))
     order by s.pagado_en loop
    v_tel := right(regexp_replace(coalesce(r.celular, ''), '\D', '', 'g'), 10);
    if v_tel !~ '^3[0-9]{9}$' or wa_es_dueno(v_tel) then continue; end if;
    v_lista := v_lista || jsonb_build_object('nombre', r.nombre, 'tel', v_tel, 'valor', r.valor_cop, 'pagado', (r.pagado_en at time zone 'America/Bogota')::date);
    if p_enviar and v_aprob then
      insert into wa_avisos (clave, tipo, telefono, plantilla, variables, vence_at)
      values ('pago_sin_confirmar:' || r.id, 'pago_sin_confirmar', v_tel, 'pago_sin_confirmar',
              jsonb_build_array(coalesce(nullif(initcap(split_part(btrim(coalesce(r.nombre, '')), ' ', 1)), ''), 'amiga'),
                                '$' || replace(to_char(r.valor_cop, 'FM999,999,999'), ',', '.'),
                                wa_fecha_texto((r.pagado_en at time zone 'America/Bogota')::date)),
              now() + interval '48 hours')
      on conflict (clave) do nothing;
      get diagnostics v_n = row_count;
    end if;
  end loop;
  return jsonb_build_object('ok', true, 'plantilla_aprobada', v_aprob, 'enviar', p_enviar, 'personas', v_lista);
end $$;
revoke all on function public.pagos_sin_confirmar_avisar(boolean) from public, anon, authenticated;

create or replace function public.ingresos_sin_deposito_escalar(p_enviar boolean default true)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare v_hoy date := (now() at time zone 'America/Bogota')::date; r record; v_txt text := ''; v_n int := 0; v_total bigint := 0; v_max int := 0;
begin
  perform ingresos_verificar_auto();
  for r in select c.dia, c.concepto, c.valor_cop, coalesce(nullif(c.comprobante, ''), nullif(c.nota, ''), 'sin comprobante') comp, (v_hoy - c.dia) dias
             from caja_movimientos c
            where c.sentido = 'ingreso' and c.medio = 'transferencia' and not c.anulado and c.pago_id is null
              and c.verificacion = 'pendiente' and c.dia < v_hoy
            order by c.dia, c.created_at loop
    v_n := v_n + 1; v_total := v_total + r.valor_cop; v_max := greatest(v_max, r.dias);
    v_txt := v_txt || '• $' || replace(to_char(r.valor_cop, 'FM999,999,999'), ',', '.') || ' · ' || replace(r.concepto, '_', ' ') || ' · ' || to_char(r.dia, 'DD/MM')
          || ' · ' || left(r.comp, 28) || ' · hace ' || r.dias || ' d' || E'\n';
  end loop;
  if v_n = 0 then return jsonb_build_object('ok', true, 'pendientes', 0); end if;
  if p_enviar then
    perform nota_recepcion('⚠️ Plata anotada que NO aparece en el banco (' || v_n || ')',
      'Estos ingresos por transferencia siguen sin aparecer en la cuenta ($' || replace(to_char(v_total, 'FM999,999,999'), ',', '.') || '):' || E'\n' || v_txt ||
      E'\nHoy: pídele a cada persona que envíe el comprobante a este WhatsApp y confírmalo con Damián. Si pasaron 1 o 2 días puede ser demora del banco; pasado eso hay que aclararlo sí o sí. No se cierra hasta que aparezca el depósito o se anule el ingreso.',
      'sin-deposito:' || v_hoy);
    if v_max >= 3 then
      perform nota_asistente('🚨 Ingresos sin depósito en el banco: ' || v_n || ' por $' || replace(to_char(v_total, 'FM999,999,999'), ',', '.'),
        'Llevan 3 días o más sin aparecer en la cuenta:' || E'\n' || v_txt ||
        E'\nDescarga el extracto de Bancolombia de estos días y me lo mandas para conciliarlo. Recepción ya está avisada cada día.',
        'sin-deposito-damian:' || v_hoy);
    end if;
  end if;
  return jsonb_build_object('ok', true, 'pendientes', v_n, 'total_cop', v_total, 'dias_max', v_max, 'enviar', p_enviar, 'lista', v_txt);
end $$;
revoke all on function public.ingresos_sin_deposito_escalar(boolean) from public, anon, authenticated;

-- todos los días 9:20 am Bogotá (14:20 UTC): primero a los clientes con pago reportado, después la insistencia a recepción y a Damián
select cron.schedule('tumbao-pagos-sin-confirmar', '20 14 * * *', $c$select public.pagos_sin_confirmar_avisar(true); select public.ingresos_sin_deposito_escalar(true);$c$);
