-- 0261 · 23 dic 2026 (Damián): además de la plata anotada que no aparece en el banco, hay que tener presente la plata que SÍ entró a la cuenta y nadie ha reclamado
-- (el cliente pudo pagar el 28 de nov y aparecer a su primera clase el 3 de dic). La insistencia diaria a recepción ahora trae las dos listas.
-- Se mira desde el 1 de nov, solo depósitos de $20.000 o más, sin dueño en caja, reservas, tiqueteras ni solicitudes (verificados contra el extracto incluidos).
create or replace function public.ingresos_sin_deposito_escalar(p_enviar boolean default true)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare v_hoy date := (now() at time zone 'America/Bogota')::date; r record; v_txt text := ''; v_n int := 0; v_total bigint := 0; v_max int := 0;
        v_sr text := ''; v_nsr int := 0; v_totsr bigint := 0;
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
  for r in select p.remitente, p.valor_cop, (p.fecha_pago at time zone 'America/Bogota')::date f from pagos p
            where p.fusionado_en is null and coalesce(p.banco, '') <> 'wompi' and p.valor_cop >= 20000 and p.fecha_pago >= '2026-11-01' and p.consumido is not true
              and not exists (select 1 from caja_movimientos c where not c.anulado and (c.pago_id = p.id or c.verificado_pago_id = p.id))
              and not exists (select 1 from reservas x where x.pago_id = p.id) and not exists (select 1 from tiqueteras t where t.pago_id = p.id)
              and not exists (select 1 from mensualidad_solicitudes s where s.pago_id = p.id)
            order by p.fecha_pago loop
    v_nsr := v_nsr + 1; v_totsr := v_totsr + r.valor_cop;
    v_sr := v_sr || '• $' || replace(to_char(r.valor_cop, 'FM999,999,999'), ',', '.') || ' · ' || coalesce(left(r.remitente, 30), 'sin nombre') || ' · ' || to_char(r.f, 'DD/MM') || E'\n';
  end loop;
  if v_n = 0 and v_nsr = 0 then return jsonb_build_object('ok', true, 'pendientes', 0, 'sin_reclamar', 0); end if;
  if p_enviar then
    perform nota_recepcion('⚠️ Plata anotada sin depósito: ' || v_n || ' · Depósitos sin reclamar: ' || v_nsr,
      case when v_n > 0 then '1) Anotada en caja y NO aparece en el banco ($' || replace(to_char(v_total, 'FM999,999,999'), ',', '.') || '):' || E'\n' || v_txt ||
        E'Pídele a cada persona el comprobante a este WhatsApp y confírmalo con Damián. Si pasaron 1 o 2 días puede ser demora del banco; pasado eso hay que aclararlo.' || E'\n\n' else '' end ||
      case when v_nsr > 0 then '2) Entró al banco y NADIE lo ha reclamado ($' || replace(to_char(v_totsr, 'FM999,999,999'), ',', '.') || '):' || E'\n' || v_sr ||
        E'Si alguien paga y aparece a su primera clase días después, ahí está su plata: regístrala con ese depósito en Caja.' else '' end,
      'sin-deposito:' || v_hoy);
    if v_max >= 3 then
      perform nota_asistente('🚨 Ingresos sin depósito en el banco: ' || v_n || ' por $' || replace(to_char(v_total, 'FM999,999,999'), ',', '.'),
        'Llevan 3 días o más sin aparecer en la cuenta:' || E'\n' || v_txt ||
        E'\nDescarga el extracto de Bancolombia (incluye noviembre) y me lo mandas para conciliarlo. Recepción ya está avisada cada día.',
        'sin-deposito-damian:' || v_hoy);
    end if;
  end if;
  return jsonb_build_object('ok', true, 'pendientes', v_n, 'total_cop', v_total, 'sin_reclamar', v_nsr, 'sin_reclamar_cop', v_totsr, 'dias_max', v_max, 'enviar', p_enviar, 'sin_reclamar_lista', v_sr);
end $$;
revoke all on function public.ingresos_sin_deposito_escalar(boolean) from public, anon, authenticated;
