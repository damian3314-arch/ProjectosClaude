-- 0277 · 28 dic 2026 (Damián): una mensualidad o tiquetera pagada en la página no se puede anotar otra vez a mano, un comprobante
-- anulado por duplicado tampoco, y la verificación automática no usa el depósito de otra persona.
do $mig$
declare d text; n text;
begin
  -- un comprobante ya anulado por duplicado tampoco se vuelve a anotar, ni la plata que ya entró por la página
  d := pg_get_functiondef('public.caja_registrar'::regproc);
  n := replace(d, 'from caja_movimientos where not anulado and sentido = ''ingreso'' and (nota ilike',
                  'from caja_movimientos where (not anulado or anulado_motivo ilike ''DUPLICADO%'') and sentido = ''ingreso'' and (nota ilike');
  assert n <> d, 'repetido'; d := n;
  n := replace(d, E'  if p_pago_id is not null then\n    if p_sentido <> ''ingreso''',
E'  -- 28 dic 2026: lo que se pagó en la página ya quedó contado solo; anotarlo a mano lo duplica.\n  if p_sentido = ''ingreso'' and p_medio = ''transferencia'' and p_pago_id is null and p_concepto in (''mensualidad'', ''media_mensualidad'', ''tiquetera'') then\n    declare v_cel text := (regexp_match(regexp_replace(coalesce(p_nota, ''''), ''[ .-]'', '''', ''g''), ''(3[0-9]{9})''))[1]; v_web record;\n    begin\n      if v_cel is not null then\n        select z.nombre, z.cuando into v_web from (\n          select s.nombre, s.pagado_en as cuando from mensualidad_solicitudes s\n           where s.pago_id is not null and s.valor_cop = p_valor and s.pagado_en > now() - interval ''10 days''\n             and right(regexp_replace(s.celular, ''\\D'', '''', ''g''), 10) = v_cel\n          union all\n          select t.nombre, t.pagado_en from tiqueteras t\n           where t.pago_id is not null and t.precio_cop = p_valor and t.pagado_en > now() - interval ''10 days''\n             and right(regexp_replace(t.telefono, ''\\D'', '''', ''g''), 10) = v_cel) z limit 1;\n        if found then\n          return jsonb_build_object(''ok'', false, ''error'', ''YA_PAGO_EN_LA_PAGINA'',\n            ''mensaje'', v_web.nombre || '' ya pagó en la página el '' || to_char(v_web.cuando at time zone ''America/Bogota'', ''DD/MM'') || '' y ese ingreso ya está contado. No lo anotes otra vez.'');\n        end if;\n      end if;\n    end;\n  end if;\n\n  if p_pago_id is not null then\n    if p_sentido <> ''ingreso''');
  assert n <> d, 'pagina'; execute n;

  -- la verificación automática no le presta a otra persona el depósito de quien ya pagó en la página
  d := pg_get_functiondef('public.ingresos_verificar_auto'::regproc);
  n := replace(d, 'and not exists (select 1 from reservas rs where rs.pago_id = x.id)',
E'and not exists (select 1 from reservas rs where rs.pago_id = x.id)\n       and not exists (select 1 from mensualidad_solicitudes ms where ms.pago_id = x.id)\n       and not exists (select 1 from tiqueteras tq where tq.pago_id = x.id)');
  assert n <> d, 'auto'; execute n;
end $mig$;
