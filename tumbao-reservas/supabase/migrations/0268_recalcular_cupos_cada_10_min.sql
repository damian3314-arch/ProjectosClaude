-- 0268 · 27 dic 2026. Al cambiarse alguien de clase, el cupo de la clase nueva
-- solo bajaba con la siguiente importación de AdminGym: mientras tanto se ofrecía un puesto de más.
select cron.schedule('tumbao-recalcular-cupos', '*/10 * * * *', $$select public.recalcular_cupos()$$);
