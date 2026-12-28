-- 0272 · 28 dic 2026 (Damián): del 28 al 30 de diciembre el reparto pasa de 20/20 a 25 de clase suelta o tiquetera y 15 de mensualidad.
-- El total por clase sigue en 40. Para volver: cupo_miembros = 20, cupo_sueltas = 20.
update clases set cupo_miembros = 15, cupo_sueltas = 25
 where activa and cupo_miembros = 20 and cupo_sueltas = 20
   and fecha_hora >= '2026-12-28 05:00+00' and fecha_hora < '2026-12-31 05:00+00';
select recalcular_cupos();
