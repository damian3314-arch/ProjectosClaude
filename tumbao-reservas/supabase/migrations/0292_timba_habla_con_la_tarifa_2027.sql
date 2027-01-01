-- 0292 (1 ene 2027): lo que Timba lee de la base deja de decir $15.000, Halloween y la Rumba básica de las 5 pm.
-- Revertir: volver a poner el texto anterior en ajustes.asistente_info y ' en vez de $15.000' en ventas_gancho.
do $p$
declare d text; n text; v text; w text;
begin
  d := pg_get_functiondef('public.ventas_gancho(text,integer)'::regprocedure);
  n := replace(d, '|| '' en vez de $15.000''',
    '|| '' en vez de $'' || replace(to_char(precio_suelta_de((now() at time zone ''America/Bogota'')::date), ''FM999,999,999''), '','', ''.'')');
  assert n <> d, 'gancho'; execute n;
  select valor into v from ajustes where clave = 'asistente_info';
  w := replace(v, 'La clase suelta cuesta $15.000', 'La clase suelta cuesta $16.000');
  w := replace(w, ' Martes y jueves, Rumba básica a las 5:00 pm.', '');
  w := regexp_replace(w, ' El jueves 29 de octubre son las clases de Halloween.*?no los inventes\.', '');
  w := regexp_replace(w, ' La Rumba básica \(martes y jueves, 5:00 pm\).*?desde cero\.', '');
  w := regexp_replace(w, ' A quien nunca ha bailado se le recomienda empezar por la Rumba básica\.', ' A quien nunca ha bailado se le recomienda empezar entre semana, a su ritmo.');
  w := w || ' Receso del 1 al 5 de enero de 2027: volvemos el miércoles 6 de enero.';
  assert w !~ '(15\.000|Halloween|básica)' and w like '%16.000%', 'info';
  update ajustes set valor = w where clave = 'asistente_info';
end $p$;
