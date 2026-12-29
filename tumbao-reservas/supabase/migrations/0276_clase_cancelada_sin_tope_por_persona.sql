-- 0276 · 28 dic 2026: el aviso de clase cancelada sale aunque la persona ya tenga 3 mensajes en 24 horas (a una clienta no le llegó).
-- Las bajas y el tope diario general se siguen respetando.
do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.wa_tomar_avisos'::regproc);
  n := replace(d, 'if not wa_es_dueno(r.telefono) and (select count(*)', 'if r.tipo <> ''clase_cancelada'' and not wa_es_dueno(r.telefono) and (select count(*)');
  assert n <> d, 'tope'; execute n;
end $mig$;
