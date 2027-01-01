-- 28 dic: aprobado por Damián. Timba le escribe UNA sola vez, el día después de la clase, a quien vino a clase suelta y no tiene plan.
-- Apagar: update ajustes set valor='apagado' where clave='timba_dia_despues'
insert into ajustes (clave, valor, nota) values
 ('timba_dia_despues', 'encendido', 'Mensaje del día después de la clase suelta (aprobado por Damián el 28 dic 2026).'),
 ('timba_dia_despues_max', '25', 'Tope de mensajes del día después, por día.')
on conflict (clave) do nothing;

create or replace function public.timba_dia_despues(p_ejecutar boolean default false) returns jsonb
language plpgsql security definer set search_path to 'public', 'extensions', 'pg_temp' as $f$
declare
  hoy date := (now() at time zone 'America/Bogota')::date;
  v_gracia int := coalesce(nullif((select valor from ajustes where clave = 'mensualidad_gracia_dias'), '')::int, 2);
  v_max int := coalesce(nullif((select valor from ajustes where clave = 'timba_dia_despues_max'), '')::int, 25);
  v_dias int; v_lista jsonb; v_n int := 0;
begin
  if coalesce((select valor from ajustes where clave = 'timba_dia_despues'), 'apagado') <> 'encendido' then return jsonb_build_object('ok', true, 'nada', 'apagado'); end if;
  if p_ejecutar and (extract(isodow from hoy) = 7 or exists (select 1 from festivos where fecha = hoy)) then return jsonb_build_object('ok', true, 'nada', 'domingo o festivo'); end if;
  -- el primer día alcanza a quien vino en los últimos 30 días; después, solo los de los últimos 3
  v_dias := case when exists (select 1 from wa_avisos where plantilla = 'timba_dia_despues' and (creado_at at time zone 'America/Bogota')::date < hoy) then 3 else 30 end;
  v_max := greatest(v_max - (select count(*) from wa_avisos where plantilla = 'timba_dia_despues' and (creado_at at time zone 'America/Bogota')::date = hoy)::int, 0);

  with r as (
    select x.*, right(regexp_replace(x.telefono, '\D', '', 'g'), 10) t, c.fecha_hora, (c.fecha_hora at time zone 'America/Bogota')::date dia
      from reservas x join clases c on c.id = x.clase_id where x.telefono is not null and x.estado = 'confirmada'),
  vino as (
    select distinct on (r.t) r.t, initcap(split_part(btrim(r.nombre), ' ', 1)) n, r.dia
      from r where r.tipo = 'suelta' and r.dia between hoy - v_dias and hoy - 1 and r.no_vino_at is null and r.reprogramada_a is null
       and exists (select 1 from asistencias a where a.reserva_id = r.id)
     order by r.t, r.dia desc, (r.grupo_id is null or r.grupo_id = r.id) desc),
  ok as (
    select v.* from vino v
     where v.t ~ '^3[0-9]{9}$' and v.n ~ '^[[:alpha:]]{2,}$' and not wa_es_dueno(v.t)
       and not exists (select 1 from wa_bajas b where right(b.telefono, 10) = v.t)
       and not exists (select 1 from membresias m where right(regexp_replace(coalesce(m.celular, ''), '\D', '', 'g'), 10) = v.t and m.fin + v_gracia >= hoy)
       and not exists (select 1 from tiqueteras q where right(regexp_replace(q.telefono, '\D', '', 'g'), 10) = v.t and q.estado in ('confirmada', 'pendiente_pago', 'pendiente_validacion') and q.vence_el >= hoy)
       and not exists (select 1 from tiqueteras q where right(regexp_replace(q.telefono, '\D', '', 'g'), 10) = v.t and q.estado in ('pendiente_pago', 'pendiente_validacion') and q.creada_en > now() - interval '7 days')
       and not exists (select 1 from mensualidad_solicitudes s where right(s.celular, 10) = v.t and s.estado in ('esperando_pago', 'por_validar', 'pagada') and s.created_at > now() - interval '45 days')
       -- con plata pendiente no se le vende: primero se arregla eso
       and not exists (select 1 from reservas y where right(regexp_replace(y.telefono, '\D', '', 'g'), 10) = v.t and (reserva_por_cobrar(y) and y.no_vino_at is null or y.estado in ('pendiente_pago', 'verificando', 'pendiente_validacion')))
       -- ya tiene otra clase reservada
       and not exists (select 1 from r f where f.t = v.t and f.fecha_hora > now())
       -- una sola vez por persona, y nunca encima de otro mensaje nuestro
       and not exists (select 1 from wa_avisos a where right(a.telefono, 10) = v.t and a.plantilla = 'timba_dia_despues')
       and not exists (select 1 from wa_avisos a where right(a.telefono, 10) = v.t and a.creado_at > now() - interval '7 days'
                         and (a.tipo = 'campana' or a.plantilla in ('como_te_fue', 'seguimiento_encanto')))
       and (select count(*) from wa_avisos a where right(a.telefono, 10) = v.t and a.tipo = 'campana' and a.enviado_at > now() - interval '30 days') < 3
       and not exists (select 1 from wa_avisos a where right(a.telefono, 10) = v.t and a.entrega_error ~ '^(131026|131049|131050)' and a.creado_at > now() - interval '60 days')
       and not exists (select 1 from ventas_chats c where right(c.telefono, 10) = v.t and c.resultado = 'no_interesado' and c.cerrada_at > now() - interval '45 days')
       and not exists (select 1 from wa_mensajes m where right(m.telefono, 10) = v.t and m.direccion = 'entrante' and m.creado_at > now() - interval '24 hours')
     order by v.dia desc limit v_max)
  select coalesce(jsonb_agg(jsonb_build_object('t', t, 'n', n, 'c', case when dia = hoy - 1 then 'ayer' else 'el ' || wa_fecha_texto(dia) end)), '[]'::jsonb) into v_lista from ok;

  if not p_ejecutar then return jsonb_build_object('ok', true, 'dias', v_dias, 'candidatos', v_lista); end if;
  if not ('timba_dia_despues' = any(string_to_array(coalesce((select valor from ajustes where clave = 'wa_plantillas_aprobadas'), ''), ','))) then
    return jsonb_build_object('ok', true, 'nada', 'Meta no ha aprobado la plantilla');
  end if;
  insert into wa_avisos (clave, tipo, telefono, plantilla, variables, vence_at)
  select 'dia_despues:' || (e->>'t'), 'campana', e->>'t', 'timba_dia_despues', jsonb_build_array(e->>'n', e->>'c'), now() + interval '6 hours'
    from jsonb_array_elements(v_lista) e
  on conflict (clave) do nothing;
  get diagnostics v_n = row_count;
  return jsonb_build_object('ok', true, 'encolados', v_n);
end $f$;
revoke all on function public.timba_dia_despues(boolean) from public, anon, authenticated;
grant execute on function public.timba_dia_despues(boolean) to service_role;

-- 10:10, 10:30, 10:50… hasta las 12:50: después de «¿cómo te fue en tu primera clase?» (10:00)
select cron.schedule('tumbao-dia-despues', '10,30,50 15-17 * * 1-6', 'select public.timba_dia_despues(true)');
