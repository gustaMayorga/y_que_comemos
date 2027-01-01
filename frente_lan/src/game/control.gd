class_name PlayerControl
## Órdenes de un soldado. Las escribe el jugador (táctil/teclado) o un bot; el resto no distingue.
var move := Vector2.ZERO ## x = derecha, y = adelante
var lift := 0.0
var yaw := 0.0
var pitch := 0.0
var fire := false
var jump := false
var aim := false
