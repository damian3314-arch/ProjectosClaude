-- 28 dic: quien reserva para un grupo de 5 vino UNA vez, no cinco, y se llama como el titular, no como un acompañante.
do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.ventas_perfil(text)'::regprocedure);
  n := replace(d, 'order by x.created_at desc))[1]), '' '', 1)) nombre,', 'order by x.created_at desc, (x.grupo_id is null or x.grupo_id = x.id) desc))[1]), '' '', 1)) nombre,');
  assert n <> d, 'p1'; d := n;
  n := replace(d, 'count(*) filter (where x.tipo = ''suelta'' and c.fecha_hora >= now() - interval ''30 days'' and c.fecha_hora < now()) v30,',
    'count(distinct x.clase_id) filter (where x.tipo = ''suelta'' and x.no_vino_at is null and x.reprogramada_a is null and c.fecha_hora >= now() - interval ''30 days'' and c.fecha_hora < now()) v30,
         coalesce((select max(g.k) from (select count(*) k from reservas y join clases yc on yc.id = y.clase_id
                     where y.estado = ''confirmada'' and right(regexp_replace(y.telefono, ''\D'', '''', ''g''), 10) = t
                       and yc.fecha_hora >= now() - interval ''45 days'' group by y.clase_id) g), 0) grupo,');
  assert n <> d, 'p2'; d := n;
  n := replace(d, 'count(*) filter (where c.fecha_hora < now()) total,', 'count(distinct x.clase_id) filter (where c.fecha_hora < now() and x.no_vino_at is null and x.reprogramada_a is null) total,');
  assert n <> d, 'p3'; d := n;
  n := replace(d, '''ultima_clase'', r.ultima,', '''ultima_clase'', r.ultima, ''vino_en_grupo_de'', case when r.grupo >= 2 then r.grupo end,');
  assert n <> d, 'p4'; execute n;

  d := pg_get_functiondef('public.ventas_candidatos'::regproc);
  n := replace(d, 'order by x.created_at desc))[1] n,', 'order by x.created_at desc, (x.grupo_id is null or x.grupo_id = x.id) desc))[1] n,');
  assert n <> d, 'c1'; d := n;
  n := replace(d, 'count(*) filter (where x.tipo = ''suelta'' and c.fecha_hora >= now() - interval ''30 days'') v30,', 'count(distinct x.clase_id) filter (where x.tipo = ''suelta'' and x.no_vino_at is null and x.reprogramada_a is null and c.fecha_hora >= now() - interval ''30 days'') v30,');
  assert n <> d, 'c2'; execute n;

  d := pg_get_functiondef('public.campana_publico_caliente'::regproc);
  n := replace(d, 'r.tipo::text tipo, c.fecha_hora f', 'r.tipo::text tipo, c.fecha_hora f, r.clase_id cid, (r.grupo_id is null or r.grupo_id = r.id) titular');
  assert n <> d, 'k1'; d := n;
  n := replace(d, 'and r.telefono is not null and c.fecha_hora < now()', 'and r.telefono is not null and r.no_vino_at is null and r.reprogramada_a is null and c.fecha_hora < now()');
  assert n <> d, 'k2'; d := n;
  n := replace(d, 'mode() within group (order by v.n) n, max(v.f) ult, count(*) v180,', 'coalesce(mode() within group (order by v.n) filter (where v.titular), min(v.n)) n, max(v.f) ult, count(distinct v.cid) v180,');
  assert n <> d, 'k3'; d := n;
  n := replace(d, 'count(*) filter (where v.tipo = ''suelta''', 'count(distinct v.cid) filter (where v.tipo = ''suelta''');
  assert n <> d, 'k4'; execute n;

  -- la segunda plantilla de apertura logra menos de la mitad de las respuestas (9 de 167 contra 95 de 767). Para volver: 'ventas_horario'
  update ajustes set valor = '' where clave = 'ventas_plantilla_b';
end $mig$;
