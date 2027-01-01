-- 0300 · Las ideas que habían salido vuelven dentro de los cuatro objetivos (Damián, 1 ene 2027). Nada se borra.
alter table public.plan_objetivos add column if not exists activo boolean not null default true;
do $$ declare n int; f text; a text; begin
  update plan_objetivos set activo = false where orden in (11, 12, 13, 14, 15, 16, 18);
  update plan_objetivos set nombre = 'Campañas aparte para cada fecha especial', activo = true where orden = 12;
  update plan_objetivos set nombre = 'Noches Tumbao y clases especiales' where orden = 4;
  update plan_pasos set activo = true, motivo = null, objetivo = 2, texto = 'Decidir qué gana quien trae a una amiga: un invitado al mes con la mensualidad', hecho_at = now(), hecho_por = 'Damián' where id = 1;
  update plan_pasos p set activo = true, motivo = null, objetivo = 4, texto = v.t, fecha = v.f, quien = v.q from (values
    (8, 'Clase especial del 8 de marzo: música, decoración y tema', date '2027-02-22', 'Tania'),
    (9, 'Clase especial del Día de la Danza (29 de abril): confirmar profes', date '2027-04-05', 'Tania'),
    (10, 'Clase especial del Día de la Madre: música y decoración', date '2027-04-19', 'Tania'),
    (16, 'Clase especial de Halloween: disfraces y decoración', date '2027-10-04', 'Tania'),
    (14, 'Invitar a tres empresas a la primera Noche, o a una mañana de bienestar', date '2027-02-16', 'Damián')) v(i, t, f, q) where p.id = v.i;
  get diagnostics n = row_count; if n <> 5 then raise exception 'pasos: %', n; end if;
  insert into plan_pasos (mes, fecha, texto, quien, objetivo) select to_char(x, 'YYYY-MM'), x, t, q, o from (values
    (1, date '2027-01-06', 'Atender cada día los grupos de WhatsApp de cada horario y el canal', 'Tania'),
    (1, date '2027-01-06', 'Marcar en el tablero del salón los puestos apartados, al entrar', 'Recepción'),
    (1, date '2027-02-01', 'Decidir si va el iPad en recepción para escoger el puesto', 'Damián'),
    (4, date '2027-02-05', 'Poner el precio de la entrada a las clases especiales', 'Damián')) v(o, x, t, q) where not exists (select 1 from plan_pasos p where p.texto = v.t);
  f := pg_get_functiondef('public.radar_estudio()'::regprocedure); a := 'from plan_objetivos where tipo = ''fuera''';
  if position(a in f) = 0 then raise exception 'ancla'; end if;
  execute replace(f, a, a || ' and activo');
end $$;
