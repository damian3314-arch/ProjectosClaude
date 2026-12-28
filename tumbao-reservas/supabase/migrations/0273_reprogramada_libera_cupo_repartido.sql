-- 0273 · 28 dic 2026: en las clases con cupo repartido (sábados y cierre de año), quien reprogramaba su clase suelta seguía
-- ocupando un puesto de suelta en la clase de la que se fue. Ahora se libera en la página, al reservar y en el panel.
do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.clases_para'::regproc);
  n := replace(d, '       and r.estado not in (''rechazada'', ''expirada'')
', '       and r.estado not in (''rechazada'', ''expirada'')
       and r.reprogramada_a is null -- 0273: quien se paso a otra clase ya no ocupa esta
');
  assert n <> d, 'clases_para'; execute n;
  d := pg_get_functiondef('public.tomar_cupo'::regproc);
  n := replace(d, 'and r.tipo = any(case when p_tipo in (''suelta'', ''tiquetera'')', 'and r.reprogramada_a is null -- 0273
       and r.tipo = any(case when p_tipo in (''suelta'', ''tiquetera'')');
  assert n <> d, 'tomar_cupo'; execute n;
  d := pg_get_functiondef('public.admin_tablero'::regproc);
  n := regexp_replace(d, '(r\.tipo in \(''suelta'', ''tiquetera''\))(\s+and r\.estado not in \(''rechazada'',''expirada''\)\)::int as de_sueltas)', '\1 and r.reprogramada_a is null\2');
  assert n <> d, 'admin_tablero'; execute n;
end $mig$;
