-- 0250 · Campañas masivas que SÍ funcionan: públicos pequeños y calientes + medición por venta atribuida.
-- ADITIVA. No envía nada, no cambia ajustes, no toca el calendario real.
--
-- Diagnóstico (22 dic 2026): la campaña del 12 dic (prima_tarifa_2026, a toda_la_base) mandó 400 → 349 entregados → 166 leídos →
-- 1 compra atribuible en 7 días; 48 fallidos (26 por el filtro de Meta 131049 «ecosistema saludable»: la base ya ignora el marketing).
-- Causa de fondo: el público «toda_la_base» se salta wa_en_descanso (tope por persona) y la plantilla era un afiche, no una conversación.
--
-- 1) campana_publico_caliente(p_publico, p_plantilla): públicos chicos con intención real.
--      caliente_leyeron      leyó una campaña en los últimos 14 días y sigue sin plan.
--      caliente_ex_21_60     bailó con nosotros (2+ clases en 180 días) y su última clase fue hace 21–60 días; sin plan.
--      caliente_sueltas_3    3+ clases sueltas en 45 días y sin plan ni tiquetera vigente.
--    Tope por persona MÁS ESTRICTO que wa_en_descanso para estos públicos: nada si recibió campaña/ventas en 7 días,
--    y máximo 2 mensajes de campaña/ventas en 30 días. Respeta bajas, dueños, 131049 (60 días), chats de ventas y compras en curso.
-- 2) campana_publico delega en el anterior cuando el público empieza por «caliente_» (no cambia nada para los públicos de siempre).
-- 3) campanas_del_dia: (a) las plantillas timba_* reciben la variable «dato» además del nombre; (b) cada entrada del calendario
--    puede traer "max" (tope de mensajes de ESA campaña). Sin "max", se comporta igual que hoy.
-- 4) campanas_resultado(p_dias, p_plantilla): por plantilla, enviados → entregados → leídos → respondieron → VENTAS atribuidas
--    (compra pagada dentro de 7 días del último mensaje de campaña) → costo → costo por venta. Marketing ≈ $46, utilidad ≈ $3.

create or replace function public.campana_publico_caliente(p_publico text, p_plantilla text default null)
returns table(telefono text, nombre text, dato text)
language plpgsql stable security definer
set search_path to 'public', 'extensions', 'pg_temp'
as $fn$
declare v_gracia int := coalesce(nullif((select valor from ajustes where clave='mensualidad_gracia_dias'),'')::int, 5);
begin
  return query
  with v as (
    select right(regexp_replace(r.telefono,'\D','','g'),10) t, initcap(split_part(btrim(r.nombre),' ',1)) n, r.tipo::text tipo, c.fecha_hora f
      from reservas r join clases c on c.id = r.clase_id
     where r.estado = 'confirmada' and r.telefono is not null and c.fecha_hora < now() and c.fecha_hora >= now() - interval '180 days'),
  p as (
    select v.t, mode() within group (order by v.n) n, max(v.f) ult, count(*) v180,
           count(*) filter (where v.tipo = 'suelta' and v.f >= now() - interval '45 days') s45
      from v group by v.t),
  plan as (
    select right(regexp_replace(m.celular,'\D','','g'),10) t from membresias m
     where m.celular is not null and current_date between m.inicio and m.fin + v_gracia
    union
    select right(regexp_replace(q.telefono,'\D','','g'),10) from tiqueteras q
     where q.telefono is not null and q.vence_el >= current_date and q.estado in ('confirmada','pendiente_pago','pendiente_validacion')),
  leyeron as (
    select distinct on (right(a.telefono,10)) right(a.telefono,10) t, coalesce(nullif(a.variables->>0,''),'') n
      from wa_avisos a
     where a.tipo = 'campana' and a.entrega = 'read' and a.enviado_at > now() - interval '14 days'
     order by right(a.telefono,10), a.enviado_at desc),
  base as (
    select l.t, coalesce(nullif((select p.n from p where p.t = l.t),''), l.n) n, ''::text d from leyeron l
     where p_publico = 'caliente_leyeron'
    union all
    select p.t, p.n, (greatest((current_date - (p.ult at time zone 'America/Bogota')::date) / 7, 3))::text from p
     where p_publico = 'caliente_ex_21_60' and p.v180 >= 2
       and p.ult >= now() - interval '60 days' and p.ult < now() - interval '21 days'
    union all
    select p.t, p.n, p.s45::text from p
     where p_publico = 'caliente_sueltas_3' and p.s45 >= 3)
  select b.t, coalesce(nullif(b.n,''), 'amigo(a)'), b.d from base b
   where b.t ~ '^3[0-9]{9}$'
     and b.t not in (select plan.t from plan)
     and not wa_es_dueno(b.t)
     and not exists (select 1 from wa_bajas x where right(x.telefono,10) = b.t)
     and not exists (select 1 from wa_avisos a where right(a.telefono,10) = b.t and a.entrega_error like '131050%' and a.creado_at > now() - interval '60 days')
     and not exists (select 1 from wa_avisos a where right(a.telefono,10) = b.t and a.entrega_error like '131049%' and a.creado_at > now() - interval '60 days')
     -- tope por persona (más estricto que wa_en_descanso): nada si recibió campaña o ventas en 7 días; máximo 2 en 30 días
     and not exists (select 1 from wa_avisos a where right(a.telefono,10) = b.t and (a.tipo = 'campana' or a.plantilla like 'ventas%') and a.creado_at > now() - interval '7 days')
     and (select count(*) from wa_avisos a where right(a.telefono,10) = b.t and a.enviado_at is not null and (a.tipo = 'campana' or a.plantilla like 'ventas%') and a.creado_at > now() - interval '30 days') < 2
     and (p_plantilla is null or not exists (select 1 from wa_avisos a where right(a.telefono,10) = b.t and a.plantilla = p_plantilla and a.creado_at > now() - interval '30 days'))
     -- si ya está hablando con Timba, o dijo que no, o pagó/está pagando: no se le manda campaña
     and not exists (select 1 from ventas_chats vc where right(vc.telefono,10) = b.t
                      and (vc.estado in ('conversando','abierta') or (vc.resultado in ('no_interesado','recepcion') and coalesce(vc.cerrada_at, vc.ultima_at) > now() - interval '45 days')))
     and not exists (select 1 from mensualidad_solicitudes s where s.celular = b.t and s.estado in ('esperando_pago','pagada'))
     -- si ella escribió en las últimas 48 h ya hay conversación: que la atienda Timba, no una plantilla
     and not exists (select 1 from wa_mensajes m where right(m.telefono,10) = b.t and m.direccion = 'entrante' and m.creado_at > now() - interval '48 hours');
end $fn$;

-- 2) campana_publico delega en los públicos calientes (y nada más cambia)
do $$
declare d text;
begin
  d := pg_get_functiondef('public.campana_publico(text,text)'::regprocedure);
  assert position('campana_publico_caliente' in d) = 0, 'campana_publico ya delega';
  d := replace(d, E'begin\n  return query\n  with v as (',
    E'begin\n  if left(p_publico, 9) = ''caliente_'' then\n    return query select * from public.campana_publico_caliente(p_publico, p_plantilla);\n    return;\n  end if;\n  return query\n  with v as (');
  assert position('campana_publico_caliente' in d) > 0, 'no se pudo parchar campana_publico';
  execute d;
end $$;

-- 3) campanas_del_dia: variable «dato» para las plantillas timba_* y tope «max» por entrada del calendario
do $$
declare d text;
begin
  d := pg_get_functiondef('public.campanas_del_dia(boolean,date)'::regprocedure);
  assert position('timba_vuelve_semanas' in d) = 0, 'campanas_del_dia ya parchada';
  d := replace(d, $a$'tiquetera_semana') then$a$, $b$'tiquetera_semana','timba_vuelve_semanas','timba_cuenta_tiquetera') then$b$);
  d := replace(d, 'v_cupo := greatest((v_tope - v_gastado) / 46, 0);',
                  $c$v_cupo := least(greatest((v_tope - v_gastado) / 46, 0), coalesce(nullif(e->>'max','')::int, 100000));$c$);
  assert position('timba_cuenta_tiquetera' in d) > 0, 'falta la variable dato';
  assert position($c$e->>'max'$c$ in d) > 0, 'falta el tope max';
  execute d;
end $$;

-- 4) Medición: del mensaje a la venta
create or replace function public.campanas_resultado(p_dias integer default 60, p_plantilla text default null)
returns table(plantilla text, enviados bigint, entregados bigint, leidos bigint, respondieron bigint,
              ventas bigint, ingresos_cop numeric, costo_cop numeric, costo_por_venta_cop numeric, pct_lectura numeric, pct_venta numeric)
language sql stable security definer
set search_path to 'public', 'pg_temp'
as $fn$
  with env as (
    select a.id, a.plantilla, right(a.telefono,10) t, a.enviado_at, a.entrega,
           case when a.plantilla in ('recordatorio_clase','clase_cancelada','mensualidad_vencimiento','mensualidad_recordatorio',
                                     'mensualidad_vence_aviso','tiquetera_por_vencer','receso_fin_de_ano') then 3 else 46 end costo
      from wa_avisos a
     where a.tipo = 'campana' and a.enviado_at is not null and a.enviado_at > now() - make_interval(days => greatest(p_dias,1))
       and (p_plantilla is null or a.plantilla = p_plantilla)),
  compras as (
    select right(regexp_replace(s.celular,'\D','','g'),10) t, s.pagado_en f, s.valor_cop::numeric v from mensualidad_solicitudes s where s.estado = 'pagada' and s.pagado_en is not null
    union all
    select right(regexp_replace(q.telefono,'\D','','g'),10), q.pagado_en, q.precio_cop::numeric from tiqueteras q
     where q.pagado_en is not null and q.premio_de is null and q.estado = 'confirmada'),
  -- cada compra se le atribuye al ÚLTIMO mensaje de campaña que la persona recibió en los 7 días anteriores
  atrib as (
    select distinct on (c.t, c.f) e.id, e.plantilla, c.v
      from compras c join env e on e.t = c.t and c.f >= e.enviado_at and c.f < e.enviado_at + interval '7 days'
     order by c.t, c.f, e.enviado_at desc),
  resp as (
    select e.id from env e where exists (select 1 from wa_mensajes m where right(m.telefono,10) = e.t and m.direccion = 'entrante'
                                         and m.creado_at >= e.enviado_at and m.creado_at < e.enviado_at + interval '48 hours')),
  tot as (
    select e.plantilla, count(*) enviados,
           count(*) filter (where e.entrega in ('delivered','read')) entregados,
           count(*) filter (where e.entrega = 'read') leidos,
           count(*) filter (where e.id in (select id from resp)) respondieron,
           sum(e.costo) costo
      from env e group by e.plantilla),
  ven as (select plantilla, count(*) ventas, sum(v) ingresos from atrib group by plantilla)
  select t.plantilla, t.enviados, t.entregados, t.leidos, t.respondieron,
         coalesce(v.ventas,0), coalesce(v.ingresos,0), t.costo,
         case when coalesce(v.ventas,0) > 0 then round(t.costo / v.ventas) end,
         round(100.0 * t.leidos / nullif(t.entregados,0), 1),
         round(100.0 * coalesce(v.ventas,0) / nullif(t.entregados,0), 2)
    from tot t left join ven v using (plantilla)
   order by t.enviados desc;
$fn$;

comment on function public.campanas_resultado(integer, text) is
  '0250 · Por plantilla de campaña: enviados, entregados, leídos, respondieron, ventas atribuidas (compra pagada ≤7 días después del último mensaje), costo (marketing 46, utilidad 3) y costo por venta. Solo lectura.';
