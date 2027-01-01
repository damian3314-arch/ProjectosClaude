-- 0296 (1 ene 2027, Damián: «el reto de 21 días está quemado»): la campaña de enero pasa a «Esta hora es mía», 12 clases en 30 días. Solo textos del plan.
update plan_meses set que = '«Esta hora es mía»: 12 clases en 30 días, y tres embajadores que reciben a los nuevos.' where mes = '2027-01';
update plan_pasos set texto = 'Aprobar el premio de «Esta hora es mía» y qué gana quien trae a una amiga'
 where mes = '2027-01' and hecho_at is null and texto = 'Decidir si va el Reto de 21 días y qué gana quien trae a una amiga';
update plan_pasos set texto = 'Arranca «Esta hora es mía» en clase: entregar tarjetas (el lunes 11 es festivo)'
 where mes = '2027-01' and hecho_at is null and texto = 'Arranca el Reto de 21 días (el lunes 11 es festivo)';
