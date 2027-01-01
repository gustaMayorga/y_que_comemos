# 008 · Disparos realistas

Las armas reales se describen por su **munición**, no por un número inventado. Los nombres son genéricos: no usamos marcas.

| Arma | Munición | Velocidad inicial | Cadencia | Cargador |
|---|---|---|---|---|
| Fusil de asalto | 5,56×45 mm | 900 m/s | 800/min | 30 |
| Subfusil | 9×19 mm | 400 m/s | 800/min | 30 |
| Escopeta | Cal. 12, 9 postas 00 | 400 m/s | 75/min | 7 |
| Fusil de precisión | 7,62×51 mm | 800 m/s | 50/min | 10 |
| Pistola | 9×19 mm | 375 m/s | 420/min (semi) | 17 |
| Ametralladora ligera | 5,56×45 mm | 915 m/s | 800/min | 100 |
| Ametralladora montada | 12,7×99 mm | 890 m/s | 550/min | 100 |

Son valores típicos publicados para cada calibre, redondeados. El rozamiento es un modelo simple (v decae exponencialmente con la distancia) ajustado a esas municiones. Cadencias manuales, recargas y daño son decisiones de juego. Cohete y cañón van más lentos que en la realidad para que se puedan ver y esquivar.

- REQ-008-1 [auto] La bala viaja: tarda en llegar, pierde velocidad y cae por gravedad.
- REQ-008-2 [auto] El daño baja con la energía que le queda a la bala.
- REQ-008-3 [auto] Cabeza, torso y piernas reciben distinto daño; lo decide el anfitrión.
- REQ-008-4 [auto] Retroceso propio de cada arma; apuntar reduce la dispersión.
- REQ-008-5 [auto] Recargar con una bala en recámara es más rápido y suma una.
- REQ-008-6 [auto] El sonido lejano llega tarde (343 m/s); la bala supersónica se oye pasar antes que el disparo.
- REQ-008-7 [auto] Los bots compensan caída y movimiento del blanco.
- REQ-008-8 [manual] Fogonazo, humo, casquillos, trazadoras y marcas de impacto se ven creíbles.
- REQ-008-9 [pendiente] Balas que atraviesan madera y chapa fina.
