-- 0257 · 22 dic 2026 (Damián): mensaje de bienvenida cuando alguien paga su mensualidad, con lo más importante de Reservas.
-- Plantilla UTILITY `mensualidad_bienvenida` (la crea el Worker). Se encola UNA vez por solicitud cuando pasa a «pagada»
-- (clave única por solicitud). Apagable: ajustes.wa_bienvenida_mensualidad = 'apagado'. No es campaña (tipo propio), así que no
-- cuenta para el descanso de marketing. Solo sale cuando Meta aprueba la plantilla (la lista wa_plantillas_aprobadas la refresca el Worker).
create or replace function public.mensualidad_bienvenida_encolar()
returns trigger language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare v_tel text;
begin
  if new.estado is distinct from 'pagada' or old.estado is not distinct from 'pagada' then return new; end if;
  if coalesce((select valor from ajustes where clave = 'wa_bienvenida_mensualidad'), 'encendido') <> 'encendido' then return new; end if;
  v_tel := right(regexp_replace(coalesce(new.celular, ''), '\D', '', 'g'), 10);
  if v_tel !~ '^3[0-9]{9}$' or wa_es_dueno(v_tel) or exists (select 1 from wa_bajas b where right(b.telefono, 10) = v_tel) then return new; end if;
  insert into wa_avisos (clave, tipo, telefono, plantilla, variables, vence_at)
  values ('mensualidad_bienvenida:' || new.id, 'bienvenida_mensualidad', v_tel, 'mensualidad_bienvenida',
          jsonb_build_array(coalesce(nullif(initcap(split_part(btrim(coalesce(new.nombre, '')), ' ', 1)), ''), 'amiga'), wa_hora_texto(new.hora)),
          now() + interval '12 hours')
  on conflict (clave) do nothing;
  return new;
exception when others then
  raise warning 'mensualidad_bienvenida_encolar: %', sqlerrm;
  return new;   -- nunca debe frenar el cobro
end $$;
revoke all on function public.mensualidad_bienvenida_encolar() from public, anon, authenticated;

drop trigger if exists mensualidad_bienvenida_trg on public.mensualidad_solicitudes;
create trigger mensualidad_bienvenida_trg after update of estado on public.mensualidad_solicitudes
  for each row execute function public.mensualidad_bienvenida_encolar();

insert into ajustes (clave, valor, nota) values ('wa_bienvenida_mensualidad', 'encendido',
  'Bienvenida por WhatsApp al pagar la mensualidad (plantilla UTILITY mensualidad_bienvenida, 0257). apagado = no se manda.')
on conflict (clave) do nothing;

-- prueba con datos de mentira: todo se deshace al final (subtransacción), sin DELETE
do $$
declare v_id uuid; v_n int;
begin
  begin
    insert into mensualidad_solicitudes (nombre, celular, hora, tipo, valor_cop, estado)
    values ('Prueba Bienvenida', '3009990001', '18:00', 'plan', 125000, 'esperando_pago') returning id into v_id;
    update mensualidad_solicitudes set estado = 'pagada' where id = v_id;
    select count(*) into v_n from wa_avisos where clave = 'mensualidad_bienvenida:' || v_id and plantilla = 'mensualidad_bienvenida';
    assert v_n = 1, 'no se encoló la bienvenida';
    update mensualidad_solicitudes set estado = 'atendida' where id = v_id;
    update mensualidad_solicitudes set estado = 'pagada' where id = v_id;
    select count(*) into v_n from wa_avisos where clave = 'mensualidad_bienvenida:' || v_id;
    assert v_n = 1, 'se duplicó';
    raise exception 'prueba_ok';
  exception when others then
    if sqlerrm <> 'prueba_ok' then raise; end if;
  end;
end $$;
