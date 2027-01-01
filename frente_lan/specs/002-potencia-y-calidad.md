# 002 · Potencia del teléfono y calidad automática

- REQ-002-1 [auto] Al abrir, cada teléfono mide CPU, núcleos y memoria y obtiene un puntaje.
- REQ-002-2 [auto] Del puntaje del anfitrión salen máximo de jugadores (2–16), combatientes (6–32) y frecuencia de red (15–30/s).
- REQ-002-3 [auto] Más potencia nunca da límites menores; con menos de 3 GB de RAM, 6 jugadores como máximo.
- REQ-002-4 [auto] Cada teléfono ajusta solo su calidad: sube mientras sostiene los fps, baja si no puede y no oscila.
- REQ-002-5 [manual] 60 fps sostenidos en gama media y 30 o más en gama baja, durante 10 minutos.
- REQ-002-6 [pendiente] Calibrar la referencia de 1000 puntos con teléfonos reales.
- REQ-002-7 [pendiente] Considerar batería y temperatura al elegir anfitrión.

**Diseño.** Niveles 0–3 (sombras, antialias, brillo) más escala de resolución de 0,55 a 1. La calidad es local: un teléfono potente se ve mejor aunque el anfitrión sea otro. Si el anfitrión va lento, quita bots de a dos.

**Aviso.** La referencia de 1000 puntos es una estimación. Hasta cumplir REQ-002-6, los límites son provisorios.
