do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.admin_tablero'::regproc);
  n := replace(d, E'      ''por_cobrar'',  n.por_cobrar,', E'      ''por_cobrar'',  n.por_cobrar,\n      ''sin_pagar'',   n.sin_pagar,');
  assert n <> d, '1'; d := n;
  n := replace(d, E'reserva_por_cobrar(r))::int as por_cobrar,', E'reserva_por_cobrar(r))::int as por_cobrar,\n        count(*) filter (where reserva_por_cobrar(r))::int as sin_pagar,');
  assert n <> d, '2'; d := n;
  -- lo que no se ha cobrado no es ingreso
  n := replace(d, 'n.confirmadas_suelta * c.precio_cop', '(n.confirmadas_suelta - n.sin_pagar) * c.precio_cop');
  assert n <> d, '3'; execute n;
end $mig$;
