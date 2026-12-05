# Sprint caótico — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (inline, ya elegido en esta sesión) or superpowers:subagent-driven-development.

**Goal:** Shift acelera a 3.6 m/s y dispara un factor `chaos` que inclina el torso hacia atrás, abre los brazos y exagera la marcha, sin romper pies ni tests.

**Architecture:** `Player` expone `sprinting` y una velocidad máxima variable. `ProcAnim` suaviza `chaos` y lo usa para interpolar rigidez de resortes, wobble de torso/cabeza, apertura de brazos y parámetros de paso.

**Spec:** `docs/superpowers/specs/2026-12-04-sprint-caos-design.md`

## Constraints

- Godot 4.7.2 Flatpak, GDScript, sin addons ni animaciones importadas.
- Tests: `godot --headless --path . --script res://tests/run_tests.gd` → exit 0.
- No hay git; sin commits.

---

### Task 1: Acción `sprint` y velocidad de carrera

**Files:** `tools/setup_input.gd`, `project.godot`, `scripts/player.gd`, `tests/run_tests.gd`

- [ ] **Step 1:** Agregar `"sprint"` a la lista del test de inputs y este bloque al final:

```gdscript
	# --- Sprint ---------------------------------------------------
	player.global_position = Vector3.ZERO
	for i in 60: await physics_frame
	Input.action_press("move_forward")
	for i in 60: await physics_frame
	var walk_speed := player.velocity.length()
	Input.action_press("sprint")
	for i in 80: await physics_frame
	check("shift acelera", player.velocity.length() > walk_speed + 0.8)
	Input.action_release("sprint")
	for i in 120: await physics_frame
	check("vuelve a caminar", player.velocity.length() < 1.8)
	Input.action_release("move_forward")
	for i in 40: await physics_frame
```

- [x] **Step 2:** Correr y ver fallar (`input sprint` y `shift acelera`).
- [x] **Step 3:** Agregar `"sprint": KEY_SHIFT` al mapa y re-ejecutar `tools/setup_input.gd`.
- [x] **Step 4:** En `player.gd`: `sprint_speed := 3.6`, `sprint_acceleration := 30.0`,
  `var sprinting := false`; en `_physics_process` leer `Input.is_action_pressed("sprint")`
  y usar la velocidad/aceleración correspondientes.
- [x] **Step 5:** Tests en verde.

### Task 2: `chaos`, torso, cabeza y brazos

**Files:** `scripts/proc_anim.gd`, `tests/run_tests.gd`

- [x] **Step 1:** Tests: `chaos > 0.5` con Shift, `torso_lean.x < -0.35`,
  cabeza detrás de la cadera, `_hand_span(player) > 1.15`, y tras soltar todo
  `chaos < 0.2`.
- [x] **Step 2:** Ver fallar.
- [x] **Step 3:** Implementar `chaos` suavizado, target con pitch atrás + wobble,
  resortes escalados, head target propio y brazos con spread + flail.
- [x] **Step 4:** Tests en verde.

### Task 3: Marcha exagerada y verificación visual

**Files:** `scripts/proc_anim.gd`, `tests/run_tests.gd`, `docs/shot_*.png`

- [x] **Step 1:** Escalar `step_distance`, `step_duration`, `step_height`, `step_lead`,
  `hip_drop` extra y bob con `chaos`.
- [x] **Step 2:** Tests: sin NaN al correr, `ik_error < 0.05`, pies cerca del piso,
  `step_count` sigue creciendo.
- [x] **Step 3:** Capturas `shot_idle`, `shot_walk`, `shot_front` y nueva `shot_sprint`.
- [x] **Step 4:** Suite completa en verde (25 + nuevos checks, exit 0).
