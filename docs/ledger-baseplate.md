# Ledger — baseplate de movimiento

Plan: `docs/superpowers/plans/2026-12-04-baseplate-movimiento.md`

Rulings:
- Proyecto sin git: se omiten commits (aprobado en el plan).
- Ejecución inline (elegida por el usuario).

## Task 1 — baseplate, cámara y arnés de tests
- [x] test que falla (5 fails, exit 1)
- [x] input map WASD (`physical_keycode` W/S/A/D)
- [x] escena con piso/rejilla, props, luz, environment y cámara que sigue
- [x] 8/8 en verde

## Task 2 — jugador, movimiento y modelo
- [x] tests de movimiento (6)
- [x] `CharacterBody3D` + cápsula + `player.glb` escalado y compensado
- [x] 14/14 en verde
- Ruling: velocidad 4.5 → 1.4 m/s por alcance de pierna y pies plantados.

## Task 3 — piernas procedurales
- [x] tests (5)
- [x] pasos por distancia + raycast, IK de 2 huesos, alternancia de pies
- [x] `ik_error ≈ 1e-8`, pie plantado inmóvil (< 5 mm)
- [x] 19/19 en verde

## Task 4 — torso y brazos
- [x] tests (5): inclinación, lag de cabeza, brazos, reposo, NaN
- [x] resortes semi-implícitos para torso y cabeza, bob, swing de brazos
- [x] 24/24 en verde

## Verificación visual
- Capturas en `docs/shot_idle.png`, `docs/shot_walk.png`, `docs/shot_front.png`,
  `docs/shot_sprint.png`, `docs/shot_sprint_front.png`, `docs/shot_sprint_side.png`.
- Corregido: el rig ya estaba en A-pose; la rotación base de 1.15 rad cruzaba
  los brazos al lado contrario. `arm_down = 0` y test de regresión
  "brazos no se cruzan" (comprueba que `forearm.L` quede en +X y `forearm.R` en −X).
- Verificado: personaje sobre la rejilla, pies en el piso, zancada visible,
  brazos a los costados acompañando el paso.

## Task 5 — sprint caótico
Spec: `docs/superpowers/specs/2026-12-04-sprint-caos-design.md`
Plan: `docs/superpowers/plans/2026-12-04-sprint-caos.md`

- [x] acción `sprint` (Shift) y velocidad 1.4 → 3.6 m/s
- [x] factor `chaos` 0→1 (sube 8/s, baja 4/s)
- [x] torso atrás, cabeza con wobble, brazos abiertos con flail
- [x] marcha exagerada (zancada, altura, cadencia, cadera y bob)
- [x] 39/39 en verde, exit 0

Ruling de signo: en este rig un pitch **+X inclina hacia adelante**. El primer
intento usaba +0.22 y el usuario lo vio adelante; verificado midiendo en mundo
`(head − hips) · forward`. El sprint usa −0.66 rad (≈38° atrás), y el test
"cabeza atras de la cadera" exige `< −0.1 m` para que no vuelva a invertirse.
La caminata pasó a inclinarse apenas hacia adelante (+walk_lean).

## Fix del hombro (modelo)
- Síntoma: al rotar los brazos ~45° o más, el pecho se estiraba y el hombro se
  plegaba ("pegado" al torso).
- Causa: pesos automáticos; vértices del pecho (frente/espalda, `y=±0.7`) tenían
  63–68% de `upper_arm`, y el puente del hombro tenía pocos loops. La malla está
  cerrada y las normales están bien; no era un agujero.
- Fix aplicado: pecho 100% `chest` en los vértices sangrados; manga 100%
  `upper_arm`; bolas de hombro low-poly (UV sphere 8×6, radio 0.45 u, 100%
  `chest`) con UV fija `(0.75, 0.66)` para tomar el azul de la camiseta. La bola
  hace de socket y tapa la costura al rotar el brazo.
- Se actualizó el archivo fuente de Blender y se reexportó `player.glb`
  (296 vértices). Los archivos fuente y respaldos se mantienen fuera del repo.
- Verificado: 39/39 tests y capturas `shot_sprint.png`,
  `shot_sprint_side.png`, `shot_sprint_front.png` sin pico ni desgarro.

## Estado final
- `tests/run_tests.gd`: 39/39, exit 0.
- Sin animaciones importadas; todo GDScript.
