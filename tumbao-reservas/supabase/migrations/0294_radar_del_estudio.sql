-- 0294 (1 ene 2027, Damián): «el panel que muestre lo que se nos está escapando», no a quién escribirle: de escribir se encarga Timba.
-- Plan anual con sus pasos, fechas para una clase especial, ideas de otros estudios y un radar calculado con los datos.
-- Solo suma tablas y funciones. Revertir: el panel deja de pedir `admin_radar`; las tablas no afectan nada más.
create table if not exists public.plan_meses (
  mes text primary key, campana text not null, que text not null, numero text not null, meta int, medida text);
create table if not exists public.plan_pasos (
  id bigint generated always as identity primary key, mes text not null references plan_meses(mes),
  fecha date not null, texto text not null, quien text not null, hecho_at timestamptz, hecho_por text, unique (mes, texto));
create table if not exists public.fechas_especiales (fecha date primary key, nombre text not null, idea text not null);
create table if not exists public.ideas_estudio (
  id bigint generated always as identity primary key, titulo text not null unique, que_pasa text not null, en_tumbao text not null,
  fuente text, url text, agregada date not null default current_date, activa boolean not null default true);
alter table plan_meses enable row level security; alter table plan_pasos enable row level security;
alter table fechas_especiales enable row level security; alter table ideas_estudio enable row level security;
revoke all on plan_meses, plan_pasos, fechas_especiales, ideas_estudio from anon, authenticated;

insert into plan_meses values
('2027-01','Volver a bailar','Reto de 21 días y tres tribus piloto que bailan en el mismo horario.','45 mensualidades',45,'mensualidades'),
('2027-02','Camiseta Tumbao','Preventa de la camiseta y estreno en la primera Noche Tumbao.','40 camisetas',40,null),
('2027-03','Mes de la mujer','8 de marzo: clase para venir con una amiga. Vender antes de Semana Santa.','70 mensualidades',70,'mensualidades'),
('2027-04','Día de la Danza','29 de abril: clase abierta con todos los profes.','30 personas nuevas',30,'nuevas'),
('2027-05','Madres y parejas','Baila con tu mamá y, después, un especial de parejas.','30 parejas',30,null),
('2027-06','Mitad de año','Segundo Reto de 21 días, antes de vacaciones.','65 % de renovación',65,'renovacion'),
('2027-07','Vacaciones en la pista','Segunda Noche Tumbao e ideas de la gente para el aniversario.','330 clases sueltas',330,'sueltas'),
('2027-08','Tumbao en tu empresa','Tres empresas y los boletos del aniversario.','1 empresa firmada',1,null),
('2027-09','Aniversario Tumbao','La fiesta grande del año y tres TikTok por semana.','100 personas en la fiesta',100,null),
('2027-10','Halloween','Semana de disfraces y reto entre tribus.','300 clases sueltas',300,'sueltas'),
('2027-11','Pase de fin de año','Renovar temprano y armar diciembre con tiquetera.','30 tiqueteras',30,'tiqueteras'),
('2027-12','Regala Tumbao','Bonos de regalo y el plan de enero listo.','40 renovaciones',40,null)
on conflict do nothing;
insert into plan_pasos (mes, fecha, texto, quien) values
('2027-01','2027-01-08','Decidir si va el Reto de 21 días y qué gana quien trae a una amiga','Damián'),
('2027-01','2027-01-08','Elegir a las capitanas de las tres tribus piloto','Tania'),
('2027-01','2027-01-12','Arranca el Reto de 21 días (el lunes 11 es festivo)','Tania'),
('2027-01','2027-01-22','Poner fecha, DJ y precio del boleto de la primera Noche Tumbao','Damián'),
('2027-02','2027-01-29','Tener las fotos y el precio de la camiseta','Damián'),
('2027-02','2027-02-02','Comparar a las tribus con el resto: quién vino más y quién renovó','Tania'),
('2027-02','2027-02-08','Abrir la preventa de la camiseta','Damián'),
('2027-03','2027-02-22','Armar la clase del 8 de marzo para venir con una amiga','Tania'),
('2027-04','2027-04-05','Confirmar a los profes de la clase abierta del 29 de abril','Tania'),
('2027-05','2027-04-19','Definir la clase con mamá y el especial de parejas','Damián'),
('2027-06','2027-05-31','Preparar el segundo Reto de 21 días','Tania'),
('2027-09','2027-06-15','Aniversario: fecha, lugar y presupuesto','Damián'),
('2027-07','2027-07-05','Preguntarle a la gente cómo quiere el aniversario','Timba'),
('2027-08','2027-08-02','Visitar tres empresas','Damián'),
('2027-09','2027-08-16','Abrir los boletos del aniversario','Damián'),
('2027-10','2027-10-04','Anunciar la semana de disfraces','Tania'),
('2027-11','2027-11-02','Preparar el pase de fin de año','Damián'),
('2027-12','2027-12-01','Tener listos los bonos de regalo','Damián')
on conflict do nothing;
insert into fechas_especiales values
('2027-01-06','Regreso a clases','La primera canción del año la escogen ellas: una votación rápida al llegar.'),
('2027-02-06','Sábado de Carnaval de Barranquilla','Clase de cumbia, mapalé y champeta. Que vengan con flores o antifaz.'),
('2027-02-13','Víspera de San Valentín','Clase de bachata y salsa para venir con alguien.'),
('2027-03-08','Día de la Mujer','Clase para venir con una amiga. Cae lunes.'),
('2027-04-07','Día Mundial de la Salud','«Baila pa'' sanar»: invitar a un profesional de salud cinco minutos antes de la clase.'),
('2027-04-29','Día Internacional de la Danza','Clase abierta con todos los profes. Cae jueves.'),
('2027-05-08','Sábado antes del Día de la Madre','Baila con tu mamá.'),
('2027-06-19','Sábado antes del Día del Padre','Clase en familia, con salsa de la vieja guardia.'),
('2027-09-18','Amor y Amistad','Ven con tu amiga o con tu pareja.'),
('2027-10-30','Sábado de Halloween','Clase con disfraz y premio al mejor grupo.'),
('2027-12-11','Arranca la temporada decembrina','Clase de clásicos bailables de diciembre.')
on conflict do nothing;
insert into ideas_estudio (titulo, que_pasa, en_tumbao, fuente, url) values
('Clases con tema','Una hora de un solo artista o de los 2000 está llenando listas de espera en otros estudios.','Un sábado al mes con tema: noche de Karol G, salsa vieja guardia o reguetón de los 2000.','Inspire360','https://www.inspire360.com/blog/dance-cardio-is-back-why-dance-fitness-is-dominating-schedules-again'),
('Celebrar cada logro','Los estudios que retienen reconocen desde la primera clase hasta la número 100.','Que el profe nombre en voz alta a quien cumple su clase 10, 20 o 50. Cuesta cero.','bsport','https://pro.bsport.io/blog/community-in-boutique-fitness-studios'),
('Líderes que salen del grupo','Los programas guiados por embajadoras volvieron al top 10 mundial de tendencias de 2027.','Las capitanas de las tribus son justo eso.','ACSM','https://www.acsm.org/2027-fitness-trends/'),
('Retos y competencias amistosas','Los eventos de competencia entraron este año a las 20 tendencias principales.','Reto de asistencia entre horarios: 7 am contra 6 pm contra 7 pm, con tablero a la vista.','ACSM','https://www.acsm.org/2027-fitness-trends/'),
('Bailar con técnica','Crecen las clases que mezclan ejercicio con aprender de verdad un paso.','Los primeros cinco minutos: un solo paso, despacio, para que nadie se pierda.','Rambert','https://rambert.org.uk/rambertplus/?p=8155'),
('Encuentros fuera de clase','Café, talleres o una salida: quien hace amigas en el estudio se queda.','Diez minutos de tinto al terminar la clase del sábado.','Mindbody','https://www.mindbodyonline.com/business/education/blog/6-ways-boost-your-community-and-increase-member-retention')
on conflict do nothing;

create or replace function public.radar_estudio()
returns jsonb language plpgsql stable security definer set search_path to 'public', 'pg_temp' as $f$
declare
  v_hoy date := (now() at time zone 'America/Bogota')::date; v_mes text := to_char((now() at time zone 'America/Bogota')::date, 'YYYY-MM');
  v_x jsonb := gerencia_extra(); v_v jsonb := ventas_entre(date_trunc('month', v_hoy)::date, v_hoy);
  v_obs jsonb := '[]'; v_plan jsonb; v_fechas jsonb; v_ideas jsonb; v_voz jsonb; v_cel jsonb; n int; m int; t text; a record; b record; v_van int; pm plan_meses;
begin
  -- 1. ¿vuelven a la segunda clase? primera clase hace 14 a 60 días
  with c as (select right(regexp_replace(r.telefono, '\D', '', 'g'), 10) tel, (c.fecha_hora at time zone 'America/Bogota')::date d
               from reservas r join clases c on c.id = r.clase_id where r.estado = 'confirmada' and c.fecha_hora < now() and coalesce(r.telefono, '') <> ''),
  p as (select tel, min(d) d1 from c group by tel)
  select count(*), count(*) filter (where exists (select 1 from c where c.tel = p.tel and c.d > p.d1 and c.d <= p.d1 + 14))
    into n, m from p where d1 between v_hoy - 60 and v_hoy - 14;
  if n >= 10 then
    v_obs := v_obs || jsonb_build_object('tipo', 'segunda', 'titulo', format('%s de cada 10 personas nuevas volvieron en 14 días', round(m * 10.0 / n)),
      'dato', format('%s de %s que vinieron por primera vez en los últimos dos meses. La meta es 45 %%.', m, n),
      'idea', 'Que el profe pregunte quién viene por primera vez y las ubique donde vean bien.');
  end if;
  -- 2. lo que se repite en los comentarios
  select count(*) into n from wa_opiniones where cerrada_at > now() - interval '60 days' and tipo in ('sugerencia', 'mixta', 'queja')
     and resumen ~* '(despacio|principiante|se perdi|cambiar de paso|explicar)';
  if n >= 2 then
    v_obs := v_obs || jsonb_build_object('tipo', 'repetido', 'titulo', format('%s personas nuevas pidieron lo mismo: ir más despacio', n),
      'dato', 'Se pierden cuando el paso cambia de repente. Lo dijeron en la encuesta después de su primera clase.',
      'idea', 'Un bloque para principiantes al empezar, o una clase básica al mes.');
  end if;
  -- 3. mensualidades sin una sola asistencia marcada
  select count(*), count(*) filter (where not exists (select 1 from asistencias s where s.marcada_at > now() - interval '30 days'
           and right(regexp_replace(coalesce(s.telefono, ''), '\D', '', 'g'), 10) = z.tel)) into n, m
    from (select distinct right(regexp_replace(celular, '\D', '', 'g'), 10) tel from membresias where v_hoy between inicio and fin and coalesce(celular, '') <> '') z;
  if n > 0 and m * 100 / n >= 20 then
    v_obs := v_obs || jsonb_build_object('tipo', 'asistencia', 'titulo', format('De %s con mensualidad, %s no tienen ninguna asistencia marcada', n, m),
      'dato', 'En los últimos 30 días. Hoy solo se marca a quien llega con reserva, y la mensualidad no reserva.',
      'idea', 'Marcarlas al llegar. Es la única forma de ver quién afloja antes de que se vaya.');
  end if;
  -- 4. renovación
  if (v_x#>>'{renovacion,avisadas}')::int >= 10 and (v_x#>>'{renovacion,pct}')::int < 65 then
    v_obs := v_obs || jsonb_build_object('tipo', 'renovacion', 'titulo', format('Renovó el %s %%; la meta es 65 %%', v_x#>>'{renovacion,pct}'),
      'dato', format('De %s personas con la mensualidad por vencer en las últimas 4 semanas, siguen %s.', v_x#>>'{renovacion,avisadas}', v_x#>>'{renovacion,siguieron}'),
      'idea', 'Preguntar en recepción, al que se despide, por qué no sigue. Una sola pregunta y anotarla.');
  end if;
  -- 5. la clase más fuerte y la más suave (clase suelta, mismo día y hora, al menos 4 clases en 60 días)
  for a in select dow, hora, round(avg(cupo_tomado), 1) prom, count(*) k, row_number() over (order by avg(cupo_tomado) desc) arriba, row_number() over (order by avg(cupo_tomado)) abajo
             from (select extract(isodow from c.fecha_hora at time zone 'America/Bogota')::int dow, ltrim(to_char(c.fecha_hora at time zone 'America/Bogota', 'HH12:MI'), '0')
                          || case when extract(hour from c.fecha_hora at time zone 'America/Bogota') < 12 then ' am' else ' pm' end hora, c.cupo_tomado
                     from clases c where c.activa and c.fecha_hora between now() - interval '60 days' and now()
                      and extract(hour from c.fecha_hora at time zone 'America/Bogota') <> 17) q
            group by dow, hora having count(*) >= 4 loop
    if a.arriba = 1 then b := a; end if;
    if a.abajo = 1 then t := format('%s %s', (array['lunes','martes','miércoles','jueves','viernes','sábado','domingo'])[a.dow], a.hora) || '|' || round(a.prom); end if;
  end loop;
  if b.hora is not null and t is not null then
    v_obs := v_obs || jsonb_build_object('tipo', 'horarios', 'titulo', format('El %s %s es tu clase suelta más llena', (array['lunes','martes','miércoles','jueves','viernes','sábado','domingo'])[b.dow], b.hora),
      'dato', format('Van %s personas en promedio. El %s van %s.', round(b.prom), split_part(t, '|', 1), split_part(t, '|', 2)),
      'idea', 'Mirar qué tiene esa clase (profe, música, hora) y probarlo un mes en la más suave.');
  end if;
  -- 6. festivos que se vienen
  select f.fecha into a from festivos f where f.fecha between v_hoy + 1 and v_hoy + 21 and extract(isodow from f.fecha) < 6
     and not exists (select 1 from festivos g where g.fecha = f.fecha - 1) order by 1 limit 1;
  if a.fecha is not null then
    v_obs := v_obs || jsonb_build_object('tipo', 'festivo', 'titulo', format('El %s %s es festivo', (array['lunes','martes','miércoles','jueves','viernes','sábado','domingo'])[extract(isodow from a.fecha)::int], extract(day from a.fecha)::int),
      'dato', 'Ese día no hay clases.', 'idea', 'Avisarlo en clase la semana antes y proponer otro horario esa semana.');
  end if;

  select * into pm from plan_meses where mes = v_mes;
  v_van := case pm.medida when 'mensualidades' then (v_v->>'mensualidades_n')::int when 'sueltas' then (v_v->>'personas')::int
    when 'tiqueteras' then (v_v->>'tiqueteras_n')::int when 'renovacion' then (v_x#>>'{renovacion,pct}')::int
    when 'nuevas' then (select count(*) from (select min(c.fecha_hora) f from reservas r join clases c on c.id = r.clase_id where r.estado = 'confirmada' and c.fecha_hora < now()
                          group by right(regexp_replace(coalesce(r.telefono, ''), '\D', '', 'g'), 10)) q where to_char(f at time zone 'America/Bogota', 'YYYY-MM') = v_mes) end;
  v_plan := jsonb_build_object('mes', v_mes, 'campana', pm.campana, 'que', pm.que, 'numero', pm.numero, 'meta', pm.meta, 'van', v_van,
    'pasos', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'fecha', fecha, 'texto', texto, 'quien', quien, 'tarde', fecha < v_hoy) order by fecha, id), '[]'::jsonb)
                from (select * from plan_pasos where hecho_at is null order by fecha, id limit 4) q),
    'hechos', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'texto', texto) order by hecho_at desc), '[]'::jsonb) from (select * from plan_pasos where hecho_at > now() - interval '14 days' order by hecho_at desc limit 3) q),
    'sigue', (select jsonb_build_object('mes', mes, 'campana', campana) from plan_meses where mes > v_mes order by mes limit 1));
  select coalesce(jsonb_agg(to_jsonb(q) order by fecha), '[]'::jsonb) into v_fechas from (select fecha, nombre, idea, fecha - v_hoy dias from fechas_especiales where fecha >= v_hoy order by fecha limit 3) q;
  -- dos ideas por semana, rotando
  select coalesce(jsonb_agg(to_jsonb(q)), '[]'::jsonb) into v_ideas from (
    select titulo, que_pasa, en_tumbao, fuente, url from (select i.*, row_number() over (order by id) - 1 pos, count(*) over () tot from ideas_estudio i where activa) z
     where tot <= 2 or pos in ((((v_hoy - date '2026-12-28') / 7) * 2) % tot, (((v_hoy - date '2026-12-28') / 7) * 2 + 1) % tot)) q;
  select jsonb_build_object(
    'para_mejorar', (select coalesce(jsonb_agg(jsonb_build_object('texto', resumen, 'cuando', (cerrada_at at time zone 'America/Bogota')::date, 'urgente', urgente) order by urgente desc, cerrada_at desc), '[]'::jsonb)
      from (select * from wa_opiniones where tipo in ('sugerencia', 'mixta', 'queja') and resumen is not null and cerrada_at > now() - interval '60 days' order by urgente desc, cerrada_at desc limit 4) q),
    'elogios', (select count(*) from wa_opiniones where tipo = 'elogio' and cerrada_at > now() - interval '60 days'),
    'elogio', (select resumen from wa_opiniones where tipo = 'elogio' and cerrada_at > now() - interval '60 days' and length(resumen) > 50 order by cerrada_at desc limit 1)) into v_voz;
  -- a quién celebrar en la clase: su próxima reserva es la número 10, 20, 30…
  with c as (select right(regexp_replace(r.telefono, '\D', '', 'g'), 10) tel, initcap(btrim(r.nombre)) nombre, c.fecha_hora f
               from reservas r join clases c on c.id = r.clase_id where r.estado = 'confirmada' and coalesce(r.telefono, '') <> '' and r.no_vino_at is null),
  p as (select tel, mode() within group (order by nombre) nombre, count(distinct f) filter (where f < now()) k, max(f) filter (where f < now()) ult from c group by tel)
  select coalesce(jsonb_agg(jsonb_build_object('nombre', nombre, 'clase', k + 1) order by k desc), '[]'::jsonb) into v_cel
    from (select * from p where k % 10 = 9 and ult > now() - interval '30 days' order by k desc limit 5) q;
  return jsonb_build_object('plan', v_plan, 'observaciones', v_obs, 'fechas', v_fechas, 'ideas', v_ideas, 'voz', v_voz, 'celebrar', v_cel);
end $f$;
revoke all on function public.radar_estudio() from public, anon, authenticated;
grant execute on function public.radar_estudio() to service_role;

create or replace function public.admin_plan_marcar(p_token text, p_id bigint, p_hecho boolean)
returns jsonb language plpgsql security definer set search_path to 'public', 'extensions', 'pg_temp' as $f$
declare v record;
begin
  select * into v from verificar_token_admin_rol(p_token);
  if v.id is null then return jsonb_build_object('ok', false, 'error', 'NO_AUTORIZADO'); end if;
  if v.rol = 'cajero' then return jsonb_build_object('ok', false, 'error', 'SIN_PERMISO', 'mensaje', 'Esta vista es del propietario y el administrador.'); end if;
  update plan_pasos set hecho_at = case when p_hecho then now() end, hecho_por = case when p_hecho then v.nombre end where id = p_id;
  if not found then return jsonb_build_object('ok', false, 'error', 'NO_EXISTE_PASO'); end if;
  return jsonb_build_object('ok', true);
end $f$;
revoke all on function public.admin_plan_marcar(text, bigint, boolean) from public, anon, authenticated;
grant execute on function public.admin_plan_marcar(text, bigint, boolean) to service_role;

do $p$ declare d text; n text; begin
  d := pg_get_functiondef('public.admin_gerencia(text)'::regprocedure);
  n := replace(d, 'jsonb_array_length(v_acc)) || v_extra;', 'jsonb_array_length(v_acc)) || v_extra || jsonb_build_object(''radar'', radar_estudio());');
  assert n <> d, 'radar'; d := n;
  -- fuera lo de ofrecerle un horario a quien no viene: de escribir se encarga Timba
  n := replace(d, 'if v_peor is not null and', 'if false and v_peor is not null and');
  assert n <> d, 'flojo'; execute n;
end $p$;
