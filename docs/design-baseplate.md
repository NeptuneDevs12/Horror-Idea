# Diseño — Milestone 1: baseplate de prueba de movimiento

## Objetivo

Una escena mínima y jugable para validar el movimiento y la animación procedural
del personaje: WASD en 8 direcciones, cámara fija desde arriba apenas inclinada,
piernas con pasos procedurales y torso "medio ragdoll" con resortes.

Sin animaciones importadas. Sin IK de terceros. Todo en GDScript.

## Escena de prueba (`scenes/test_base.tscn`)

- **Piso** 40 × 40 m, `StaticBody3D` + caja de colisión + material de rejilla de
  1 m (ajedrez sutil), para percibir velocidad y escala.
- **Luz** direccional + `WorldEnvironment` gris neutro, sombras suaves.
- **Referencias**: 4–6 cajas/pilares repartidos para notar el desplazamiento.
- **Cámara**: rig que sigue al jugador en XZ (rotación fija, sin órbita).
  Altura ~11 m, corrida hacia atrás ~4 m (≈65° de inclinación), FOV 50,
  seguimiento con `lerp` para que no sea rígido.

## Jugador (`scenes/player.tscn` + `scripts/player.gd`)

- `CharacterBody3D` con cápsula r = 0.35, altura 1.8; origen en los pies.
- Movimiento: input WASD relativo a la cámara (proyectado al plano XZ),
  aceleración ~30 m/s², frenado ~40 m/s², velocidad máxima ~4.5 m/s.
- Gravedad y `is_on_floor`; sin salto en este milestone.
- El cuerpo rota suavemente hacia la dirección de movimiento (solo yaw).
- Visual: `player.glb` escalado a 1.82 m (factor ≈ 0.1553) y desplazado
  +0.881 en Y para que los pies queden en y = 0; rotado 180° porque el modelo
  mira a +Z y Godot usa −Z como adelante.

## Animación procedural (`scripts/proc_anim.gd`)

### Piernas — pasos con aproximación del piso

- Cada pie tiene una posición "home" bajo su cadera, en el piso.
- Raycast vertical (`intersect_ray`) para obtener la altura real del piso
  bajo el objetivo (preparado para rampas/escalones).
- Cuando el pie queda a más de ~0.35 m de su home, arranca un paso de ~0.22 s
  hacia `home + velocidad * 0.25`, con arco vertical de ~0.08 m.
- IK analítico de 2 huesos (muslo + pantorrilla) con polo hacia adelante;
  el pie se mantiene plano. Sin dependencias externas.
- La fase de marcha se deriva de la velocidad real, no de un timer fijo, para
  que no patine.

### Torso — "medio ragdoll" con resortes

- Cadena `hips → spine → chest → neck → head` con resortes críticamente
  amortiguados que persiguen la pose base.
- La aceleración y el giro del cuerpo inclinan el torso hacia atrás/adelante y
  a los lados; la cabeza llega un poco más tarde (resorte más blando).
- Bob vertical y balanceo lateral de caderas ligados al paso.
- Brazos con swing opuesto al de las piernas y lag al girar.
- Todos los parámetros exportados (`@export`) para tunear en el inspector:
  velocidad, umbral y duración del paso, rigidez/amortiguación del torso,
  intensidad del bob.

## Criterios de aceptación

- WASD mueve en 8 direcciones; los pies no patinan en el piso.
- La cámara sigue al jugador sin rotar y mantiene el ángulo.
- Al acelerar/frenar/girar el torso se inclina y rebota; la cabeza tiene lag.
- 60 fps estables, sin errores en consola ni valores NaN.
- Ninguna animación importada: todo se calcula por código.

## Archivos

```
project.godot                 (input map WASD)
scenes/test_base.tscn
scenes/player.tscn
scripts/player.gd
scripts/proc_anim.gd
scripts/follow_camera.gd
docs/design-baseplate.md
```

## Ajustes al implementar (diseño → realidad)

- **Velocidad máxima 1.4 m/s** (no 4.5): con piernas de 0.81 m y pies plantados,
  4.5 m/s exige zancadas de ~1.3 m, fuera del alcance de la pierna; el pie
  patinaría. 1.4 m/s es caminata real y permite que el pie quede quieto mientras
  el cuerpo pasa por encima. Queda exportado en `player.gd`.
- **Cámara** en offset `(0, 6, 2.8)`, pitch −65° y FOV 50: mismo ángulo del
  diseño, más cerca para que el personaje se lea en la prueba.
- **Cadera** baja 7 cm (`hip_drop`) con bob de 2 cm: la pose de reposo tiene las
  piernas casi extendidas del todo; sin esa holgura el IK no puede mover el pie
  hacia adelante.
- **Brazos**: el rig ya está exportado en A-pose (brazos a ~29° de la vertical).
  No hace falta rotación base: `arm_down = 0`. Aplicarle una rotación extra los
  cruza al lado contrario.
- **Sprint (Shift)**: spec aparte en
  `docs/superpowers/specs/2026-12-04-sprint-caos-design.md`. Corre a 3.6 m/s,
  inclina el torso ≈38° hacia atrás y abre los brazos con flail. En este rig un
  pitch +X va hacia adelante; por eso el sprint usa valores negativos.
- **Hombro**: los pesos automáticos del brazo invadían el pecho y el hombro se
  plegaba al rotar. Se limpiaron los pesos y se agregaron bolas low-poly de
  hombro (100% pecho) que hacen de socket; `player.glb` se re-exportó desde
  `char_rigged.blend`.

## Fuera de alcance (para después)

- Física real (`PhysicalBone3D`), saltos, escaleras, superficies irregulares.
- Cámaras fijas por zonas estilo Silent Hill.
- Estética PS1 (baja resolución, dithering, niebla).
- Enemigos, HUD, combate.

## Riesgos

- El IK manual sobre `Skeleton3D` requiere cuidar el espacio de coordenadas
  (el modelo está escalado ~0.155): se trabaja siempre en espacio del esqueleto.
- El `glb` no trae animaciones ni `RESET`; la pose de reposo es la del bind.
- Si el heat map de pesos da problemas visuales, se corrigen pesos en Blender y
  se re-exporta.
