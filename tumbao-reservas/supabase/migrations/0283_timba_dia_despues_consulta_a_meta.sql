do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.timba_dia_despues(boolean)'::regprocedure);
  -- mientras Meta no la apruebe, se le vuelve a preguntar; el siguiente intento (20 min después) ya la encuentra anotada
  n := replace(d, '    return jsonb_build_object(''ok'', true, ''nada'', ''Meta no ha aprobado la plantilla'');',
    '    perform net.http_get(url := ''https://tumbao-caja.damian3314.workers.dev/wa/plantillas'', timeout_milliseconds := 60000);
    return jsonb_build_object(''ok'', true, ''nada'', ''Meta no ha aprobado la plantilla'');');
  assert n <> d; execute n;
end $mig$;
