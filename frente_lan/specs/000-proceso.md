# 000 · Cómo trabajamos (spec-driven)

1. **Spec primero.** Todo cambio de comportamiento empieza editando o creando `specs/NNN-tema.md`.
2. **Requisitos con número.** `REQ-NNN-n`, una frase comprobable. Marca:
   - `[auto]`: lo cubre un test que cita el número.
   - `[manual]`: necesita teléfonos reales; se prueba con `specs/pruebas-en-telefonos.md`.
   - `[pendiente]`: acordado, sin construir. Su versión está en `specs/roadmap.md`.
3. **Test y código.** El requisito pasa a `[auto]` recién cuando existe el test.
4. **Cierre.** `tests/all.sh` en verde → prueba manual en teléfonos → subir versión → anotar en el roadmap lo aprendido.

`tests/check_specs.py` falla si un requisito `[auto]` no tiene test o si un test cita uno que no existe.

## Principios que no se negocian
- **El anfitrión arbitra, no carga con todo.** Cada teléfono dibuja, simula y calcula lo suyo.
- **Sin internet, sin cuentas, sin servidores externos.**
- **Medir, no adivinar.** Los límites salen de la potencia medida, no del modelo del teléfono.
- **Un solo código** para Android e iPhone.
- **Contenido propio.** Nada de marcas, mapas ni recursos de otros juegos.
