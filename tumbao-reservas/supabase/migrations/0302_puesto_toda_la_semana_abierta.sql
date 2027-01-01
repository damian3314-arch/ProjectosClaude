-- 0302 · El puesto se escoge dentro de la reserva, que el viernes ya abre la semana siguiente (hasta 9 días): misma ventana.
do $$ declare f text; a text; begin
  f := pg_get_functiondef('public.puesto_clases(text)'::regprocedure); a := '::date + 8';
  if position(a in f) = 0 then raise exception 'ancla'; end if;
  execute replace(f, a, '::date + 10');
end $$;
