-- 0295 (1 ene 2027, Damián): piloto de un mes con tres embajadores, uno por horario. Reemplaza a las capitanas de tribu del plan.
-- Revertir: volver el texto del paso 2 a «Elegir a las capitanas de las tres tribus piloto» y marcar hechos los tres pasos nuevos.
update plan_pasos set texto = 'Elegir a los tres embajadores: 7 am, 6 pm y 7 pm'
 where mes = '2027-01' and hecho_at is null and texto = 'Elegir a las capitanas de las tres tribus piloto';
insert into plan_pasos (mes, fecha, texto, quien) values
('2027-01','2027-01-12','Empieza el piloto de embajadores: un mes','Tania'),
('2027-01','2027-01-26','Mitad del piloto: ¿reciben a los nuevos y ya hay videos?','Tania'),
('2027-02','2027-02-11','Cierre del piloto: decidir si se entrega la Tiquetera Embajador','Damián') on conflict do nothing;
update plan_meses set que = 'Reto de 21 días y tres embajadores, uno por horario, que reciben a los nuevos.' where mes = '2027-01';
update ideas_estudio set en_tumbao = 'Los tres embajadores de Tumbao son justo eso.' where titulo = 'Líderes que salen del grupo';
update plan_pasos set texto = 'Ver con datos si con embajador vuelven más nuevos a su segunda clase'
 where mes = '2027-02' and hecho_at is null and texto = 'Comparar a las tribus con el resto: quién vino más y quién renovó';
