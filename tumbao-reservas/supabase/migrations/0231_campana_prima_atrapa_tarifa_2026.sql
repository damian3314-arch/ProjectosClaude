-- 0231 · Campaña de prima «Atrapa la tarifa 2026» (12 dic, Damián: «la gente no está renovando ni comprando; hay que asegurar diciembre; debe salir desde mañana»).
--  · ajustes.campanas_calendario: sábado 12 dic «prima-tarifa-2026» (plantilla prima_tarifa_2026 con imagen; respaldo prima_45_dias si Meta aún no
--    la aprobó) a toda la base conocida (sin bajas, dueños ni números con error 131050); el 29 dic, ultimos_dias_tarifa_2026 (respaldo ultimos_dias_45)
--    a quien siga sin plan. Se retira gracias-2027 del 12 dic (daba 0 candidatos) y prima-45 del 16 dic (la reemplaza la del 12).
--  · Aditiva y reversible: solo cambia un ajuste.
do $$
declare v_cal jsonb; v_nuevo jsonb;
begin
  select valor::jsonb into v_cal from ajustes where clave = 'campanas_calendario';
  assert v_cal is not null, 'sin calendario';
  select coalesce(jsonb_agg(e order by e->>'fecha'), '[]'::jsonb) into v_nuevo
    from (
      select e from jsonb_array_elements(v_cal) e
       where e->>'clave' not in ('gracias-2027', 'prima-45', 'ultimos-dias-45', 'prima-tarifa-2026', 'ultimos-dias-tarifa-2026')
      union all select jsonb_build_object('fecha','2026-12-12','clave','prima-tarifa-2026','plantilla','prima_tarifa_2026','respaldo','prima_45_dias','publico','toda_la_base')
      union all select jsonb_build_object('fecha','2026-12-29','clave','ultimos-dias-tarifa-2026','plantilla','ultimos_dias_tarifa_2026','respaldo','ultimos_dias_45','publico','sin_plan')
    ) x(e);
  update ajustes set valor = v_nuevo::text where clave = 'campanas_calendario';
  assert (select count(*) from jsonb_array_elements((select valor::jsonb from ajustes where clave='campanas_calendario')) e where e->>'clave' in ('prima-tarifa-2026','ultimos-dias-tarifa-2026')) = 2, 'calendario no quedó';
end $$;
