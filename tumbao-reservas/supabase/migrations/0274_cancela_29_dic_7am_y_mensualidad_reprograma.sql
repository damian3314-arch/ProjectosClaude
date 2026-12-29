-- 0274 · 28 dic 2026 (Damián): se cancela la clase del martes 29 a las 7:00 am. La mensualidad ya puede mover su reserva en
-- /reprogramar.html cuando la clase tenía cupo repartido, y la lista muestra los cupos de su tipo.
do $mig$
declare d text; n text; v int;
begin
  update clases set activa = false where id = '377fb943-bc1a-4584-b200-20852f92efbd' and activa and fecha_hora = '2026-12-29 07:00-05';
  get diagnostics v = row_count; assert v = 1, 'clase';

  -- la mensualidad tambien puede mover su reserva si la clase tenia cupo repartido y no ha pasado
  d := pg_get_functiondef('public._reprogramar_estado'::regproc);
  n := replace(d, 'when r.tipo not in (''suelta'', ''tiquetera'') then ''ES_MIEMBRO''',
                  'when r.tipo not in (''suelta'', ''tiquetera'') and not (r.tipo = ''miembro'' and c.cupo_miembros is not null and c.fecha_hora > now()) then ''ES_MIEMBRO''');
  assert n <> d, 'estado'; execute n;

  d := pg_get_functiondef('public.reprogramar_propia'::regproc);
  n := replace(d, E'  else\n    v_nueva := tomar_cupo(p_clase_id, v_res.nombre, v_res.telefono, v_res.email, ''reprogramada'', ''suelta'');',
E'  elsif v_res.tipo = ''miembro'' then\n    if not exists (select 1 from clases c where c.id = p_clase_id and c.cupo_miembros is not null) then\n      return jsonb_build_object(''ok'', false, ''error'', ''CLASE_NO_DISPONIBLE'', ''mensaje'', ''Esa clase no necesita reserva con tu mensualidad. Escoge otra de la lista.'');\n    end if;\n    v_nueva := tomar_cupo(p_clase_id, v_res.nombre, v_res.telefono, v_res.email, ''reprogramada'', ''miembro'');\n    if (v_nueva->>''ok'')::boolean is not true then\n      return jsonb_build_object(''ok'', false, ''error'', coalesce(v_nueva->>''error'', ''SIN_CUPO''),\n        ''mensaje'', case when v_nueva->>''error'' = ''SIN_CUPO'' then ''Se llenó esa clase mientras escogías. Escoge otra de la lista.'' else coalesce(v_nueva->>''mensaje'', ''No pudimos mover tu reserva. Escríbenos por WhatsApp.'') end);\n    end if;\n    if coalesce((v_nueva->>''repetida'')::boolean, false) then\n      return jsonb_build_object(''ok'', false, ''error'', ''YA_RESERVADA'', ''mensaje'', ''Ya tienes reserva en esa clase. Escoge otra de la lista.'');\n    end if;\n  else\n    v_nueva := tomar_cupo(p_clase_id, v_res.nombre, v_res.telefono, v_res.email, ''reprogramada'', ''suelta'');');
  assert n <> d, 'propia'; d := n;
  n := replace(d, E'  if v_antes then\n    if v_res.tipo = ''tiquetera'' then', E'  if v_antes then\n    if v_res.tipo in (''tiquetera'', ''miembro'') then');
  assert n <> d, 'propia estado'; execute n;

  -- los cupos que se muestran son los de su tipo, no el total de la clase
  d := pg_get_functiondef('public.reprogramar_consulta'::regproc);
  n := replace(d, '''libres'', greatest(c.cupo_total - c.cupo_tomado, 0)) order', '''libres'', greatest(p.cupo_total - p.cupo_tomado, 0)) order');
  assert n <> d, 'consulta 1'; d := n;
  n := replace(d, E'    from clases c\n   where c.activa and', E'    from clases c join clases_para(case when e->>''tipo'' = ''miembro'' then ''miembro'' else ''suelta'' end) p on p.id = c.id\n   where (e->>''tipo'' <> ''miembro'' or c.cupo_miembros is not null) and c.activa and');
  assert n <> d, 'consulta 2'; d := n;
  n := replace(d, 'and c.cupo_tomado < c.cupo_total', 'and p.cupo_tomado < p.cupo_total');
  assert n <> d, 'consulta 3'; execute n;
end $mig$;
