# 001 · Sala LAN y elección de anfitrión

Todos abren el juego en la misma Wi-Fi (o el hotspot de un teléfono), se ven en una lista y alguien toca EMPEZAR.

- REQ-001-1 [auto] Los teléfonos se encuentran solos, sin escribir direcciones.
- REQ-001-2 [auto] Si uno toca EMPEZAR, todos los de la sala entran a la misma partida.
- REQ-001-3 [auto] El anfitrión es el de mayor puntaje medido; los empates se resuelven igual en todos.
- REQ-001-4 [auto] Si el elegido no abre la partida, se elige al siguiente.
- REQ-001-5 [auto] Quien llega tarde entra a la partida en curso y recibe el estado completo.
- REQ-001-6 [auto] Paquetes ajenos, rotos o gigantes se ignoran.
- REQ-001-7 [auto] Si el anfitrión se cae, el resto elige otro y empieza una partida nueva.
- REQ-001-8 [manual] Android y iPhone se ven entre sí.
- REQ-001-9 [pendiente] Al caer el anfitrión se conservan puntaje y posiciones.

**Diseño.** UDP 47800: broadcast más barrido unicast de la red /24. El barrido existe porque iOS bloquea broadcast/multicast sin un permiso que otorga Apple. Partida por ENet (UDP 47900). Límite: las redes de invitados con "aislamiento de clientes" impiden que los teléfonos se vean; la salida es usar un hotspot.
