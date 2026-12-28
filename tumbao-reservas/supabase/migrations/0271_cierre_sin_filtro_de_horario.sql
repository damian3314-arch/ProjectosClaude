-- 0271 · 27 dic 2026 (Damián): del 28 al 30 de diciembre la mensualidad reserva cualquier clase disponible, sin importar la hora de su
-- plan y sin tope por día. Solo manda el cupo (20). Se conserva únicamente el freno al doble clic: la MISMA clase no se reserva dos veces.
do $mig$
declare d text; n text;
begin
  d := pg_get_functiondef('public.tomar_cupo'::regproc);
  n := replace(d, '         and (c.fecha_hora at time zone ''America/Bogota'')::date = v_fecha
       order by (r.clase_id = p_clase_id) desc, r.created_at limit 1;
      if found and v_reserva.clase_id = p_clase_id then', '         and r.clase_id = p_clase_id
       order by r.created_at limit 1;
      if found then');
  assert n <> d, 'busqueda'; d := n;
  n := regexp_replace(d, '      elsif found then\s+return jsonb_build_object\(''ok'', false, ''error'', ''CAMBIO_YA_PEDIDO'',\s+''mensaje'', ''Ya tienes tu cupo reservado para ese día en la otra clase\.[^'']*''\);\s+end if;', '      end if;');
  assert n <> d, 'limite'; execute n;
end $mig$;
