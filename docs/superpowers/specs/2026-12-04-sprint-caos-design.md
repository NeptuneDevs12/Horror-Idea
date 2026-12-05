# Sprint caótico — diseño corto

## Intención

Correr con Shift debe sentirse descontrolado: más velocidad, torso que se va
hacia atrás, brazos abiertos y cabeza bamboleándose, sin dejar de ser el mismo
controlador procedural.

## Enfoque elegido

Un único factor `chaos` (0→1) que interpola los parámetros existentes.
Alternativa descartada: un segundo set de animaciones para correr, que duplica
estado y hace más difícil mantener ambas poses. Física real (`PhysicalBone3D`)
queda fuera de alcance.

## Comportamiento

- **Shift mantenido + movimiento**: velocidad 1.4 → 3.6 m/s, aceleración 20 → 30.
  Al soltar, vuelve a 1.4 sin salto.
- `chaos` sube a 8/s y baja a 4/s; sólo sube si Shift está apretado y hay
  movimiento.
- **Torso**: −0.66 rad (≈38° hacia atrás), bamboleo ±0.20 rad a 3.5 Hz y roll
  ±0.18 rad. El signo es negativo porque en este rig un pitch +X inclina hacia
  adelante (verificado midiendo la cabeza contra la cadera en mundo).
  Resortes del torso ×0.55 de rigidez y ×0.5 de amortiguación; cabeza ×0.45/×0.4.
- **Cabeza**: target propio con wobble desfasado (±0.18 pitch, ±0.14 roll).
- **Brazos**: se abren 1.40 rad desde la A-pose (quedan por encima de la
  horizontal), con wobble de apertura ±0.24 y flail independiente ±0.55 por lado.
  Swing 0.35 → 1.25 rad.
- **Piernas**: zancada 0.45 → 0.72, duración 0.22 → 0.12, altura 0.07 → 0.18,
  lead 0.25 → 0.34, cadera −0.09 extra y bob ×3.5. La cadera baja 16 cm en
  total para que el pie siga dentro del alcance de la pierna (0.81 m).
- La caminata normal se inclina apenas hacia adelante (signo corregido).

## Criterios de aceptación

- Shift acelera a > 3 m/s y al soltarlo vuelve a ~1.4 m/s.
- Con caos, `torso_lean.x < -0.35` y la cabeza queda detrás de la cadera en
  mundo (`(head - hips) · forward < -0.1`); la distancia entre manos crece
  respecto de la caminata.
- Los pies siguen cerca del piso, `ik_error` bajo y sin NaN.
- Tests headless en verde.

## Archivos

`project.godot` (acción `sprint`), `scripts/player.gd`, `scripts/proc_anim.gd`,
`tests/run_tests.gd`, `tools/setup_input.gd`.
