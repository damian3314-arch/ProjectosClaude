-- 0289 · 30 dic: Timba reserva por el chat a quien tiene mensualidad SIN cobrarle, en las clases con cupo repartido (sábados y 28-30 dic).
-- Antes el chat solo sabía reservar como clase suelta y le habría pedido $15.000. El celular es el de WhatsApp: no lo escribe la persona.
create or replace function public.asistente_con_plan(p_tel text, p_clase_id uuid)
returns boolean language sql stable security definer set search_path to 'public', 'pg_temp' as $f$
  select exists (
    select 1 from clases c join membresias m
      on (c.fecha_hora at time zone 'America/Bogota')::date between m.inicio and m.fin
     and right(solo_digitos(m.celular), 10) = right(solo_digitos(p_tel), 10)
   where c.id = p_clase_id and c.cupo_miembros is not null)
$f$;
revoke all on function public.asistente_con_plan(text, uuid) from public, anon, authenticated;
grant execute on function public.asistente_con_plan(text, uuid) to service_role;

do $m$
declare d text; n text;
begin
  select pg_get_functiondef('public.asistente_proponer(bigint,uuid,text)'::regprocedure) into d;
  n := replace(d, $a$'token', v_token,$a$, $a$'token', v_token, 'con_plan', asistente_con_plan(c.telefono, p_clase_id),$a$);
  assert n <> d, 'proponer';
  execute n;

  select pg_get_functiondef('public.asistente_reservar(bigint)'::regprocedure) into d;
  n := replace(d, $a$  v := tomar_cupo((pend ->> 'clase_id')::uuid, pend ->> 'nombre', c.telefono, null, 'whatsapp', 'suelta', null);$a$,
$a$  -- 0289: con mensualidad vigente no se cobra ni se abre conversación de pago.
  if asistente_con_plan(c.telefono, (pend ->> 'clase_id')::uuid) then
    v := tomar_cupo((pend ->> 'clase_id')::uuid, pend ->> 'nombre', c.telefono, null, 'whatsapp', 'miembro', null);
    if coalesce((v ->> 'ok')::boolean, false) is not true then return v; end if;
    update asistente_chats
       set datos = (datos - 'pendiente') || jsonb_build_object('consentimiento', jsonb_build_object('at', now(), 'via', 'boton')),
           reserva_id = (v ->> 'reserva_id')::uuid, codigo = v ->> 'codigo', resultado = 'reservo',
           estado = 'cerrada', cerrada_at = now(), ultima_at = now()
     where id = p_chat;
    return v || (select jsonb_build_object('con_plan', true, 'info', jsonb_build_object('clase', cl.nombre,
        'fecha_texto', wa_fecha_texto((cl.fecha_hora at time zone 'America/Bogota')::date),
        'hora_texto', wa_hora_texto((cl.fecha_hora at time zone 'America/Bogota')::time)))
      from clases cl where cl.id = (pend ->> 'clase_id')::uuid);
  end if;

  v := tomar_cupo((pend ->> 'clase_id')::uuid, pend ->> 'nombre', c.telefono, null, 'whatsapp', 'suelta', null);$a$);
  assert n <> d, 'reservar';
  execute n;
end $m$;
