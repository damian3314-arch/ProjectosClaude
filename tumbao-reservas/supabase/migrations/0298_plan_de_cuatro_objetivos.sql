-- 0298 · El plan 2027 en cuatro objetivos (Damián, 1 ene 2027: «de 3 a 4 objetivos, con su KPI y su backlog…
-- saber qué no vamos a hacer»). Aditiva: nada se borra. Los pasos que salen quedan con activo = false y su motivo.
-- Revertir: update plan_pasos set activo = true where motivo like '0298%'; los meses anteriores están en la 0294.
create table if not exists public.plan_objetivos (
  orden int primary key, tipo text not null check (tipo in ('objetivo', 'prueba', 'fuera')), nombre text not null,
  detalle text, kpi text, base int, meta int, unidad text, plazo text, medida text, van_manual int not null default 0);
alter table public.plan_objetivos enable row level security;
revoke all on public.plan_objetivos from public, anon, authenticated;
alter table public.plan_pasos add column if not exists objetivo int references public.plan_objetivos(orden);
alter table public.plan_pasos add column if not exists activo boolean not null default true;
alter table public.plan_pasos add column if not exists motivo text;

insert into public.plan_objetivos (orden, tipo, nombre, detalle, kpi, base, meta, unidad, plazo, medida) values
 (1, 'objetivo', 'Que se queden', 'Quien ya baila con nosotros, sigue.', 'renovación de mensualidades', 38, 65, '%', 'en junio', 'renovacion'),
 (2, 'objetivo', '70 mensualidades al mes', 'Es lo que sostiene los 16 millones, junto a 300 clases sueltas y 22 tiqueteras.', 'mensualidades vendidas en el mes', 33, 70, '', 'desde marzo', 'mensualidades'),
 (3, 'objetivo', 'Camiseta Tumbao', 'Una preventa, una entrega. Sin inventario.', 'camisetas pagadas en preventa', 0, 40, '', 'el 22 de febrero', 'camisetas'),
 (4, 'objetivo', 'Noches Tumbao', 'Tres en el año: marzo, julio y el aniversario en septiembre.', 'noches llenas y sin perder plata', 0, 3, '', 'en septiembre', 'manual'),
 (5, 'prueba', 'Clase «Desde cero»', 'Cuatro sábados a las 9 am, paso básico y despacio, al precio de siempre. Se queda si al menos 45 de cada 100 nuevas vuelven en 14 días y la clase no baja de 11 personas.', null, null, null, null, 'del 16 de enero al 6 de febrero', null),
 (11, 'fuera', 'Tumbao en tu empresa', null, null, null, null, null, null, null),
 (12, 'fuera', 'Campañas de madres, parejas y Mes de la mujer', null, null, null, null, null, null, null),
 (13, 'fuera', 'Evento del Día de la Danza', null, null, null, null, null, null, null),
 (14, 'fuera', 'Campaña de Halloween', null, null, null, null, null, null, null),
 (15, 'fuera', 'Reto de 21 días y tribus', null, null, null, null, null, null, null),
 (16, 'fuera', 'Premio por traer a una amiga', null, null, null, null, null, null, null),
 (17, 'fuera', 'Bonos de regalo y pase de fin de año', null, null, null, null, null, null, null),
 (18, 'fuera', 'Escoger el puesto en la página', null, null, null, null, null, null, null)
on conflict (orden) do nothing;

do $$ declare n int; begin
  update plan_pasos set objetivo = 1 where id in (2, 3, 6, 19, 20, 21);
  update plan_pasos set objetivo = 3 where id in (5, 7);
  update plan_pasos set objetivo = 4 where id in (4, 12, 13, 15);
  update plan_pasos set texto = 'Poner lugar, DJ y precio del boleto de la primera Noche (propuesta: sábado 13 de marzo)' where id = 4;
  update plan_pasos set texto = 'Noche de aniversario: lugar y presupuesto (propuesta: sábado 18 de septiembre)' where id = 12;
  update plan_pasos set texto = 'Abrir los boletos de la Noche de aniversario' where id = 15;
  update plan_pasos set activo = false, motivo = '0298: fuera del plan de cuatro objetivos' where id in (1, 8, 9, 10, 11, 14, 16, 17, 18) and hecho_at is null;
  get diagnostics n = row_count;
  if n <> 9 then raise exception 'se esperaban 9 pasos fuera, van %', n; end if;
  insert into plan_pasos (mes, fecha, texto, quien, objetivo)
  select to_char(f, 'YYYY-MM'), f, t, q, o from (values
   (1, date '2027-01-06', 'Marcar la asistencia de todas al llegar, también las de mensualidad', 'Tania'),
   (1, date '2027-04-05', 'Revisar: la renovación debe ir en 50 %. Si no, cambiar lo que se hace', 'Damián'),
   (1, date '2027-07-01', 'Revisar: la renovación debe estar en 65 %', 'Damián'),
   (2, date '2027-01-12', 'Contar en clase que con 9 clases o más al mes conviene la mensualidad', 'Tania'),
   (2, date '2027-02-01', 'Cierre de enero: la meta eran 45 mensualidades', 'Damián'),
   (2, date '2027-03-01', 'Cierre de febrero: la meta eran 58 mensualidades', 'Damián'),
   (2, date '2027-03-15', 'Semana de renovar antes de Semana Santa', 'Tania'),
   (2, date '2027-04-01', 'Cierre de marzo: la meta eran 70. Desde aquí, sostenerlas', 'Damián'),
   (2, date '2027-11-02', 'Renovar temprano para que diciembre no se caiga', 'Tania'),
   (3, date '2027-02-05', 'Hacer una compra real de prueba', 'Damián'),
   (3, date '2027-02-22', 'Cerrar la preventa y mandar a hacer las camisetas', 'Damián'),
   (3, date '2027-03-13', 'Entregarlas en la primera Noche Tumbao', 'Tania'),
   (4, date '2027-02-15', 'Abrir los boletos de la primera Noche', 'Damián'),
   (4, date '2027-03-30', 'Revisar: ¿se llenó, dejó plata y cuántas nuevas volvieron? Con eso se decide la segunda', 'Damián'),
   (4, date '2027-06-01', 'Poner fecha, DJ y boletos de la segunda Noche (propuesta: sábado 17 de julio)', 'Damián'),
   (5, date '2027-01-13', 'Confirmar al profe de la clase «Desde cero»', 'Tania'),
   (5, date '2027-01-16', 'Primera clase «Desde cero», sábado 9 am', 'Tania'),
   (5, date '2027-02-22', 'Decidir con los datos: se queda o se acaba', 'Damián'),
   (5, date '2027-03-01', 'Escoger la segunda prueba: mover el horario más flojo', 'Damián')) v(o, f, t, q)
  where not exists (select 1 from plan_pasos p where p.texto = v.t);
  if exists (select 1 from plan_pasos where activo and objetivo is null) then raise exception 'quedó un paso sin objetivo'; end if;

  update plan_meses m set campana = v.c, que = v.q, numero = v.n, meta = v.k, medida = v.d from (values
   ('2027-01', 'Esta hora es mía', '10 clases en 30 días, y tres embajadores que reciben a los nuevos.', '45 mensualidades', 45, 'mensualidades'),
   ('2027-02', 'Camiseta Tumbao', 'Preventa del 8 al 22. La entrega es en la primera Noche.', '40 camisetas', 40, null),
   ('2027-03', 'Primera Noche Tumbao', 'La Noche, y renovar antes de Semana Santa.', '70 mensualidades', 70, 'mensualidades'),
   ('2027-04', 'Que se queden', 'Revisar qué funcionó en el primer trimestre y seguir solo con eso.', '50 % de renovación', 50, 'renovacion'),
   ('2027-05', 'Que se queden', 'Sin campaña nueva: recibir bien, marcar asistencia y renovar.', '70 mensualidades', 70, 'mensualidades'),
   ('2027-06', 'Que se queden', 'Renovar antes de las vacaciones.', '65 % de renovación', 65, 'renovacion'),
   ('2027-07', 'Segunda Noche Tumbao', 'Si la primera se llenó y dejó plata.', '300 clases sueltas', 300, 'sueltas'),
   ('2027-08', 'Boletos del aniversario', 'Vender la Noche de aniversario con un mes de anticipación.', '70 mensualidades', 70, 'mensualidades'),
   ('2027-09', 'Noche de aniversario', 'La tercera Noche del año. En 2026 la venta cayó desde este mes.', '70 mensualidades', 70, 'mensualidades'),
   ('2027-10', 'Que se queden', 'Sin campaña nueva: cuidar a quien llegó con el aniversario.', '65 % de renovación', 65, 'renovacion'),
   ('2027-11', 'Renovar temprano', 'Que diciembre arranque con la gente ya renovada.', '70 mensualidades', 70, 'mensualidades'),
   ('2027-12', 'Cerrar y escoger', 'Cuidar la renovación y escoger los objetivos de 2028.', '65 % de renovación', 65, 'renovacion')) v(m, c, q, n, k, d)
   where m.mes = v.m;
  get diagnostics n = row_count; if n <> 12 then raise exception 'meses: %', n; end if;
end $$;

do $$ declare f text := pg_get_functiondef('public.radar_estudio()'::regprocedure); a text; b text; begin
  a := 'from plan_pasos where hecho_at is null order by fecha, id limit 4';
  if position(a in f) = 0 then raise exception 'ancla 1'; end if;
  f := replace(f, a, 'from plan_pasos where hecho_at is null and activo order by fecha, id limit 4');
  a := '''sigue'', (select jsonb_build_object(''mes'', mes, ''campana'', campana) from plan_meses where mes > v_mes order by mes limit 1));';
  if position(a in f) = 0 then raise exception 'ancla 2'; end if;
  b := a || $x$
  -- 0298: los cuatro objetivos, la prueba y lo que no va
  v_plan := v_plan || jsonb_build_object(
    'objetivos', (select jsonb_agg(jsonb_build_object('orden', o.orden, 'tipo', o.tipo, 'nombre', o.nombre, 'detalle', o.detalle, 'kpi', o.kpi, 'base', o.base, 'meta', o.meta, 'unidad', o.unidad, 'plazo', o.plazo,
        'van', case o.medida when 'renovacion' then (v_x#>>'{renovacion,pct}')::int when 'mensualidades' then coalesce((v_v->>'mensualidades_n')::int, 0)
          when 'camisetas' then (select count(*) from camisetas_pedidos where pagado_en is not null) when 'manual' then o.van_manual end,
        'pasos', (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'fecha', p.fecha, 'texto', p.texto, 'quien', p.quien, 'tarde', p.fecha < v_hoy) order by p.fecha, p.id), '[]'::jsonb)
                    from plan_pasos p where p.objetivo = o.orden and p.activo and p.hecho_at is null)) order by o.orden)
      from plan_objetivos o where o.tipo in ('objetivo', 'prueba')),
    'fuera', (select jsonb_agg(nombre order by orden) from plan_objetivos where tipo = 'fuera'));$x$;
  execute replace(f, a, b);
end $$;
