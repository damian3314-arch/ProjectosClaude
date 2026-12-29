-- 0286: Damian, 29 dic 2026: 20 cupos de mensualidad y 20 de clase suelta en las clases que quedan del cierre (antes 15 y 25, 0272).
-- Y el plan provisional de 0285 dura 45 dias en compras del 24 nov al 31 dic 2026 (promocion de fin de ano); despues, 30.
do $$
declare n int; d text; x text;
begin
  update clases set cupo_miembros = 20, cupo_sueltas = 20
   where activa and fecha_hora > now() and cupo_miembros = 15 and cupo_sueltas = 25
     and (fecha_hora at time zone 'America/Bogota')::date between date '2026-12-29' and date '2026-12-30';
  get diagnostics n = row_count;
  assert n = 3, 'clases ' || n;

  d := pg_get_functiondef('public.plan_provisional(uuid)'::regprocedure);
  x := replace(d, 'v_ini, v_ini + 29, p_id)', 'v_ini, v_ini + case when v_pago between date ''2026-11-24'' and date ''2026-12-31'' then 44 else 29 end, p_id)');
  assert x <> d, 'plan 45'; execute x;
  perform planes_provisionales();
  perform recalcular_cupos();
  assert not exists (select 1 from membresias where solicitud_id is not null and fin > current_date and fin - inicio <> 44), 'dias';
end $$;
