-- 0270 · 27 dic 2026 (Damián): a la mensualidad que reserva del 28 al 30 de diciembre, la confirmación le invita a renovar
-- (plantilla reserva_plan_renueva, una vez por persona). Sin aprobación de Meta, o si ya tiene cobro automático, sale reserva_confirmada.
do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.wa_encolar_reserva'::regproc);
  n := replace(d, '''reserva_confirmada'', v_tel, ''reserva_confirmada'',',
    '''reserva_confirmada'', v_tel,
          case when new.tipo = ''miembro''::tipo_reserva
                and (v_fecha at time zone ''America/Bogota'')::date between date ''2026-12-28'' and date ''2026-12-30''
                and ''reserva_plan_renueva'' = any(string_to_array(coalesce((select valor from ajustes where clave = ''wa_plantillas_aprobadas''), ''''), '',''))
                and not exists (select 1 from wompi_suscripciones s where s.estado = ''activa'' and right(solo_digitos(s.celular), 10) = v_tel)
                and not exists (select 1 from wa_avisos w where w.telefono = v_tel and w.plantilla = ''reserva_plan_renueva'')
               then ''reserva_plan_renueva'' else ''reserva_confirmada'' end,');
  assert n <> d; execute n;
end $mig$;
