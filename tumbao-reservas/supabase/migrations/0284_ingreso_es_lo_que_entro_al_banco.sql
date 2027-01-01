-- 29 dic (Damián): «El extracto suma 6.588.000 y en la página me sale 5.888.000».
-- El panel sumaba clases asistidas + ventas apuntadas en caja, no la plata que entró. Desde el 1 dic 2026 el ingreso es:
-- depósitos de Bancolombia por la fecha en que entraron + efectivo apuntado en caja. Lo de Wompi cuenta cuando llega al banco.
-- La cuenta vieja queda en ventas_registradas() (es la de la tirilla de cierre, que no cambia).
-- Para volver atrás: update ajustes set valor = '2099-01-01' where clave = 'ingreso_por_banco_desde'
insert into ajustes (clave, valor, nota) values
 ('ingreso_por_banco_desde', '2026-12-01', 'Desde este día el ingreso del panel es banco + efectivo (comprobado contra el extracto del 1 al 28 dic 2026).')
on conflict (clave) do nothing;

do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.ventas_entre(date,date)'::regprocedure);
  assert position('ventas_registradas' in d) = 0, 'ya aplicada';
  n := replace(d, 'FUNCTION public.ventas_entre(', 'FUNCTION public.ventas_registradas(');
  assert n <> d, 'v1'; execute n;
end $mig$;
revoke all on function public.ventas_registradas(date, date) from public, anon, authenticated;
grant execute on function public.ventas_registradas(date, date) to service_role;

create or replace function public.ventas_entre(p_desde date, p_hasta date) returns jsonb
language plpgsql stable set search_path to 'public', 'extensions', 'pg_temp' as $f$
declare
  v jsonb := ventas_registradas(p_desde, p_hasta);
  v_corte date := coalesce(nullif((select valor from ajustes where clave = 'ingreso_por_banco_desde'), '')::date, date '2099-01-01');
  v_ini date; v_antes bigint := 0; v_banco bigint; v_efe bigint; v_wompi bigint; v_ing bigint;
begin
  if p_hasta < v_corte then return v; end if;
  v_ini := greatest(p_desde, v_corte);
  if p_desde < v_corte then v_antes := (ventas_registradas(p_desde, v_corte - 1)->>'ingreso_cop')::bigint; end if;
  select coalesce(sum(valor_cop), 0) into v_banco from pagos
   where banco = 'bancolombia' and fusionado_en is null
     and fecha_pago >= v_ini::timestamp at time zone 'America/Bogota' and fecha_pago < (p_hasta + 1)::timestamp at time zone 'America/Bogota';
  select coalesce(sum(valor_cop), 0) into v_efe from caja_movimientos
   where dia between v_ini and p_hasta and not anulado and sentido = 'ingreso' and medio = 'efectivo';
  -- pagado por Wompi después de su última consignación: todavía no está en el banco y no se suma
  select coalesce(sum(valor_cop), 0) into v_wompi from pagos
   where banco = 'wompi' and fusionado_en is null and coalesce(remitente, '') !~* 'ignorar'
     and fecha_pago >= v_ini::timestamp at time zone 'America/Bogota' and fecha_pago < (p_hasta + 1)::timestamp at time zone 'America/Bogota'
     and fecha_pago > coalesce((select max(b.fecha_pago) from pagos b where b.banco = 'bancolombia' and b.remitente ~* '^wompi'), '-infinity'::timestamptz);
  v_ing := v_antes + v_banco + v_efe;
  return v || jsonb_build_object('ingreso_cop', v_ing, 'queda_cop', v_ing - (v->>'egreso_cop')::bigint,
    'banco_cop', v_banco, 'efectivo_cop', v_efe, 'wompi_por_llegar_cop', v_wompi, 'registrado_cop', (v->>'ingreso_cop')::bigint);
end $f$;
revoke all on function public.ventas_entre(date, date) from public, anon, authenticated;
grant execute on function public.ventas_entre(date, date) to service_role;

do $mig$
declare d text; n text; v_n int;
begin
  -- el informe del día sigue siendo el del cierre (sus partes tienen que sumar el total); el del mes, banco + efectivo
  d := pg_get_functiondef('public.tablero_tumbao'::regproc);
  n := replace(d, 'v_hoy := ventas_entre(d, d);', 'v_hoy := ventas_registradas(d, d);');
  assert n <> d, 't1'; d := n;
  n := replace(d, 'avg((ventas_entre(x, x)', 'avg((ventas_registradas(x, x)');
  assert n <> d, 't2'; execute n;

  d := pg_get_functiondef('public.admin_tesoreria'::regproc);
  n := replace(d, 'elsif v_dias_caja > 0 then', 'elsif v_dias_caja > 0 and v_ent->>''banco_cop'' is null then');
  assert n <> d, 's1'; execute n;

  -- cuatro tiqueteras pagadas por la página (el depósito está en el banco y la tiquetera confirmada) que se anularon en caja por error
  update caja_movimientos m set anulado = false, pago_id = t.pago_id,
         nota = m.nota || ' · Reactivado el 29 dic: el depósito sí entró al banco. Se había anulado con el motivo «' || m.anulado_motivo || '».',
         anulado_motivo = null, anulado_at = null, anulado_por = null
    from tiqueteras t join pagos p on p.id = t.pago_id
   where m.tiquetera_id = t.id and m.anulado and m.concepto = 'tiquetera' and t.estado = 'confirmada' and p.valor_cop = m.valor_cop
     and t.codigo in ('ADMD6H', '55XWDV', 'AAFFT6', '37WPZS')
     and not exists (select 1 from caja_movimientos o where o.pago_id = t.pago_id and not o.anulado);
  get diagnostics v_n = row_count;
  assert v_n = 4, 'tiqueteras ' || v_n;

  -- control contra el extracto del 1 al 28 de diciembre: 167 depósitos, $6.588.225
  assert (ventas_entre('2026-12-01', '2026-12-28')->>'banco_cop')::bigint = 6588225, 'banco';
  assert (ventas_entre('2026-11-01', '2026-11-30')->>'ingreso_cop')::bigint = (ventas_registradas('2026-11-01', '2026-11-30')->>'ingreso_cop')::bigint, 'nov';
end $mig$;
