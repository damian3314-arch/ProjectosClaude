-- 0244 · Especial navideño (Damián, 21 dic 2026): clase suelta a $12.000 el martes 22 (novena bailable), el miércoles 23 (remate navideño) y el jueves 24
-- de diciembre. Lunes 21 y el resto siguen en $15.000. Mismo mecanismo que la 0241: el precio está en cada clase (clases.precio_cop), la página lo cobra y
-- el cuadre (valor_reserva) lo lee igual. Ninguna reserva de esos días estaba pagada, así que no hubo nada que congelar.
-- También se apagó la clase de las 5:00 pm del martes 22 (la «Rumba básica» sin reservas que se había dejado abierta por error).
-- Reversible: precio_cop = 15000 en esas clases y activa = true en la de las 5 pm.
select 1;
