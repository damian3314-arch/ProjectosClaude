-- 0269 · 27 dic 2026 (Damián): del 28 al 30 de diciembre TODOS reservan. 20 cupos para mensualidad y 20 para suelta/tiquetera.
-- Es el mismo reparto del sábado (cupo_miembros / cupo_sueltas), pero entre semana. Una reserva de mensualidad por persona y día.
do $mig$
declare d text; n text; v int;
begin
  -- techo de la sala: 40 solo esos tres días
  d := pg_get_functiondef('public.techo_clase'::regproc);
  n := regexp_replace(d, 'begin\s+begin v := ', E'begin\n  if b::date between date ''2026-12-28'' and date ''2026-12-30'' then return 40; end if;\n  begin v := ');
  assert n <> d, 'techo_clase'; execute n;

  -- en una clase partida la mensualidad ocupa puesto cuando reserva, no por tener el plan
  d := pg_get_functiondef('public.recalcular_cupos()'::regprocedure);
  n := regexp_replace(d, 'm\.hora=\(c\.fecha_hora at time zone ''America/Bogota''\)::time\s+or \(c\.fecha_hora in \([^)]*\)\s+and m\.hora in \([^)]*\)\)',
                      'c.cupo_miembros is null and m.hora=(c.fecha_hora at time zone ''America/Bogota'')::time');
  assert n <> d, 'recalcular_cupos'; execute n;

  d := pg_get_functiondef('public.tomar_cupo'::regproc);
  n := replace(d, 'v_es_sabado := extract(dow from v_fecha)::int = 6;',
                  'v_es_sabado := extract(dow from v_fecha)::int = 6 or v_clase.cupo_miembros is not null;');
  assert n <> d, 'tomar_cupo sabado'; d := n;
  n := replace(d, 'where v_fecha between m.inicio and m.fin
',             'where v_fecha between m.inicio and m.fin
             + case when v_clase.cupo_miembros is not null and extract(dow from v_fecha)::int <> 6
                    then coalesce(nullif((select valor from ajustes where clave = ''mensualidad_gracia_dias''), '''')::int, 2) else 0 end
');
  assert n <> d, 'tomar_cupo gracia'; d := n;
  n := replace(d, '    if not v_es_sabado and not v_manual then
', '    -- 0269: entre semana y con la clase partida, una reserva de mensualidad por persona y dia.
    if v_clase.cupo_miembros is not null and extract(dow from v_fecha)::int <> 6 then
      select r.* into v_reserva from reservas r join clases c on c.id = r.clase_id
       where r.tipo in (''miembro''::tipo_reserva, ''cambio''::tipo_reserva) and r.estado not in (''rechazada'', ''expirada'')
         and right(solo_digitos(r.telefono), 10) = right(v_tel, 10)
         and (c.fecha_hora at time zone ''America/Bogota'')::date = v_fecha
       order by (r.clase_id = p_clase_id) desc, r.created_at limit 1;
      if found and v_reserva.clase_id = p_clase_id then
        return jsonb_build_object(''ok'', true, ''tipo'', ''miembro'', ''requiere_pago'', false,
          ''reserva_id'', v_reserva.id, ''codigo'', v_reserva.codigo, ''nombre'', v_reserva.nombre,
          ''telefono'', v_reserva.telefono, ''estado'', v_reserva.estado, ''expira_en'', v_reserva.expira_en,
          ''clase'', v_clase.nombre, ''profesor'', v_clase.profesor, ''fecha_hora'', v_clase.fecha_hora,
          ''lugar'', v_clase.lugar, ''precio_cop'', v_clase.precio_cop,
          ''cupos_restantes'', greatest(v_clase.cupo_total - v_clase.cupo_tomado, 0), ''tiquetera_saldo'', null, ''repetida'', true);
      elsif found then
        return jsonb_build_object(''ok'', false, ''error'', ''CAMBIO_YA_PEDIDO'',
          ''mensaje'', ''Ya tienes tu cupo reservado para ese día en la otra clase. Si necesitas cambiarlo, escríbenos por WhatsApp.'');
      end if;
    end if;

    if not v_es_sabado and not v_manual then
');
  assert n <> d, 'tomar_cupo repetida'; execute n;

  -- la tiquetera juega en el cupo de suelta: la página y el panel también la cuentan
  d := pg_get_functiondef('public.clases_para'::regproc);
  n := replace(d, 'where r.tipo = (case when p_tipo = ''miembro'' then ''miembro'' else ''suelta'' end)::tipo_reserva',
                  'where r.tipo = any(case when p_tipo = ''miembro'' then array[''miembro''] else array[''suelta'', ''tiquetera''] end::tipo_reserva[])');
  assert n <> d, 'clases_para'; execute n;
  d := pg_get_functiondef('public.admin_tablero'::regproc);
  n := regexp_replace(d, 'r\.tipo = ''suelta''(\s+and r\.estado not in \(''rechazada'',''expirada''\)\)::int as de_sueltas)', 'r.tipo in (''suelta'', ''tiquetera'')\1');
  assert n <> d, 'admin_tablero'; execute n;

  -- quienes ya se habían cambiado a una de estas clases ocupan cupo de mensualidad
  update clases c set cupo_tomado = cupo_tomado + x.k
    from (select clase_id, count(*) k from reservas where tipo = 'cambio' and estado not in ('rechazada', 'expirada') group by 1) x
   where x.clase_id = c.id and c.activa and (c.fecha_hora at time zone 'America/Bogota')::date between date '2026-12-28' and date '2026-12-30';
  update reservas r set tipo = 'miembro', clase_origen_id = null, origen_liberado = false
    from clases c where c.id = r.clase_id and r.tipo = 'cambio' and r.estado not in ('rechazada', 'expirada')
     and c.activa and (c.fecha_hora at time zone 'America/Bogota')::date between date '2026-12-28' and date '2026-12-30';
  get diagnostics v = row_count; assert v between 4 and 8, 'cambios: ' || v;

  update clases set aforo = 40, cupo_miembros = 20, cupo_sueltas = 20, cupo_manual = 40, cupo_total = 40
   where activa and (fecha_hora at time zone 'America/Bogota')::date between date '2026-12-28' and date '2026-12-30';
  get diagnostics v = row_count; assert v = 6, 'clases: ' || v;
  perform recalcular_cupos();
  assert (select bool_and(cupo_total = 40 and aforo = 40 and activos_plan = 0) from clases
           where activa and (fecha_hora at time zone 'America/Bogota')::date between date '2026-12-28' and date '2026-12-30'), 'no quedaron en 40';
end $mig$;
