-- 0232 · 12 dic (Damián): la campaña de prima debe decir que la mensualidad pasa a $140.000 el 1 de enero de 2027 y que se puede atrapar la
-- tarifa 2026 ($125.000) con 45 días de vigencia. Cambia la nota de precios_oficiales() (antes «No lo anuncies por tu cuenta»). Aplicada en vivo.
do $$ declare d text; n text; begin
select pg_get_functiondef('public.precios_oficiales()'::regprocedure) into d;
assert position('No lo anuncies por tu cuenta: dilo solo si te preguntan directamente.' in d) > 0, 'frase no encontrada';
n := replace(d, 'No lo anuncies por tu cuenta: dilo solo si te preguntan directamente.', 'Desde el 12 de diciembre (orden de la dueña) SÍ puedes decirlo, con calidez y sin asustar: cada año todo sube y hasta el 31 de diciembre se puede atrapar la tarifa 2026 de 125000 con 45 días de vigencia. No anuncies precio nuevo de la clase suelta: no está decidido.');
execute n;
assert position('Desde el 12 de diciembre' in pg_get_functiondef('public.precios_oficiales()'::regprocedure)) > 0, 'no quedó';
end $$;
