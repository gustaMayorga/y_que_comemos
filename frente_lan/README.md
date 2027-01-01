# Frente LAN

Juego de guerra en primera persona para jugar de celular a celular, sin internet. El teléfono más potente hace de anfitrión y los lugares libres se llenan con bots. Hecho en Godot 4.5.

## Jugar
1. Todos en la misma Wi-Fi o en el hotspot de un teléfono.
2. BUSCAR PARTIDA en cada uno; cuando estén todos en la lista, uno toca EMPEZAR.

En PC: WASD, mouse, clic izquierdo dispara, derecho apunta, E vehículo, Q cambia de arma, Tab abre el arsenal, R recarga, espacio/Ctrl sube/baja.

## Armas
Siete reales, con velocidad, caída, pérdida de energía y retroceso según su calibre ([specs/008](specs/008-balistica.md)), y nueve locas con munición limitada ([specs/009](specs/009-armas-locas.md)). Se eligen con ARSENAL.

## Generar la app
- **Android:** en Godot 4.5.1 con las plantillas de exportación, `godot --headless --path . --export-debug Android build/frente-lan.apk` (crear antes `build/`). Al instalar hay que permitir "orígenes desconocidos".
- **iPhone:** hace falta una Mac con Xcode y una cuenta de Apple. Completar `app_store_team_id` en `export_presets.cfg`, exportar el preset iOS y compilar desde Xcode. Con cuenta gratuita la app vence a los 7 días; TestFlight requiere la cuenta paga.

## Desarrollo
Las specs mandan: empezar por [specs/000-proceso.md](specs/000-proceso.md) y [specs/roadmap.md](specs/roadmap.md).

`GODOT=/ruta/a/godot tests/all.sh` corre todo: trazabilidad, reglas, multitoque y salas LAN con procesos reales.

| Carpeta | Contenido |
|---|---|
| `src/core` | Catálogo, medición de potencia, calidad |
| `src/net` | Descubrimiento, elección, transporte |
| `src/game` | Árbitro, mundo, soldados, vehículos, bots, mapas |
| `assets` | Soldado, texturas, cielos, sonidos y shaders ([créditos](CREDITOS.md)) |
| `tools` | Cómo se generaron esos recursos |
| `src/ui` | Menú y HUD táctil |

Opciones de prueba (después de `--`): `--auto --local --room=N --score=N --map=0|1 --tier=0..3 --pilot --ride=plane --quit=S --report=archivo`.
