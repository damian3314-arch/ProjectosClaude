do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.timba_dia_despues(boolean)'::regprocedure);
  n := replace(d, 's.created_at > now()', 's.creado_at > now()');
  assert n <> d; execute n;
end $mig$;
