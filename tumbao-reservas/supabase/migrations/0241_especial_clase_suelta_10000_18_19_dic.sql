-- 0241 · Especial de fin de año (pedido por Damián, 18 dic 2026): clase suelta a $10.000 el viernes 18 (7:00 am, 6:00 pm, 7:00 pm)
-- y el sábado 19 de diciembre (8:00 am, 9:00 am). Solo cambia el precio de ESAS clases; el resto sigue en $15.000.
--  · La página cobra clases.precio_cop, y el cuadre (valor_reserva) lee lo mismo: así lo que entra por la página y lo que se anota en caja coincide.
--  · Las reservas que YA estaban pagadas a $15.000 se congelan con valor_especial = 15000, para que el cuadre cuente lo que de verdad pagaron
--    (si no, pasarían a valer $10.000 y el cuadre diría que sobra plata en el banco).
-- Reversible: volver clases.precio_cop a 15000 de esas cinco clases. No toca precios oficiales ni mensualidad.
do $$
declare n int; m int;
begin
  -- 1) congelar lo ya pagado a $15.000 (antes de bajar el precio)
  update reservas r set valor_especial = 15000,
         valor_especial_motivo = coalesce(valor_especial_motivo, 'Reservó y pagó $15.000 antes del especial de $10.000 (18 y 19 dic 2026)')
    from clases c
   where c.id = r.clase_id and r.tipo = 'suelta' and r.estado not in ('rechazada','expirada') and r.valor_especial is null
     and (c.fecha_hora at time zone 'America/Bogota')::date in ('2026-12-18','2026-12-19')
     and c.precio_cop = 15000;
  get diagnostics n = row_count;
  assert n = 7, 'se esperaban 7 reservas ya hechas, hay ' || n;
  -- 2) el especial
  update clases set precio_cop = 10000
   where (fecha_hora at time zone 'America/Bogota')::date in ('2026-12-18','2026-12-19') and precio_cop = 15000;
  get diagnostics m = row_count;
  assert m = 5, 'se esperaban 5 clases, hay ' || m;
  -- control: nada de lo ya reservado cambió de valor
  assert (select count(*) from reservas r join clases c on c.id = r.clase_id
           where (c.fecha_hora at time zone 'America/Bogota')::date in ('2026-12-18','2026-12-19')
             and r.tipo = 'suelta' and r.estado not in ('rechazada','expirada') and valor_reserva(r.id) <> 15000) = 0, 'una reserva vieja cambió de valor';
end $$;
