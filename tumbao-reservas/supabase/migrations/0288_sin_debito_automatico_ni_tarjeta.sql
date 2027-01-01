-- 0288 (Damian, 29 dic 2026): se apaga el débito automático (y la tarifa de 3 meses que traía) y el pago con tarjeta.
-- Quedan solo Bre-B y transferencia a Bancolombia. No había nadie inscrito en el cobro automático. No borra nada.
-- La confirmación de reserva de mensualidad vuelve a ser la normal: reserva_plan_renueva ofrecía el débito.
-- Revertir: ajustes wompi_activo y wompi_recurrente en 'encendido' (y los textos de Timba en ventas.js y asistente.js).
update public.ajustes set valor = 'apagado' where clave in ('wompi_activo', 'wompi_recurrente') and valor <> 'apagado';
do $p$
declare d text; n text;
begin
  d := pg_get_functiondef('public.wa_encolar_reserva()'::regprocedure);
  n := replace(d, 'case when new.tipo = ''miembro''::tipo_reserva',
    'case when new.tipo = ''miembro''::tipo_reserva
                and coalesce((select valor from ajustes where clave = ''wompi_recurrente''), ''apagado'') = ''encendido'' -- 0288: esa plantilla ofrece el débito automático');
  assert n <> d, 'encolar'; execute n;
end $p$;
