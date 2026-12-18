-- 0240 · Aviso de «clase cancelada» a quienes tienen reserva confirmada (15 dic 2026, pedido por Damián).
-- Plantilla UTILITY `clase_cancelada` (la crea el Worker) + función que encola un aviso por reserva.
-- Por defecto solo SIMULA (p_enviar=false): devuelve a quién le escribiría. Con p_enviar=true encola; los manda el despachador de avisos.
-- No apaga la clase: eso se hace aparte (clases.activa=false). Idempotente: la clave del aviso es única por clase+teléfono.
create or replace function public.clase_cancelada_avisar(p_clase uuid, p_enviar boolean default false)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $fn$
declare
  v_c clases; v_out jsonb := '[]'::jsonb; r record; v_tel text; v_n int := 0;
  v_hora text; v_dia text;
begin
  select * into v_c from clases where id = p_clase;
  if not found then return jsonb_build_object('ok', false, 'error', 'CLASE_NO_EXISTE'); end if;
  v_hora := ltrim(to_char(v_c.fecha_hora at time zone 'America/Bogota', 'FMHH12:MI am'), '0');
  v_dia := (array['domingo','lunes','martes','miércoles','jueves','viernes','sábado'])[extract(dow from v_c.fecha_hora at time zone 'America/Bogota')::int + 1]
           || ' ' || extract(day from v_c.fecha_hora at time zone 'America/Bogota')::int
           || ' de ' || (array['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre','noviembre','diciembre'])[extract(month from v_c.fecha_hora at time zone 'America/Bogota')::int];
  for r in select id, nombre, telefono from reservas where clase_id = p_clase and estado = 'confirmada' loop
    v_tel := right(regexp_replace(coalesce(r.telefono, ''), '\D', '', 'g'), 10);
    if v_tel !~ '^3[0-9]{9}$' then
      v_out := v_out || jsonb_build_object('nombre', r.nombre, 'tel', r.telefono, 'accion', 'sin_telefono_valido');
      continue;
    end if;
    if p_enviar then
      insert into wa_avisos (clave, tipo, telefono, plantilla, variables, datos, vence_at)
      values ('clase_cancelada:' || p_clase || ':' || v_tel, 'clase_cancelada', v_tel, 'clase_cancelada',
              jsonb_build_array(split_part(btrim(coalesce(r.nombre, 'hola')), ' ', 1), v_c.nombre || ' de las ' || v_hora, v_dia),
              jsonb_build_object('clase_id', p_clase, 'reserva_id', r.id, 'cobro', jsonb_build_object('tipo','regular','categoria','utility','facturable',true)),
              greatest(v_c.fecha_hora, now() + interval '6 hours'))
      on conflict (clave) do nothing;
      v_n := v_n + 1;
    end if;
    v_out := v_out || jsonb_build_object('nombre', r.nombre, 'tel', v_tel, 'accion', case when p_enviar then 'encolado' else 'simulado' end);
  end loop;
  return jsonb_build_object('ok', true, 'clase', v_c.nombre || ' · ' || v_dia || ' ' || v_hora, 'enviar', p_enviar, 'encolados', v_n, 'personas', v_out);
end
$fn$;
revoke all on function public.clase_cancelada_avisar(uuid, boolean) from public, anon, authenticated;
