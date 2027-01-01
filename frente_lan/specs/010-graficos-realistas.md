# 010 · Gráficos realistas

Meta: que se vea como un juego de guerra moderno sin dejar afuera a los teléfonos modestos.

- REQ-010-1 [auto] Todo material fotográfico trae color, relieve y oclusión/rugosidad, comprimidos para GPU y con mipmaps.
- REQ-010-2 [auto] Cada arma tiene silueta propia con boca, apoyo de mano izquierda y mira definidos, y menos de 9000 triángulos.
- REQ-010-3 [auto] Los detalles decorativos no cambian colisiones ni caminos: nunca tapan una zona de aparición.
- REQ-010-4 [auto] Los dos brazos alcanzan el arma: la palma queda a menos de 4 cm del punto de agarre.
- REQ-010-5 [manual] Soldados con piernas que siguen el rumbo, torso que sigue la mira y caída al morir.
- REQ-010-6 [manual] El sol coincide con el del cielo fotográfico y las sombras caen del lado correcto.
- REQ-010-7 [manual] En un teléfono de gama media se sostienen 30 fps o más con calidad automática.
- REQ-010-8 [pendiente] Reflejos locales y oclusión ambiental precalculada en interiores.

## Decisiones
- Un solo muestreo por textura proyectado por cara (`surface.gdshader`) en lugar de triplanar: un tercio de lecturas.
- El mapa se sigue generando por semilla en cada teléfono: la mejora gráfica no agrega tráfico de red.
- Luces de fogonazo y chispas solo en calidad media o superior.
