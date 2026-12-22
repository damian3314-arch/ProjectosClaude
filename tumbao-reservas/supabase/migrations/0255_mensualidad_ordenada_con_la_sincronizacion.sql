-- 0255 · 22 dic 2026 (Damián): «la sección de mensualidad es un desorden: si al sincronizar usuarios activos ya sale como mensualidad activa, debe organizarse».
-- Causa: `mensualidad_cerrar_registradas()` existía pero NADIE la llamaba, así que una solicitud pagada quedaba «Ya pagaron · pásalas a AdminGym»
-- aunque la persona ya estuviera activa en AdminGym; además el panel mezclaba 90 días de «ya procesadas» y no mostraba quién está activa.
-- 1) La sincronización (importar_membresias) y el panel cierran solas las solicitudes cuyas personas ya están activas.
-- 2) mensualidad_lista trae `activas` (quién está activa hoy, hora, vence) y solo 14 días de procesadas.
do $$
declare d text; n text;
begin
  -- cierre: también cuenta si la membresía activa ya cubre el mes pagado (renovación que AdminGym extendió en la misma fila)
  d := pg_get_functiondef('public.mensualidad_cerrar_registradas()'::regprocedure);
  n := replace(d, 'and m.inicio >= (s.creado_at at time zone ''America/Bogota'')::date - 2',
                  'and (m.inicio >= (s.creado_at at time zone ''America/Bogota'')::date - 2 or m.fin >= (s.creado_at at time zone ''America/Bogota'')::date + 25)');
  assert n <> d, 'cerrar_registradas no cambió';
  execute n;

  d := pg_get_functiondef('public.importar_membresias(jsonb)'::regprocedure);
  n := replace(d, 'v_recalc := recalcular_cupos();', 'v_recalc := recalcular_cupos();' || chr(10) || '  perform mensualidad_cerrar_registradas();');
  assert n <> d, 'importar no cambió';
  execute n;
end $$;

create or replace function public.mensualidad_lista(p_token text)
returns jsonb language plpgsql security definer set search_path to 'public','extensions','pg_temp' as $$
declare v_admin uuid; v_hoy date := (now() at time zone 'America/Bogota')::date;
begin
  v_admin := verificar_token_admin(p_token);
  if v_admin is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  perform mensualidad_cerrar_registradas();
  return jsonb_build_object('ok', true, 'cupos', mensualidad_cupos(),
    'solicitudes', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', s.id,
               'cuando', to_char(s.creado_at at time zone 'America/Bogota','DD/MM HH24:MI'),
               'dias', (current_date - (s.creado_at at time zone 'America/Bogota')::date),
               'nombre', s.nombre, 'celular', s.celular, 'documento', s.documento,
               'correo', s.correo, 'hora', to_char(s.hora,'HH24:MI'),
               'estado', s.estado, 'valor_cop', s.valor_cop,
               'referencia', s.referencia, 'pagado_en', s.pagado_en, 'nota', s.nota,
               'primera_vez', s.primera_vez, 'inicio_deseado', s.inicio_deseado, 'es_renovacion', s.es_renovacion,
               'nacimiento', s.fecha_nacimiento, 'salud', s.salud,
               'datos_aceptados', s.datos_aceptados_at is not null)
             order by case s.estado when 'pagada' then 0 when 'esperando_pago' then 1
                                    when 'lista_espera' then 2 else 3 end, s.creado_at)
        from mensualidad_solicitudes s
       where s.estado <> 'anulada' and s.creado_at > now() - interval '90 days'
         and (s.estado <> 'atendida' or coalesce(s.atendida_at, s.creado_at) > now() - interval '14 days')), '[]'::jsonb),
    'activas', coalesce((
      select jsonb_agg(jsonb_build_object(
               'nombre', initcap(lower(m.afiliado)), 'hora', to_char(m.hora,'HH24:MI'), 'celular', m.celular,
               'inicio', m.inicio, 'fin', m.fin, 'dias', (m.fin - v_hoy))
             order by m.hora, m.fin, m.afiliado)
        from membresias m where m.fin >= v_hoy), '[]'::jsonb));
end $$;
do $$ declare r jsonb; begin
  r := (select mensualidad_lista('x'));  -- token inválido: debe negar, no romper
  assert r->>'ok' = 'false';
end $$;
