-- 0303 · Un solo reporte: el de las 8 pm.
--
-- Damián (1 ene 2027): «Que Timba solo envíe el reporte de las 8 pm, revísalo y logra que sea un mensaje útil y bueno que nos ayude».
--   · el informe de las 8 am deja de salir;
--   · lo que nota_asistente() le mandaba suelto a Damián (caja 9:30 pm, SMS caído, correo del banco, resumen del mes, rutinas) se guarda
--     y entra resumido en el reporte. Solo sale al momento lo que tumba la página o frena a Timba, y lo que él pida («urgente:», «pedido:»);
--   · el texto lo arma la base con cifras exactas: no lo redacta un modelo.
-- Los avisos de trabajo de recepción y las preguntas a Tania NO cambian.
-- Volver atrás: update ajustes set valor='apagado' where clave='wa_solo_reporte_noche'; select cron.alter_job(1, active := true);

alter table public.wa_notas add column if not exists al_reporte boolean not null default false;
alter table public.wa_notas add column if not exists reportada_at timestamptz;

insert into public.ajustes (clave, valor, nota) values
  ('wa_solo_reporte_noche', 'encendido', 'Damián recibe un solo mensaje al día: el reporte de las 8 pm. Apagado = las notas vuelven a salir sueltas. 0303.')
on conflict (clave) do nothing;

create or replace function public.nota_es_inmediata(p_clave text) returns boolean
language sql immutable set search_path to 'public', 'pg_temp' as $f$
  -- Lo que no da espera: la página caída, el número en riesgo, mensajes que no salen, una opinión urgente o algo que Damián pidió avisar.
  select coalesce(p_clave, '') ~ '^(urgente:|pedido:|reserva-|resp-|opinion-urgente:|centinela:(salud|freno|calidad|fallidos|cola|informe):)'
$f$;

do $$ declare f text; a text; b text; begin
  f := pg_get_functiondef('public.nota_asistente(text,text,text)'::regprocedure);
  a := 'insert into wa_notas (clave, telefono, titulo, texto)';
  b := 'left(p_texto, 3500))';
  if position(a in f) = 0 or position(b in f) = 0 or position('  if n > 0 then' in f) = 0 or position('k int;' in f) = 0 then raise exception 'ancla nota_asistente'; end if;
  f := replace(f, 'k int;', E'k int;\n  v_guardar boolean := coalesce((select valor from ajustes where clave = ''wa_solo_reporte_noche''), ''apagado'') = ''encendido'' and not nota_es_inmediata(p_clave);  -- 0303');
  f := replace(f, a, 'insert into wa_notas (clave, telefono, titulo, texto, al_reporte, estado)');
  f := replace(f, b, 'left(p_texto, 3500), v_guardar, case when v_guardar then ''entregado'' else ''pendiente'' end)');
  f := replace(f, '  if n > 0 then', '  if n > 0 and not v_guardar then');
  execute f;
end $$;

create or replace function public.reporte_noche(p_tel text default null, p_dia date default null)
returns text language plpgsql stable security definer set search_path to 'public', 'pg_temp' as $f$
declare
  d date := coalesce(p_dia, (now() at time zone 'America/Bogota')::date);
  dias text[] := array['lunes','martes','miércoles','jueves','viernes','sábado','domingo'];
  meses text[] := array['enero','febrero','marzo','abril','mayo','junio','julio','agosto','septiembre','octubre','noviembre','diciembre'];
  v_dow int := extract(isodow from d); ini date := date_trunc('month', d)::date; fin date := (date_trunc('month', d) + interval '1 month - 1 day')::date;
  h jsonb := ventas_entre(d, d); m jsonb := ventas_entre(ini, d); w jsonb; wa jsonb;
  v_hoy bigint; v_mes bigint; v_meta bigint; v_prom numeric; v_quedan int; v_clases int; v_res int; v_vino int; v_nuevos int;
  v_flojo boolean := false; v_libres int := 0; v_vacia text; v_prox date; v_cierre caja_cierres; v_n int; v_s bigint; v_i int := 0; v_x int;
  t text; l text; p text[] := '{}'; q text[] := '{}'; r record;
begin
  v_hoy := (h->>'ingreso_cop')::bigint; v_mes := (m->>'ingreso_cop')::bigint;
  select count(*) into v_clases from clases where activa and (fecha_hora at time zone 'America/Bogota')::date = d;
  t := '*' || initcap(left(dias[v_dow], 1)) || substr(dias[v_dow], 2) || ' ' || extract(day from d) || ' de ' || meses[extract(month from d)::int] || '*';

  -- 1 · el día, contra los mismos días de las últimas 4 semanas que sí tuvieron clase
  if v_clases > 0 or v_hoy > 0 then
    select avg((ventas_entre(x, x)->>'ingreso_cop')::bigint) into v_prom from unnest(array[d-7, d-14, d-21, d-28]) x
     where exists (select 1 from clases c where c.activa and (c.fecha_hora at time zone 'America/Bogota')::date = x);
    t := t || E'\n💰 Entraron *' || _pesos_txt(v_hoy) || '*';
    if v_clases > 0 and coalesce(v_prom, 0) > 0 then
      t := t || case when v_hoy >= v_prom * 1.25 then ': muy buen día' when v_hoy >= v_prom * 0.85 then ': un día normal'
                     when v_hoy >= v_prom * 0.5 then ': por debajo de lo normal' else ': día flojo' end
             || ' (un ' || dias[v_dow] || ' deja en promedio ' || _pesos_txt(round(v_prom, -3)) || ')';
    end if;
    v_flojo := v_clases > 0 and v_hoy < coalesce(v_prom, 0) * 0.85;
    t := t || '.';
    if (h->>'mensualidades_n')::int > 0 then q := array_append(q, (h->>'mensualidades_n') || case when (h->>'mensualidades_n')::int = 1 then ' mensualidad' else ' mensualidades' end); end if;
    if coalesce((h->>'tiqueteras_n')::int, 0) > 0 then q := array_append(q, (h->>'tiqueteras_n') || case when (h->>'tiqueteras_n')::int = 1 then ' tiquetera' else ' tiqueteras' end); end if;
    if (h->>'personas')::int > 0 then q := array_append(q, (h->>'personas') || case when (h->>'personas')::int = 1 then ' clase suelta' else ' clases sueltas' end); end if;
    if cardinality(q) > 0 then t := t || E'\nSe vendió: ' || array_to_string(q, ', ') || '.'; end if;
  end if;
  if v_clases = 0 then t := t || E'\nHoy no hubo clases.';
  else
    select count(*), count(*) filter (where exists (select 1 from asistencias a where a.reserva_id = x.id)) into v_res, v_vino
      from reservas x join clases c on c.id = x.clase_id
     where x.estado = 'confirmada' and x.reprogramada_a is null and c.activa and (c.fecha_hora at time zone 'America/Bogota')::date = d;
    select count(*) into v_nuevos from (
      select right(regexp_replace(x.telefono, '\D', '', 'g'), 10) tel, min((c.fecha_hora at time zone 'America/Bogota')::date) primera
        from reservas x join clases c on c.id = x.clase_id where x.estado = 'confirmada' and x.reprogramada_a is null group by 1) z where primera = d;
    if v_res > 0 then
      t := t || E'\n👥 De ' || v_res || ' con reserva, ' || v_vino || case when v_vino = 1 then ' tiene' else ' tienen' end || ' la entrada marcada'
             || case when v_nuevos = 1 then '. Hubo 1 persona nueva' when v_nuevos > 1 then '. Hubo ' || v_nuevos || ' personas nuevas' else '' end || '.';
    end if;
  end if;

  -- 2 · el mes contra la meta
  select nullif(valor::jsonb ->> to_char(d, 'YYYY-MM'), '')::bigint into v_meta from ajustes where clave = 'meta_ventas_mes';
  select count(*) into v_quedan from generate_series(d + 1, fin, interval '1 day') g where extract(isodow from g) < 7 and not exists (select 1 from festivos f where f.fecha = g::date);
  t := t || E'\n\n📈 *' || initcap(meses[extract(month from d)::int]) || '*: ' || _pesos_txt(v_mes);
  if v_meta > 0 then
    t := t || ' de ' || _pesos_txt(v_meta) || ' (' || round(v_mes * 100.0 / v_meta) || ' %).';
    if v_mes >= v_meta then t := t || ' ¡Meta cumplida! 🎉';
    elsif v_quedan >= 3 then t := t || ' Para llegar: ' || _pesos_txt(round((v_meta - v_mes)::numeric / v_quedan, -3)) || ' por día en los ' || v_quedan || ' días de clase que quedan.'; end if;
  else t := t || '.'; end if;

  -- 3 · la semana, solo los domingos
  if v_dow = 7 then
    w := ventas_entre(d - 6, d); wa := ventas_entre(d - 13, d - 7);
    t := t || E'\n🗓️ *La semana*: ' || _pesos_txt((w->>'ingreso_cop')::bigint) || ' (la anterior, ' || _pesos_txt((wa->>'ingreso_cop')::bigint) || '): '
           || (w->>'mensualidades_n') || ' mensualidades, ' || coalesce(w->>'tiqueteras_n', '0') || ' tiqueteras y ' || (w->>'personas') || ' clases sueltas.';
    w := ventas_resultados(7);
    if (w->>'aperturas')::int > 0 then
      t := t || E'\n🤖 Timba le escribió a ' || (w->>'aperturas') || ' personas esta semana: respondieron ' || (w->>'respondieron') || ' y compraron ' || ((w->>'compraron_tiquetera')::int + (w->>'compraron_mensualidad')::int) || '.';
    end if;
  end if;

  -- 4 · la próxima clase
  select min((fecha_hora at time zone 'America/Bogota')::date) into v_prox from clases where activa and (fecha_hora at time zone 'America/Bogota')::date > d;
  if v_prox is not null then
    t := t || E'\n\n📅 *' || case when v_prox = d + 1 then 'Mañana' else 'Próxima clase: ' || dias[extract(isodow from v_prox)::int] || ' ' || extract(day from v_prox) || ' de ' || meses[extract(month from v_prox)::int] end || '*';
    for r in select to_char(c.fecha_hora at time zone 'America/Bogota', 'FMHH12:MI') || case when extract(hour from c.fecha_hora at time zone 'America/Bogota') < 12 then ' am' else ' pm' end hora,
                    greatest(c.cupo_total - c.cupo_tomado, 0) libres,
                    (select count(*) from reservas x where x.clase_id = c.id and x.estado = 'confirmada' and x.reprogramada_a is null) res,
                    case when extract(isodow from v_prox) < 6 then (select count(*) from membresias b where b.inicio <= v_prox and b.fin >= v_prox and b.hora = (c.fecha_hora at time zone 'America/Bogota')::time) else 0 end men
               from clases c where c.activa and (c.fecha_hora at time zone 'America/Bogota')::date = v_prox order by c.fecha_hora loop
      t := t || E'\n• ' || r.hora || ': ' || case when r.men > 0 then r.men || ' con mensualidad' else '' end || case when r.men > 0 and r.res > 0 then ' y ' else '' end || case when r.res = 1 then '1 reserva' when r.res > 1 or r.men = 0 then r.res || ' reservas' else '' end
             || case when r.libres = 0 then ' · LLENA' else ' · ' || r.libres || case when r.libres = 1 then ' puesto libre' else ' puestos libres' end end;
      if r.libres > v_libres then v_libres := r.libres; v_vacia := r.hora; end if;
    end loop;
    -- La idea sale solo cuando el día estuvo flojo: si saliera siempre, dejaría de leerse.
    if v_flojo and v_prox = d + 1 and v_libres >= 15 then t := t || E'\n💡 La de ' || v_vacia || ' es la más vacía: una historia esta noche ayuda a llenarla.'; end if;
  end if;
  select count(*) into v_n from membresias b where b.fin between d + 1 and d + 3;
  if v_n > 0 then t := t || E'\n🔁 ' || case when v_n = 1 then 'Vence 1 mensualidad' else 'Vencen ' || v_n || ' mensualidades' end || ' en los próximos 3 días. Timba les recuerda.'; end if;

  -- 5 · lo que necesita a una persona
  select * into v_cierre from caja_cierres where dia = d;
  if v_cierre.dia is null and v_clases > 0 and exists (select 1 from caja_movimientos where dia = d and not anulado) then p := array_append(p, 'La caja de hoy no se ha cerrado. → Recepción');
  elsif coalesce(v_cierre.diferencia_cop, 0) <> 0 then p := array_append(p, 'El efectivo del cierre no cuadró: ' || case when v_cierre.diferencia_cop < 0 then 'faltan ' else 'sobran ' end || _pesos_txt(abs(v_cierre.diferencia_cop)) || '. → Recepción'); end if;

  for r in select nombre, valor_cop, (coalesce(pagado_en, reportado_at) at time zone 'America/Bogota')::date f, count(*) over () n,
                    (select initcap(y.remitente) || ' el ' || to_char(y.fecha_pago at time zone 'America/Bogota', 'DD/MM') || ' a las ' || to_char(y.fecha_pago at time zone 'America/Bogota', 'FMHH12:MI am')
                       from pagos_sin_asignar y where y.valor_cop = s.valor_cop and y.saldo_grupo_cop >= s.valor_cop and y.remitente is not null
                        and y.fecha_pago between coalesce(s.pagado_en, s.reportado_at) - interval '3 hours' and coalesce(s.pagado_en, s.reportado_at) + interval '3 hours'
                      order by abs(extract(epoch from y.fecha_pago - coalesce(s.pagado_en, s.reportado_at))) limit 1) parecido
             from mensualidad_solicitudes s where estado = 'por_validar' and coalesce(pagado_en, reportado_at) < (d + 1)::timestamp at time zone 'America/Bogota' order by reportado_at limit 2 loop
    p := array_append(p, initcap(split_part(r.nombre, ' ', 1) || ' ' || split_part(r.nombre, ' ', 2)) || ' dice que pagó ' || _pesos_txt(r.valor_cop) || ' el ' || to_char(r.f, 'DD/MM') || case when r.parecido is not null then '. En el banco hay uno igual de ' || r.parecido || '. → Confirmar si es ese pago' else ' y no aparece en el banco. → Mirarlo en Bancolombia antes de activar' end); v_x := r.n;
  end loop;
  if v_x > 2 then p := array_append(p, 'Otras ' || (v_x - 2) || ' mensualidades esperan lo mismo'); end if;

  select count(*), coalesce(sum(valor_cop), 0) into v_n, v_s from caja_movimientos
   where sentido = 'ingreso' and medio = 'transferencia' and not anulado and pago_id is null and verificado_pago_id is null and verificacion = 'pendiente' and dia between d - 30 and d;
  if v_n > 0 then p := array_append(p, case when v_n = 1 then '1 transferencia anotada a mano' else v_n || ' transferencias anotadas a mano' end || ' (' || _pesos_txt(v_s) || ') sin depósito en el banco. → Pedir el comprobante'); end if;

  select count(*), coalesce(sum(s.saldo_grupo_cop), 0), string_agg(initcap(split_part(s.remitente, ' ', 1) || ' ' || split_part(s.remitente, ' ', 2)) || ' ' || _pesos_txt(s.saldo_grupo_cop) || ' (' || to_char(s.fecha_pago at time zone 'America/Bogota', 'DD/MM') || ')', ', ' order by s.saldo_grupo_cop desc) filter (where k <= 3)
    into v_n, v_s, l
    from (select y.*, row_number() over (order by y.saldo_grupo_cop desc) k from pagos_sin_asignar y
           where y.saldo_grupo_cop >= 10000 and y.remitente is not null and y.remitente !~* 'wompi'
             and (y.fecha_pago at time zone 'America/Bogota')::date between d - 7 and d
             and not exists (select 1 from caja_movimientos c where not c.anulado and (c.pago_id = y.id or c.verificado_pago_id = y.id))) s;
  if v_n > 0 then p := array_append(p, 'Plata en el banco sin dueño: ' || l || case when v_n > 3 then ' y ' || (v_n - 3) || ' más' else '' end || '. → Recepción la asocia en el panel'); end if;

  select count(*) into v_n from tiqueteras where estado in ('pendiente_pago', 'pendiente_validacion') and pagado_en is not null and pagado_en > d - 7 and pagado_en < (d + 1)::timestamp at time zone 'America/Bogota';
  if v_n > 0 then p := array_append(p, case when v_n = 1 then '1 tiquetera dice' else v_n || ' tiqueteras dicen' end || ' «ya pagué» y falta validarla. → Panel, Tiqueteras'); end if;

  if cardinality(p) > 0 then
    t := t || E'\n\n⚠️ *Falta resolver*';
    foreach l in array p loop v_i := v_i + 1; t := t || E'\n' || v_i || '. ' || l; end loop;
  else t := t || E'\n\n✅ Caja y banco al día: nada pendiente.'; end if;

  -- 6 · lo que se guardó para Damián durante el día (solo para él; lo que ya está arriba no se repite)
  if p_tel is not null and p_dia is null then
    for r in select titulo, texto, clave from wa_notas
              where telefono = right(regexp_replace(p_tel, '\D', '', 'g'), 10) and al_reporte and reportada_at is null and creado_at > now() - interval '36 hours'
                and coalesce(clave, '') !~ '^(cierre-revisado|sin-deposito|banco-sin-correo|centinela:tiqueteras)'
                and (coalesce(clave, '') !~ '^sms-caido' or v_dow = 1)  -- el atajo del iPhone: una vez por semana, no todos los días
              order by id desc limit 3 loop
      t := t || E'\n\n*' || r.titulo || E'*\n' || case when length(r.texto) > 900 then left(r.texto, 897) || '…' else r.texto end;
    end loop;
  end if;
  return t || E'\n\nPara ver más, escribe *detalle*.';
end $f$;

create or replace function public.reporte_notas_cerrar(p_tel text) returns integer
language plpgsql security definer set search_path to 'public', 'pg_temp' as $f$
declare n int; begin
  update wa_notas set reportada_at = now() where telefono = right(regexp_replace(coalesce(p_tel, ''), '\D', '', 'g'), 10) and al_reporte and reportada_at is null;
  get diagnostics n = row_count; return n;
end $f$;

revoke all on function public.reporte_noche(text, date), public.reporte_notas_cerrar(text), public.nota_es_inmediata(text) from public, anon, authenticated;
grant execute on function public.reporte_noche(text, date), public.reporte_notas_cerrar(text) to service_role;

select cron.alter_job(1, active := false);  -- tumbao-informe-manana
