-- 0245 · Tablero gerencial «Gerencia» del admin 2027 (22 dic 2026, pedido por Damián).
-- ADITIVA: una función nueva, solo lectura. admin_gerencia(p_token) devuelve en UNA llamada las cuatro tarjetas:
--   ventas (mes vs meta + ritmo), retencion (vigentes, vencen en 7 días, enfriándose), cupos (7 am / 6 pm / 7 pm con
--   semáforo) y hoy (las 3 acciones más importantes). Reutiliza admin_meta_mes, ventas_entre, mensualidades_resumen y
--   renovaciones_proximas. Rechaza al cajero (es la plata del negocio), igual que admin_meta_mes.
-- El Worker la expone en la ruta /api/admin/gerencia (ver ADMIN en tumbao-caja/src/index.js):
--   gerencia: { fn: 'admin_gerencia', args: () => ({}) },
create or replace function public.admin_gerencia(p_token text)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $function$
declare
  v_admin record; v_hoy date; v_hora int; v_ini date; v_fin date; v_ini_ant date;
  v_meta jsonb; v_v jsonb; v_ant bigint; v_dias_mes int; v_trans int;
  v_vendido bigint; v_metacop bigint; v_pct int; v_esperado int; v_proy bigint; v_ritmo bigint;
  v_men jsonb; v_ren jsonb; v_cupos jsonb := '[]'::jsonb; v_h jsonb; v_ocup int; v_sem text; v_libres int := 0;
  v_vence int := 0; v_vencidas int := 0; v_lista jsonb; v_enf jsonb; v_enf_n int; v_gracia int;
  v_acc jsonb := '[]'::jsonb; v_dc date; v_pend int; v_pag int; v_aprob text[]; v_sinapr text; v_peor jsonb;
begin
  select * into v_admin from verificar_token_admin_rol(p_token);
  if v_admin.id is null then
    return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO');
  end if;
  if v_admin.rol = 'cajero' then
    return jsonb_build_object('ok', false, 'error', 'SIN_PERMISO',
      'mensaje', 'Esta vista es del propietario y el administrador.');
  end if;

  v_hoy := (now() at time zone 'America/Bogota')::date;
  v_hora := extract(hour from now() at time zone 'America/Bogota')::int;
  v_ini := date_trunc('month', v_hoy)::date;
  v_fin := (v_ini + interval '1 month' - interval '1 day')::date;
  v_ini_ant := (v_ini - interval '1 month')::date;
  v_dias_mes := extract(day from v_fin)::int;
  v_trans := extract(day from v_hoy)::int;
  v_gracia := coalesce(nullif((select valor from ajustes where clave='mensualidad_gracia_dias'),'')::int, 5);

  -- ── 1 · ventas del mes contra la meta ──
  v_meta := admin_meta_mes(p_token);
  v_v := ventas_entre(v_ini, v_hoy);
  v_vendido := coalesce((v_v ->> 'ingreso_cop')::bigint, 0);
  v_metacop := coalesce((v_meta ->> 'meta_cop')::bigint, 0);
  v_ant := coalesce((ventas_entre(v_ini_ant, (v_ini_ant + (v_trans - 1)))->> 'ingreso_cop')::bigint, 0);
  v_pct := case when v_metacop > 0 then round(v_vendido * 100.0 / v_metacop)::int end;
  v_esperado := round(v_trans * 100.0 / v_dias_mes)::int;
  v_ritmo := case when v_trans > 0 then round(v_vendido::numeric / v_trans)::bigint else 0 end;
  v_proy := v_ritmo * v_dias_mes;

  -- ── 2 · retención ──
  v_ren := coalesce(renovaciones_proximas(7), '[]'::jsonb);
  select count(*) filter (where (x->>'dias')::int >= 0), count(*) filter (where (x->>'dias')::int < 0)
    into v_vence, v_vencidas from jsonb_array_elements(v_ren) x;
  select coalesce(jsonb_agg(x order by (x->>'dias')::int), '[]'::jsonb) into v_lista
    from (select x from jsonb_array_elements(v_ren) x order by (x->>'dias')::int limit 15) s;

  with v as (
    select right(regexp_replace(r.telefono,'\D','','g'),10) t, initcap(split_part(btrim(r.nombre),' ',1)) n, c.fecha_hora f
      from reservas r join clases c on c.id = r.clase_id
     where r.estado = 'confirmada' and r.telefono is not null and c.fecha_hora < now()
       and c.fecha_hora >= now() - interval '60 days'),
  p as (select t, mode() within group (order by n) n, count(*) v60, max(f) ult from v group by t),
  plan as (
    select right(regexp_replace(m.celular,'\D','','g'),10) t from membresias m
     where m.celular is not null and current_date between m.inicio and m.fin + v_gracia
    union
    select right(regexp_replace(q.telefono,'\D','','g'),10) from tiqueteras q
     where q.telefono is not null and q.vence_el >= current_date and q.estado in ('confirmada','pendiente_pago','pendiente_validacion')),
  e as (
    select p.t, p.n, p.v60, (v_hoy - (p.ult at time zone 'America/Bogota')::date) sin_venir
      from p
     where p.v60 >= 2 and p.ult < now() - interval '14 days' and p.ult >= now() - interval '45 days'
       and p.t ~ '^3[0-9]{9}$' and p.t not in (select t from plan)
       and not exists (select 1 from wa_bajas b where right(b.telefono,10) = p.t))
  select (select count(*) from e),
         coalesce((select jsonb_agg(jsonb_build_object('nombre', n, 'celular', t, 'dias_sin_venir', sin_venir, 'visitas_60', v60)
                                    order by v60 desc, sin_venir) from (select * from e order by v60 desc, sin_venir limit 8) z), '[]'::jsonb)
    into v_enf_n, v_enf;

  -- ── 3 · cupos por horario ──
  v_men := mensualidades_resumen();
  for v_h in select * from jsonb_array_elements(coalesce(v_men->'por_horario', '[]'::jsonb)) loop
    v_ocup := case when coalesce((v_h->>'tope_pagina')::int,0) > 0
                   then round((v_h->>'ocupan_cupo')::numeric * 100 / (v_h->>'tope_pagina')::numeric)::int else 0 end;
    v_sem := case when v_ocup >= 80 then 'verde' when v_ocup >= 55 then 'ambar' else 'rojo' end;
    v_libres := v_libres + coalesce((v_h->>'libres_pagina')::int, 0);
    v_cupos := v_cupos || jsonb_build_object('hora', v_h->>'hora', 'etiqueta', v_h->>'etiqueta',
      'vigentes', (v_h->>'vigentes')::int, 'ocupan_cupo', (v_h->>'ocupan_cupo')::int, 'tope', (v_h->>'tope_pagina')::int,
      'libres', (v_h->>'libres_pagina')::int, 'espera', coalesce((v_h->>'en_lista_de_espera')::int,0),
      'ocupacion_pct', v_ocup, 'semaforo', v_sem);
  end loop;
  select x into v_peor from jsonb_array_elements(v_cupos) x order by (x->>'ocupacion_pct')::int limit 1;

  -- ── 4 · qué hacer hoy (se arma una lista con prioridad y se quedan las 3 primeras) ──
  -- a) caja sin cerrar: el último día con movimientos (sin contar hoy antes de las 8 pm) que no tiene cierre
  select max(dia) into v_dc from caja_movimientos m
   where not coalesce(m.anulado,false) and m.dia >= v_hoy - 3
     and (m.dia < v_hoy or v_hora >= 20)
     and not exists (select 1 from caja_cierres c where c.dia = m.dia);
  if v_dc is not null then
    v_acc := v_acc || jsonb_build_object('prio', 1, 'tipo', 'caja', 'titulo', 'Cierra la caja del ' || to_char(v_dc, 'DD/MM'),
      'detalle', 'Hubo movimientos y nadie ha contado la plata. Un cierre sin hacer es plata sin cuadrar.', 'destino', 'caja', 'boton', 'Ir a Caja');
  end if;
  -- b) pagos por validar (reservas / tiqueteras) y mensualidades pagadas sin procesar
  select count(*) into v_pend from reservas where estado in ('pendiente_pago','verificando','pendiente_validacion');
  select v_pend + count(*) into v_pend from tiqueteras where estado in ('pendiente_pago','pendiente_validacion') and coalesce(expira_en, now()) > now() - interval '3 days';
  select count(*) into v_pag from mensualidad_solicitudes where estado = 'pagada' and atendida_at is null;
  if v_pend > 0 then
    v_acc := v_acc || jsonb_build_object('prio', 2, 'tipo', 'validar', 'titulo', v_pend || (case when v_pend = 1 then ' reserva sin pagar o por validar' else ' reservas sin pagar o por validar' end),
      'detalle', 'Pagos que dijeron hacer y que nadie ha cruzado con el banco.', 'destino', 'pendientes', 'boton', 'Ir a Por validar');
  end if;
  if v_pag > 0 then
    v_acc := v_acc || jsonb_build_object('prio', 2, 'tipo', 'mensualidad', 'titulo', v_pag || (case when v_pag = 1 then ' mensualidad pagada sin procesar' else ' mensualidades pagadas sin procesar' end),
      'detalle', 'Ya pagaron: falta pasarlas a AdminGym para que el cupo no se cuente doble.', 'destino', 'mensualidad', 'boton', 'Ir a Mensualidad');
  end if;
  -- c) a quién escribirle hoy
  if v_vencidas + v_vence > 0 then
    v_acc := v_acc || jsonb_build_object('prio', 3, 'tipo', 'renovar',
      'titulo', 'Escríbele a ' || (v_vencidas + v_vence) || ' que ' || (case when v_vencidas > 0 then 'vencieron o vencen' else 'vencen' end) || ' esta semana',
      'detalle', 'Una mensualidad que se renueva cuesta cinco veces menos que una nueva. Están en la tarjeta de Retención.', 'destino', 'gerencia-retencion', 'boton', 'Ver la lista');
  end if;
  -- d) plantillas del calendario de campañas que Meta aún no aprueba (próximos 7 días)
  v_aprob := string_to_array(coalesce((select valor from ajustes where clave='wa_plantillas_aprobadas'),''), ',');
  begin
    select string_agg(distinct e->>'plantilla', ', ') into v_sinapr
      from jsonb_array_elements(coalesce(nullif((select valor from ajustes where clave='campanas_calendario'),'')::jsonb, '[]'::jsonb)) e
     where (e->>'fecha')::date between v_hoy and v_hoy + 7 and not ((e->>'plantilla') = any(v_aprob));
  exception when others then v_sinapr := null; end;
  if v_sinapr is not null then
    v_acc := v_acc || jsonb_build_object('prio', 4, 'tipo', 'plantillas', 'titulo', 'Plantillas sin aprobar en Meta',
      'detalle', v_sinapr || ' sale(n) esta semana. Mientras Meta no las apruebe, la campaña usa la plantilla de respaldo.', 'destino', null, 'boton', null);
  end if;
  -- e) cupos vacíos
  if v_peor is not null and (v_peor->>'semaforo') = 'rojo' and (v_peor->>'libres')::int >= 5 then
    v_acc := v_acc || jsonb_build_object('prio', 5, 'tipo', 'cupos', 'titulo', 'El horario de ' || (v_peor->>'etiqueta') || ' va flojo',
      'detalle', (v_peor->>'libres') || ' cupos libres (' || (v_peor->>'ocupacion_pct') || '% lleno). Escríbele a las enfriándose y ofrécele ese horario.', 'destino', 'gerencia-retencion', 'boton', 'Ver a quién escribir');
  end if;
  -- f) vas atrás de la meta
  if v_metacop > 0 and v_pct is not null and v_pct + 10 < v_esperado and not coalesce((v_meta->>'cumplida')::boolean,false) then
    v_acc := v_acc || jsonb_build_object('prio', 5, 'tipo', 'meta', 'titulo', 'Vas atrás del ritmo de la meta',
      'detalle', 'Llevas ' || v_pct || '% y a esta altura del mes deberías ir en ' || v_esperado || '%. Faltan ' || coalesce(v_meta->>'por_dia_cop','0') || ' pesos por día.', 'destino', 'resumen', 'boton', 'Ver el resumen');
  end if;
  select coalesce(jsonb_agg(a order by (a->>'prio')::int), '[]'::jsonb) into v_acc from jsonb_array_elements(v_acc) a;

  return jsonb_build_object('ok', true, 'hoy', v_hoy, 'rol', v_admin.rol,
    'ventas', jsonb_build_object(
      'mes', to_char(v_hoy, 'YYYY-MM'), 'meta_cop', v_metacop, 'vendido_cop', v_vendido,
      'falta_cop', coalesce((v_meta->>'falta_cop')::bigint, 0), 'pct', v_pct, 'pct_esperado', v_esperado,
      'dias_restantes', coalesce((v_meta->>'dias_restantes')::int, 0), 'por_dia_cop', coalesce((v_meta->>'por_dia_cop')::bigint, 0),
      'cumplida', coalesce((v_meta->>'cumplida')::boolean, false),
      'ritmo_cop_dia', v_ritmo, 'proyeccion_cop', v_proy, 'mes_anterior_mismo_punto_cop', v_ant,
      'mensualidades_n', coalesce((v_v->>'mensualidades_n')::int, 0), 'mensualidades_cop', coalesce((v_v->>'mensualidades_cop')::bigint, 0),
      'tiqueteras_n', coalesce((v_v->>'tiqueteras_n')::int, 0), 'tiqueteras_cop', coalesce((v_v->>'tiqueteras_cop')::bigint, 0),
      'personas', coalesce((v_v->>'personas')::int, 0)),
    'retencion', jsonb_build_object(
      'vigentes', coalesce((v_men->>'total_vigentes')::int, 0), 'en_gracia', coalesce((v_men->>'total_en_gracia')::int, 0),
      'vencen_7', v_vence, 'vencidas', v_vencidas, 'lista', v_lista,
      'enfriandose_n', v_enf_n, 'enfriandose', v_enf),
    'cupos', jsonb_build_object('por_horario', v_cupos, 'libres_total', v_libres),
    'acciones', (select coalesce(jsonb_agg(a), '[]'::jsonb) from (select a from jsonb_array_elements(v_acc) a limit 3) s),
    'acciones_total', jsonb_array_length(v_acc));
end;
$function$;

revoke execute on function public.admin_gerencia(text) from public, anon, authenticated;
grant  execute on function public.admin_gerencia(text) to service_role;
