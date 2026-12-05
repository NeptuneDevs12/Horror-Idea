# Baseplate de movimiento — Plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Una escena de prueba jugable con piso, cámara fija inclinada, jugador con WASD, piernas procedurales con IK al piso y torso "medio ragdoll" por resortes.

**Architecture:** `CharacterBody3D` mueve al jugador; un nodo `ProcAnim` calcula cada frame de física la pose del `Skeleton3D` con overrides globales: cadena de torso por resortes, brazos con swing y piernas con IK analítico de 2 huesos hacia pies plantados que dan pasos por raycast. Todo en espacio del esqueleto; sólo los objetivos de pies y los raycasts viven en espacio mundo.

**Tech Stack:** Godot 4.7.2 (Flatpak), GDScript, Jolt Physics, renderer GL Compatibility, sin addons.

**Spec:** `docs/design-baseplate.md`

## Global Constraints

- Motor: Godot 4.7.2; proyecto en la raíz del repositorio.
- GDScript únicamente; sin plugins ni assets externos nuevos.
- Modelo: `res://player.glb` (18 huesos, 11.71678 u de alto, pies en y = −5.6724 en espacio del modelo).
- Escala del modelo: `1.82 / 11.71678 = 0.155331`; offset Y para pies en 0: `5.6724 * s = 0.8813`.
- El modelo mira a +Z; el cuerpo en Godot mira a −Z → rotar el modelo 180° en Y.
- Física a 60 Hz; toda la animación corre en `_physics_process`.
- No hay repositorio git inicializado: los pasos de commit se omiten.
- Tests: `godot --headless --path . --script res://tests/run_tests.gd` debe terminar con exit code 0.

## Review Focus

1. **Modelo mal ubicado** (flotando, acostado o de espaldas): los pies deben quedar a y ≈ 0 y avanzar hacia −Z con W.
2. **Ejes de input invertidos o en diagonal** por la cámara inclinada: W debe mover −Z puro y D +X puro.
3. **Salto/popping del IK** cuando el objetivo del pie queda fuera de alcance: la distancia debe clamparse a `L1 + L2 − ε` y nunca producir NaN.
4. **Pies patinando**: un pie plantado no debe moverse mientras el cuerpo no supere el umbral de paso.
5. **Inestabilidad al detenerse o con delta grande**: resortes y pasos deben usar `delta` de física con clamp y quedar finitos con velocidad 0.

---

### Task 1: Baseplate, cámara y arnés de tests

**Files:**
- Create: `tools/setup_input.gd`
- Modify: `project.godot` (sección `[input]`, generada por el script)
- Create: `scenes/test_base.tscn`
- Create: `scripts/follow_camera.gd`
- Create: `materials/grid.gdshader`
- Create: `tests/run_tests.gd`

**Interfaces:**
- Produces: `scenes/test_base.tscn` con raíz `World` (Node3D) y nodos `Ground`, `Sun`, `Camera3D` (script `follow_camera.gd`), `Player` (Node3D placeholder en el origen).
- Produces: acciones de input `move_forward`, `move_back`, `move_left`, `move_right` (teclas físicas W/S/A/D).
- Produces: `tests/run_tests.gd` con `check(name, ok)`, contador de fallos y `quit(1)` si algo falla.

- [ ] **Step 1: Escribir el test que falla**

`tests/run_tests.gd`:

```gdscript
extends SceneTree

var failures := 0
var passed := 0

func _init() -> void:
	call_deferred("_run")

func check(name: String, ok: bool) -> void:
	if ok:
		passed += 1
		print("PASS  ", name)
	else:
		failures += 1
		print("FAIL  ", name)

func _run() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		check("input " + a, InputMap.has_action(a))
	var world: Node3D = load("res://scenes/test_base.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	check("escena World", world.name == "World")
	check("piso", world.has_node("Ground"))
	check("camara", world.get_node_or_null("Camera3D") is Camera3D)
	var cam: Camera3D = world.get_node("Camera3D")
	world.get_node("Player").global_position = Vector3(5, 0, 3)
	for i in 60: await physics_frame
	check("camara sigue", Vector2(cam.global_position.x, cam.global_position.z).distance_to(Vector2(5, 3)) < 0.5)
	print("RESULTADO: ", passed, "/", passed + failures)
	quit(0 if failures == 0 else 1)
```

- [ ] **Step 2: Correr y ver que falla**

Run: `godot --headless --path . --script res://tests/run_tests.gd`
Expected: FAIL en las 4 acciones y error al cargar `test_base.tscn`; exit code 1.

- [ ] **Step 3: Crear el input map con un script de una sola vez**

`tools/setup_input.gd`:

```gdscript
extends SceneTree

func _init() -> void:
	var map := {
		"move_forward": KEY_W, "move_back": KEY_S,
		"move_left": KEY_A, "move_right": KEY_D,
	}
	for action in map:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = map[action]
		InputMap.action_add_event(action, ev)
		ProjectSettings.set_setting("input/" + action, {
			"deadzone": 0.2, "events": [ev],
		})
	ProjectSettings.save()
	print("INPUT OK")
	quit()
```

Run: `godot --headless --path . --script res://tools/setup_input.gd`
Expected: `INPUT OK` y `project.godot` con sección `[input]`.

- [ ] **Step 4: Crear escena, cámara y shader**

- `scripts/follow_camera.gd`:

```gdscript
extends Camera3D

@export var target_path: NodePath
@export var offset := Vector3(0.0, 9.0, 5.0)
@export var smoothing := 8.0

var target: Node3D

func _ready() -> void:
	if target_path:
		target = get_node(target_path)

func _physics_process(delta: float) -> void:
	if target == null:
		return
	var goal := target.global_position + offset
	var k := 1.0 - exp(-smoothing * delta)
	global_position = global_position.lerp(goal, k)
```

- `materials/grid.gdshader`: rejilla de 1 m a partir de la posición mundo (dos colores, `ROUGHNESS = 0.95`), usada por una `ShaderMaterial` en el `MeshInstance3D` del piso.
- `scenes/test_base.tscn`: `World` con `Ground` (`StaticBody3D` + `CollisionShape3D` caja 40×0.5×40 en y = −0.25 + `MeshInstance3D` `PlaneMesh` 40×40 en y = 0), `Sun` (`DirectionalLight3D`, rotación −50°/−30°, sombras), `WorldEnvironment` (fondo gris `#3a3a3f`, ambiente tenue), `Camera3D` en `(0, 9, 5)` con rotación `(-61°, 0, 0)` y script con `target_path = ../Player`, y `Player` (Node3D) en el origen.
- Colisiones: piso en layer 1; el jugador irá en layer 2.

- [ ] **Step 5: Correr los tests**

Run: `godot --headless --path . --script res://tests/run_tests.gd`
Expected: 8/8 PASS, exit 0.

---

### Task 2: Jugador, movimiento y modelo

**Files:**
- Create: `scenes/player.tscn`
- Create: `scripts/player.gd`
- Modify: `scenes/test_base.tscn` (reemplazar el placeholder `Player` por la instancia)

**Interfaces:**
- Produces: `scripts/player.gd` (`class_name Player extends CharacterBody3D`) con:
  - `@export var speed := 4.5`, `acceleration := 30.0`, `deceleration := 40.0`, `gravity := 20.0`, `turn_speed := 12.0`
  - `func get_move_dir() -> Vector3` (dirección mundo normalizada, XZ)
  - nodos hijos: `Visual/Model` (instancia de `player.glb`), `CollisionShape3D`.
- Consumes: acciones de Task 1.

- [ ] **Step 1: Agregar tests de movimiento**

Añadir al final de `_run()` antes del resumen:

```gdscript
var player: CharacterBody3D = world.get_node("Player")
Input.action_press("move_forward")
for i in 45: await physics_frame
Input.action_release("move_forward")
check("W mueve -Z", player.global_position.z < -0.5)
check("W no deriva en X", absf(player.global_position.x) < 0.05)
check("velocidad tope", player.velocity.length() <= 4.6)
check("pies en el piso", _feet_y(player) < 0.15)
player.global_position = Vector3.ZERO
await physics_frame
Input.action_press("move_right")
for i in 45: await physics_frame
Input.action_release("move_right")
check("D mueve +X", player.global_position.x > 0.5)
for i in 40: await physics_frame
check("frena", player.velocity.length() < 0.2)
```

con el helper:

```gdscript
func _feet_y(p: Node) -> float:
	var sk: Skeleton3D = p.get_node("Visual/Model/CharRig/Skeleton3D")
	var ankle: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot.L")).origin
	return ankle.y
```

- [ ] **Step 2: Correr y ver que falla**

Expected: errores de nodo inexistente (`Player` es Node3D, no `CharacterBody3D`).

- [ ] **Step 3: Implementar jugador y escena**

`scripts/player.gd`:
- `_physics_process(delta)`: `var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")`; dirección relativa a `get_viewport().get_camera_3d()` proyectada a XZ (si no hay cámara, ejes mundo); `velocity` horizontal hacia `dir * speed` con `move_toward` usando `acceleration`/`deceleration`; gravedad si no está en piso; `move_and_slide()`; yaw hacia `get_move_dir()` con `lerp_angle(self.rotation.y, atan2(-dir.x, -dir.z), 1 - exp(-turn_speed * delta))` sólo si la velocidad horizontal > 0.05.
- `get_move_dir()` devuelve `Vector3(velocity.x, 0, velocity.z).normalized()`.
- `scenes/player.tscn`: `CharacterBody3D` (layer 2, mask 1) + `CollisionShape3D` (cápsula radio 0.2, altura 1.7, centro y = 0.85) + `Visual` (Node3D) → `Model` (instancia `player.glb`) con `scale = (0.155331, 0.155331, 0.155331)`, `position = (0, 0.8813, 0)`, `rotation.y = PI`.
- `scenes/test_base.tscn`: instanciar `player.tscn` como `Player` en el origen.

- [ ] **Step 4: Correr los tests**

Expected: 14/14 PASS. Si falla "pies en el piso", revisar escala/offset/rotación del modelo.

---

### Task 3: Piernas procedurales (pasos + IK)

**Files:**
- Create: `scripts/proc_anim.gd`
- Modify: `scenes/player.tscn` (agregar `ProcAnim` como hijo del Player, después de `Visual`)
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Produces: `scripts/proc_anim.gd` (`extends Node3D`) con:
  - `@export var step_distance := 0.22`, `step_duration := 0.18`, `step_height := 0.06`, `ankle_height := 0.053`, `stride_length := 1.1`, `step_lead := 0.25`
  - `var skeleton: Skeleton3D`, `var ik_error := 0.0` (máximo error de pie, en unidades de mundo)
  - `var feet: Array[Dictionary]` con claves `pos` (mundo), `home`, `stepping`, `t`, `from`, `to`, `step_count`
- Consumes: `Player.get_move_dir()`, `Player.global_position`, `Player.velocity`.

- [ ] **Step 1: Agregar tests de piernas**

```gdscript
var proc: Node = player.get_node("ProcAnim")
check("ProcAnim existe", proc != null)
Input.action_press("move_back")
for i in 90: await physics_frame
Input.action_release("move_back")
check("IK sin error", proc.ik_error < 0.02)
check("pies cerca del piso", _min_foot_y(player) < 0.25)
check("hubo pasos", proc.feet[0].has("step_count") and proc.feet[0]["step_count"] > 0)
```

Helper `_min_foot_y` análogo a `_feet_y` pero con `min` de ambos pies. Además, test de pie plantado: con velocidad < 0.01 durante 30 frames, la `pos` del pie no cambia más de 0.005 m.

- [ ] **Step 2: Correr y ver que falla**

Expected: `ProcAnim existe` FAIL.

- [ ] **Step 3: Implementar `proc_anim.gd` (piernas)**

En `_ready()`: obtener `skeleton`, huesos `thigh/shin/foot.L/R`, `L1`, `L2` desde `get_bone_global_rest`, altura/ancho de cadera; crear `feet[i]` con `pos` en el mundo (pie de reposo), `home`, `stepping = false`, `step_count = 0`.

Cada `_physics_process(delta)`:
1. `_update_feet(delta)`: home mundano = `player.global_position` + `Basis(Vector3.UP, player.rotation.y) * Vector3(±0.054, 0, 0)` + `get_move_dir() * step_lead`; raycast vertical desde `home + (0, 2, 0)` a `home + (0, -3, 0)` con máscara 1 (si no hay hit, `y = player.global_position.y`); si el pie no está pisando y la distancia XZ a home > `step_distance`, iniciar paso (`from = pos`, `to = home`, `t = 0`, `stepping = true`, `step_count += 1`); si pisa, avanzar `t += delta / step_duration`, `pos = lerp(from, to, smoothstep) + UP * sin(PI * t) * step_height`; al llegar a 1, `pos = to`, `stepping = false`.
2. `_solve_legs()`: convertir `pos` a espacio del esqueleto con `skeleton.global_transform.affine_inverse()`; `H` = origen actual del muslo leído con `get_bone_global_pose` tras `force_update_all_bone_transforms()` (en Task 4 pasa a calcularse desde la cadena del torso); target `A`; clampear `|A−H|` a `[abs(L1−L2)+ε, L1+L2−ε]`; círculo-círculo para la rodilla con polo = +Z en espacio del esqueleto (el modelo mira a +Z); `set_bone_global_pose_override` de muslo, pantorrilla (origen K, `Basis` con Y hacia el objetivo vía `Quaternion(rest.y, dir) * rest`) y pie (misma base que el resto, origen A); `force_update_all_bone_transforms()`; `ik_error = max(|pose_pie.origin − A_esqueleto|)`.
3. Todo debe ser finito aunque `get_move_dir()` sea cero.

- [ ] **Step 4: Correr los tests**

Expected: 19/19 PASS y `ik_error` ≈ 0.

---

### Task 4: Torso medio ragdoll y brazos

**Files:**
- Modify: `scripts/proc_anim.gd`
- Modify: `tests/run_tests.gd`

**Interfaces:**
- Produces: en `proc_anim.gd`:
  - `@export var spring_stiffness := 60.0`, `spring_damping := 14.0`, `head_stiffness := 25.0`, `head_damping := 8.0`, `bob_height := 0.02`, `lean_gain := 0.06`, `arm_swing := 0.35`
  - `var torso_lean := Vector2.ZERO` (pitch, roll), `var head_lean := Vector2.ZERO`, `var arm_angle := 0.0` (para tests)

- [ ] **Step 1: Agregar tests de torso y brazos**

```gdscript
Input.action_press("move_left")
for i in 25: await physics_frame
check("torso se inclina", proc.torso_lean.length() > 0.01)
var head_lag_ok: bool = proc.head_lean != proc.torso_lean
check("cabeza con lag", head_lag_ok)
check("brazos se mueven", absf(proc.arm_angle) > 0.001)
Input.action_release("move_left")
for i in 120: await physics_frame
check("vuelve al reposo", proc.torso_lean.length() < 0.02)
check("sin NaN", _all_finite(player))
```

Helpers `_all_finite` (recorre `get_bone_global_pose` de los 18 huesos) y el chequeo de `head_lean`/`arm_angle` como variables públicas de debug.

- [ ] **Step 2: Correr y ver que falla** (`torso_lean` no existe).

- [ ] **Step 3: Implementar torso y brazos**

- Resortes: para `pitch` y `roll`, objetivo derivado de la aceleración local (`(velocity − prev_velocity)/delta` rotada al espacio del cuerpo) y del paso: `target = clamp(accel_local * lean_gain, -0.35, 0.35)`; integración semi-implícita con `stiffness`/`damping`; `torso_lean` = estado del resorte del cuerpo, `head_lean` = resorte más blando (mismos objetivos, `head_stiffness`/`head_damping`).
- Cadena: `hips`, `spine`, `chest` reciben la rotación acumulada del resorte del cuerpo (cada uno un porcentaje creciente: 30/50/100 %); `neck` + `head` reciben el resorte de cabeza. Se calculan bases y orígenes encadenados en espacio del esqueleto: `origin_hijo = origin_padre + B_padre * (rest_hijo − rest_padre)`; overrides globales.
- Bob: `bob = -abs(sin(phase)) * bob_height` sumado al origen de `hips`, con `phase` acumulada por distancia recorrida / `stride_length`; el bob no afecta la física.
- Brazos: `arm_angle = sin(phase) * arm_swing * clamp(speed / speed_max, 0, 1)` (ángulo opuesto por lado); se aplica como rotación global en X sobre la dirección de reposo del brazo, con el codo siguiendo (`Basis` del antebrazo rotada por `arm_angle * 0.6`), usando overrides globales y orígenes encadenados desde `chest`.

- [ ] **Step 4: Correr los tests**

Expected: 24/24 PASS.

- [ ] **Step 5: Verificación visual (si hay Xvfb)**

Run: `command -v xvfb-run` → si existe, correr el proyecto 2 s y guardar un screenshot desde un script de captura; si no, el usuario abre el proyecto en Godot.
Expected: personaje de pie sobre la rejilla, cámara inclinada, sin partes flotantes.

---

## Criterios de aceptación finales

- `tests/run_tests.gd` en verde (exit 0).
- W/S/A/D mueven en 8 direcciones, frenan y no derivan.
- Pies sobre el piso, sin patinar, `ik_error < 0.02`.
- Torso y cabeza reaccionan con lag al acelerar/girar y vuelven al reposo.
- Ningún `NaN` en poses óseas.
