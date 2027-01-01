# 003 · Reparto de carga, red y bots

| Tarea | Quién la hace |
|---|---|
| Dibujar, sonido, mapa | Cada teléfono, para sí |
| Mover a tu soldado o vehículo | Tu teléfono |
| Calcular tus impactos | Tu teléfono; el anfitrión valida |
| Simular bots | Repartidos según la potencia de cada uno |
| Vida, puntos, asientos, reapariciones | Anfitrión |

- REQ-003-1 [auto] 14 bytes por entidad; el estado completo entra en un paquete.
- REQ-003-2 [auto] Los lugares libres se llenan con bots; un humano que entra reemplaza a uno.
- REQ-003-3 [auto] Ningún teléfono simula más bots que su presupuesto, y el anfitrión carga menos que un par igual.
- REQ-003-4 [auto] Si un teléfono se va, sus bots pasan a otros.
- REQ-003-5 [auto] El anfitrión rechaza cadencia, alcance, arma, velocidad o dueño imposibles.
- REQ-003-6 [pendiente] Validar que no haya paredes entre tirador y blanco.
- REQ-003-7 [pendiente] Dificultad de bots elegible.
