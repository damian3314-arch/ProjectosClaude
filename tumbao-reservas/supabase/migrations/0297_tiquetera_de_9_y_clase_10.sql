-- 0297 (1 ene 2027, Damián: «Sí, aprobados esos precios y la clase 10 de premio»)
-- Tiquetera de 4 en $56.000 y de 9 en $117.000 (reemplaza la de 8). Quien viene a las 9 antes de que se venza recibe la clase 10.
-- Las tiqueteras ya compradas no se tocan: conservan clases, precio y fecha.
-- Para volver atrás: ajustes.tiquetera_paquetes = [{"clave":"4","clases":4,"precio_cop":52000,"vigencia_dias":30},{"clave":"8","clases":8,"precio_cop":96000,"vigencia_dias":30}]
--   y ajustes.clase_10_desde = '9999-12-31'.
update ajustes set valor = '[{"clave":"4","clases":4,"precio_cop":56000,"vigencia_dias":30},{"clave":"9","clases":9,"precio_cop":117000,"vigencia_dias":30}]'
 where clave = 'tiquetera_paquetes';

insert into ajustes (clave, valor, nota) values
 ('clase_10_desde', '2027-01-01', 'Tiqueteras de 9 compradas desde este día: al completar las 9 reciben la clase 10 (0297).'),
 ('valores_de_plan_anteriores', '125000,96000,52000', 'Precios de planes anteriores: la caja sigue mostrando esos depósitos por asociar (0297).'),
 ('wa_plantillas_retiradas', 'navidad_45_dias,gracias_2027,prima_45_dias,ultimos_dias_45,prima_tarifa_2026,ultimos_dias_tarifa_26,timba_segunda_vuelta,timba_cuenta_tiquetera,tiquetera_premio_imagen,tiquetera_sabados,regala_tumbao,navidad_tiquetera,rescate_mes_frecuentes,rescate_mes_general,tiquetera_frecuentes,tiquetera_semana,te_extranamos_semana', 'Plantillas con precios o paquetes que ya no existen: campanas_del_dia no las manda (0297).')
on conflict (clave) do update set valor = excluded.valor, nota = excluded.nota;

-- La caja esconde los depósitos de días pasados que no valen lo que vale un plan. Sin los precios anteriores, un pago viejo sin asociar desaparecía.
create or replace function public.valores_de_plan() returns integer[] language sql stable set search_path to 'public', 'pg_temp' as $f$
  select coalesce(array_remove(
           array[nullif((select valor from ajustes where clave = 'mensualidad_valor_cop'), '')::int]
           || coalesce((select array_agg((e->>'precio_cop')::int) from jsonb_array_elements(tiquetera_paquetes()) e), '{}'::int[])
           || coalesce((select string_to_array(nullif(replace(valor, ' ', ''), ''), ',')::int[] from ajustes where clave = 'valores_de_plan_anteriores'), '{}'::int[]),
           null), '{}'::int[])
$f$;

do $m$
declare s text; a text; b text;
begin
  s := pg_get_functiondef('public.pases_por_constancia()'::regprocedure);
  a := $x$and (coalesce(nullif((select valor from ajustes where clave = 'pase_constancia_hasta'), ''), '9999-12-31')::date$x$;
  b := $x$and ((t.clases_totales = 9 and t.precio_cop > 0
             and (coalesce(t.pagado_en, t.creada_en) at time zone 'America/Bogota')::date
                 >= coalesce(nullif((select valor from ajustes where clave = 'clase_10_desde'), ''), '9999-12-31')::date)
            or coalesce(nullif((select valor from ajustes where clave = 'pase_constancia_hasta'), ''), '9999-12-31')::date$x$;
  assert length(s) - length(replace(s, a, '')) = length(a), 'ancla fecha';
  s := replace(s, a, b);
  a := 'v_extra := case when r.clases_totales >= 8 then 2 else 1 end;';
  assert length(s) - length(replace(s, a, '')) = length(a), 'ancla extra';
  s := replace(s, a, 'v_extra := case when r.clases_totales = 9 then 1 when r.clases_totales >= 8 then 2 else 1 end;');
  -- Si a alguien no le marcaron la asistencia, cumplió las 9 y el sistema no se entera: se avisa una vez para revisarlo.
  a := E'  if n > 0 then\n    perform nota_asistente(';
  assert length(s) - length(replace(s, a, '')) = length(a), 'ancla nota';
  s := replace(s, a, $x$  for r in
    select t.id, t.nombre, q.reservas, q.marcadas
      from tiqueteras t
      cross join lateral (
        select count(*) as reservas, max(c.fecha_hora) as ultima,
               count(*) filter (where exists (select 1 from asistencias a where a.reserva_id = x.id)) as marcadas
          from reservas x join clases c on c.id = x.clase_id
         where x.tiquetera_id = t.id and x.estado = 'confirmada' and x.no_vino_at is null and c.fecha_hora < now()) q
     where t.estado = 'confirmada' and t.premio_de is null and t.clases_totales = 9 and t.precio_cop > 0
       and (coalesce(t.pagado_en, t.creada_en) at time zone 'America/Bogota')::date
           >= coalesce(nullif((select valor from ajustes where clave = 'clase_10_desde'), ''), '9999-12-31')::date
       and not exists (select 1 from tiqueteras p where p.premio_de = t.id)
       and q.reservas >= 9 and q.marcadas < 9
       and (q.ultima at time zone 'America/Bogota')::date between hoy - 14 and hoy - 1
  loop
    perform nota_asistente('Clase 10 por revisar',
      initcap(btrim(r.nombre)) || ' usó las 9 clases de su tiquetera, pero solo ' || r.marcadas
      || ' tienen la asistencia marcada. Si vino a todas, marca las que faltan y la clase 10 se activa sola.',
      'clase10:' || r.id);
  end loop;

$x$ || a);
  execute s;

  s := pg_get_functiondef('public.campanas_del_dia(boolean,date)'::regprocedure);
  a := $x$else e->>'respaldo' end;$x$;
  assert length(s) - length(replace(s, a, '')) = length(a), 'ancla campana';
  s := replace(s, a, a || $x$
    continue when v_pl = any(string_to_array(coalesce((select valor from ajustes where clave='wa_plantillas_retiradas'),''), ','));  -- 0297$x$);
  execute s;
end $m$;

update plan_meses set que = '«Esta hora es mía»: 10 clases en 30 días, y tres embajadores que reciben a los nuevos.' where mes = '2027-01';
update plan_pasos set texto = 'Decidir qué gana quien trae a una amiga' where texto = 'Aprobar el premio de «Esta hora es mía» y qué gana quien trae a una amiga' and hecho_at is null;
update plan_pasos set texto = 'Arranca «Esta hora es mía» en clase (el lunes 11 es festivo)' where texto = 'Arranca «Esta hora es mía» en clase: entregar tarjetas (el lunes 11 es festivo)' and hecho_at is null;
