-- 0251 · Ajuste de los públicos calientes (aprendido al probar 0250 en lectura): la base ya recibió 2 mensajes de campaña en
-- los últimos 30 días (navidad_45_dias y prima_tarifa_2026), así que «máximo 2 en 30 días» dejaba los públicos en ~0.
-- Regla nueva: nada si recibió campaña/ventas en 7 días y la 3.ª en 30 días es la ÚLTIMA (después descansa 30 días).
-- Los chats de ventas «abiertos» de hace semanas (aperturas de octubre que nadie contestó) ya no bloquean: solo los de los últimos 7 días.
-- ADITIVA: reemplaza solo campana_publico_caliente (creada en 0250). No envía nada.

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
     -- tope por persona (más estricto que wa_en_descanso): nada si recibió campaña o ventas en 7 días; máximo 3 en 30 días
     and not exists (select 1 from wa_avisos a where right(a.telefono,10) = b.t and (a.tipo = 'campana' or a.plantilla like 'ventas%') and a.creado_at > now() - interval '7 days')
     and (select count(*) from wa_avisos a where right(a.telefono,10) = b.t and a.enviado_at is not null and (a.tipo = 'campana' or a.plantilla like 'ventas%') and a.creado_at > now() - interval '30 days') < 3
     and (p_plantilla is null or not exists (select 1 from wa_avisos a where right(a.telefono,10) = b.t and a.plantilla = p_plantilla and a.creado_at > now() - interval '30 days'))
     -- si ya está hablando con Timba, o dijo que no, o pagó/está pagando: no se le manda campaña
     and not exists (select 1 from ventas_chats vc where right(vc.telefono,10) = b.t
                      and ((vc.estado = 'conversando' and vc.ultima_at > now() - interval '7 days') or (vc.estado = 'abierta' and vc.abierta_at > now() - interval '7 days') or (vc.resultado in ('no_interesado','recepcion') and coalesce(vc.cerrada_at, vc.ultima_at) > now() - interval '45 days')))
     and not exists (select 1 from mensualidad_solicitudes s where s.celular = b.t and s.estado in ('esperando_pago','pagada'))
     -- si ella escribió en las últimas 48 h ya hay conversación: que la atienda Timba, no una plantilla
     and not exists (select 1 from wa_mensajes m where right(m.telefono,10) = b.t and m.direccion = 'entrante' and m.creado_at > now() - interval '48 hours');
end $fn$;

