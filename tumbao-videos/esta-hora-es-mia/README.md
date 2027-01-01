# Esta hora es mía
Tres historias en video (1080×1920, 30 cuadros/s) y el carrusel, con bailarines dibujados por código y salsa original a 100 pulsos por minuto.
- `musica.py <1|2|3> salida.wav`: la música. `bailarin.js`: los bailarines y sus pasos. `escena.js`: las escenas y los textos.
- `node render.cjs <1|2|3> salida.mp4 musica.wav` saca un video; `node render.cjs carrusel <carpeta>` saca las 5 láminas.
- Los archivos finales están en `marketero/esta-hora-es-mia/`.
- Música vigente: `brass_heat.mp3` (ElevenLabs). Pásala a WAV de 44.100 Hz y `python3 montar_pista.py <1|2|3> brass_heat.wav salida.wav` empalma los compases de cada video. `musica.py` queda de repuesto y aporta reloj y palmas.
