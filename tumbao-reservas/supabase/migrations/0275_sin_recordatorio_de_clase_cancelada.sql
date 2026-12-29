-- 0275 · 28 dic 2026: ni el recordatorio ni «¿cómo te fue?» salen para una clase cancelada o para quien ya se movió a otra.
do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.recordatorios_de_clase'::regproc);
  n := replace(d, E'         where r.estado = ''confirmada''\n', E'         where r.estado = ''confirmada'' and r.reprogramada_a is null\n');
  assert n <> d, 'rec 1'; d := n;
  n := replace(d, E'     where c.fecha_hora > now() + interval ''30 minutes''', E'     where c.activa and c.fecha_hora > now() + interval ''30 minutes''');
  assert n <> d, 'rec 2'; execute n;
  d := pg_get_functiondef('public.opinion_invitar_nuevos'::regproc);
  n := replace(d, 'c.fecha_hora, x.no_vino_at', 'c.fecha_hora, x.no_vino_at, (c.activa and x.reprogramada_a is null) dictada');
  assert n <> d, 'op 1'; d := n;
  n := replace(d, 'and p.no_vino_at is null', 'and p.no_vino_at is null and p.dictada');
  assert n <> d, 'op 2'; execute n;
end $mig$;
