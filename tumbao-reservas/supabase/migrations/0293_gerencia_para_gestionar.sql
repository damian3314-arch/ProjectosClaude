-- 0293 (1 ene 2027, Damián: «que esta página sea una herramienta real para gestionar Tumbao»).
-- Gerencia deja de ser solo informe:
--   · el ritmo se mide en DÍAS DE CLASE, no de calendario (con el receso de enero salía «muy atrás» sin haber abierto);
--   · ruta a la meta: cuántas mensualidades, clases sueltas y tiqueteras van y cuántas faltan (ajuste `ruta_meta`);
--   · próximas clases con sus puestos, plata por confirmar contra el banco, y renovación de los últimos 30 días;
--   · a quien vence se le ve si Timba ya le avisó y si lo leyó; y se ven todas las acciones, no solo tres.
-- Solo lectura: no escribe a nadie ni mueve datos. Revertir: volver a correr admin_gerencia de 0256.
insert into ajustes (clave, valor, nota)
values ('ruta_meta', '{"mensualidades":70,"sueltas":300,"tiqueteras":22}',
        'Cuánto hay que vender al mes de cada cosa para llegar a la meta (presentación 2027). La lee Gerencia. 0293.')
on conflict (clave) do nothing;

create or replace function public.gerencia_extra()
returns jsonb language plpgsql stable security definer
set search_path to 'public', 'pg_temp' as $f$
declare
  v_hoy date := (now() at time zone 'America/Bogota')::date;
  v_v jsonb; v_r jsonb; v_cl jsonb; v_tr jsonb; v_de jsonb; v_ven int; v_ren int;
begin
  v_v := ventas_entre(date_trunc('month', v_hoy)::date, v_hoy);
  begin v_r := (select valor::jsonb from ajustes where clave = 'ruta_meta'); exception when others then v_r := null; end;

  select coalesce(jsonb_agg(jsonb_build_object('dia', z.dia, 'hora', z.hora, 'clase', z.nombre,
           'sueltas', z.tomado, 'cupo', z.cupo, 'libres', greatest(z.cupo - z.tomado, 0), 'mensualidades', z.mens) order by z.f), '[]'::jsonb)
    into v_cl
    from (select c.fecha_hora f, (c.fecha_hora at time zone 'America/Bogota')::date dia,
                 to_char(c.fecha_hora at time zone 'America/Bogota', 'HH24:MI') hora, c.nombre, c.cupo_total cupo, c.cupo_tomado tomado,
                 case when extract(isodow from c.fecha_hora at time zone 'America/Bogota') < 6 then
                   (select count(distinct coalesce(nullif(right(regexp_replace(coalesce(m.celular, ''), '\D', '', 'g'), 10), ''), m.id::text))
                      from membresias m
                     where m.hora = (c.fecha_hora at time zone 'America/Bogota')::time
                       and (c.fecha_hora at time zone 'America/Bogota')::date between m.inicio and m.fin) else 0 end mens
            from clases c where c.activa and c.fecha_hora > now() order by c.fecha_hora limit 6) z;

  -- Lo anotado como transferencia que nadie ha visto en el banco, y lo que llegó al banco y nadie ha reclamado.
  select jsonb_build_object('n', count(*), 'cop', coalesce(sum(valor_cop), 0), 'desde', min(dia)) into v_tr
    from caja_movimientos
   where not coalesce(anulado, false) and sentido = 'ingreso' and medio = 'transferencia'
     and pago_id is null and verificado_pago_id is null and dia >= v_hoy - 45;
  select jsonb_build_object('n', count(*), 'cop', coalesce(sum(valor_cop - coalesce(usado_cop, 0)), 0)) into v_de
    from pagos
   where banco = 'bancolombia' and not coalesce(consumido, false) and fusionado_en is null
     and valor_cop - coalesce(usado_cop, 0) >= 10000 and coalesce(remitente, '') !~* '(^wompi|ignorar)'
     and fecha_pago >= (v_hoy - 45)::timestamp at time zone 'America/Bogota';

  -- `membresias` es una foto (AdminGym borra lo viejo): no sirve para contar vencidas. Se mide con los avisos de vencimiento:
  -- de las que Timba avisó hace 5 a 27 días, cuántas tienen mensualidad hoy (quien renovó en ese lapso aún está vigente).
  with a as (select distinct right(telefono, 10) t from wa_avisos
              where tipo = 'renovacion' and estado = 'enviado'
                and (enviado_at at time zone 'America/Bogota')::date between v_hoy - 27 and v_hoy - 5)
  select count(*), count(*) filter (where exists (select 1 from membresias m
           where right(regexp_replace(coalesce(m.celular, ''), '\D', '', 'g'), 10) = a.t and m.fin >= v_hoy)) into v_ven, v_ren from a;

  return jsonb_build_object(
    'ruta', case when v_r is null then null else jsonb_build_array(
      jsonb_build_object('que', 'Mensualidades', 'van', coalesce((v_v->>'mensualidades_n')::int, 0), 'meta', (v_r->>'mensualidades')::int),
      jsonb_build_object('que', 'Clases sueltas', 'van', coalesce((v_v->>'personas')::int, 0), 'meta', (v_r->>'sueltas')::int),
      jsonb_build_object('que', 'Tiqueteras', 'van', coalesce((v_v->>'tiqueteras_n')::int, 0), 'meta', (v_r->>'tiqueteras')::int)) end,
    'proximas', v_cl,
    'plata', jsonb_build_object('sin_deposito', v_tr, 'sin_dueno', v_de),
    'renovacion', jsonb_build_object('avisadas', v_ven, 'siguieron', v_ren,
      'pct', case when v_ven > 0 then round(v_ren * 100.0 / v_ven)::int end, 'meta_pct', 65));
end $f$;
revoke all on function public.gerencia_extra() from public, anon, authenticated;
grant execute on function public.gerencia_extra() to service_role;

do $p$
declare d text; n text;
begin
  d := pg_get_functiondef('public.admin_gerencia(text)'::regprocedure);

  n := replace(d, 'v_esperado := round(v_trans * 100.0 / v_dias_mes)::int;',
    'v_esperado := case when coalesce((v_meta->>''dias_pasados'')::int, 0) + coalesce((v_meta->>''dias_restantes'')::int, 0) > 0
    then round((v_meta->>''dias_pasados'')::numeric * 100 / ((v_meta->>''dias_pasados'')::int + (v_meta->>''dias_restantes'')::int))::int else 100 end;');
  assert n <> d, 'esperado'; d := n;
  n := replace(d, 'v_ritmo := case when v_trans > 0 then round(v_vendido::numeric / v_trans)::bigint else 0 end;', 'v_ritmo := (v_meta->>''ritmo_dia_cop'')::bigint;');
  assert n <> d, 'ritmo'; d := n;
  n := replace(d, 'v_proy := v_ritmo * v_dias_mes;', 'v_proy := (v_meta->>''proyeccion_cop'')::bigint;');
  assert n <> d, 'proy'; d := n;

  n := replace(d, 'select coalesce(jsonb_agg(x order by (x->>''dias'')::int), ''[]''::jsonb) into v_lista',
    'select coalesce(jsonb_agg(x || jsonb_build_object(''baja'', exists (select 1 from wa_bajas b where right(b.telefono, 10) = x->>''celular''), ''aviso'', (select jsonb_build_object(''cuando'', (a.enviado_at at time zone ''America/Bogota'')::date, ''entrega'', a.entrega)
      from wa_avisos a where a.tipo = ''renovacion'' and a.estado = ''enviado'' and right(a.telefono, 10) = x->>''celular''
       and a.enviado_at > now() - interval ''20 days'' order by a.enviado_at desc limit 1)) order by (x->>''dias'')::int), ''[]''::jsonb) into v_lista');
  assert n <> d, 'lista'; d := n;

  n := replace(d, 'coalesce(v_meta->>''por_dia_cop'',''0'') || '' pesos por día.''',
    '''$'' || replace(to_char(coalesce((v_meta->>''por_dia_cop'')::bigint, 0), ''FM999,999,999''), '','', ''.'') || '' por día de clase.''');
  assert n <> d, 'por dia'; d := n;
  n := replace(d, 'a esta altura del mes deberías ir en', 'con los días de clase que han pasado deberías ir en');
  assert n <> d, 'altura'; d := n;
  n := replace(d, 'Escríbele a las enfriándose y ofrécele ese horario.', 'Ofrécelo a quienes se están enfriando.');
  assert n <> d, 'flojo'; d := n;

  n := replace(d, '  select coalesce(jsonb_agg(a order by (a->>''prio'')::int), ''[]''::jsonb) into v_acc',
    '  v_extra := gerencia_extra();
  if (v_extra#>>''{plata,sin_deposito,n}'')::int > 0 then
    v_acc := v_acc || jsonb_build_object(''prio'', 2, ''tipo'', ''banco'', ''titulo'', ''Confirma $'' || replace(to_char((v_extra#>>''{plata,sin_deposito,cop}'')::bigint, ''FM999,999,999''), '','', ''.'') || '' en el banco'',
      ''detalle'', (v_extra#>>''{plata,sin_deposito,n}'') || '' pagos anotados como transferencia que no aparecen en el banco. Mientras no aparezcan, no cuentan como ingreso.'', ''destino'', ''caja'', ''boton'', ''Ir a Caja'');
  end if;
  select coalesce(jsonb_agg(a order by (a->>''prio'')::int), ''[]''::jsonb) into v_acc');
  assert n <> d, 'plata'; d := n;
  n := replace(d, 'v_peor jsonb;', 'v_peor jsonb; v_extra jsonb;');
  assert n <> d, 'declare'; d := n;
  n := replace(d, 'from jsonb_array_elements(v_acc) a limit 3) s)', 'from jsonb_array_elements(v_acc) a limit 8) s)');
  assert n <> d, 'limite'; d := n;
  n := replace(d, '''acciones_total'', jsonb_array_length(v_acc));', '''acciones_total'', jsonb_array_length(v_acc)) || v_extra;');
  assert n <> d, 'salida';
  execute n;
end $p$;
