# Moonsprout (Godot 4.3+)

Small 3D lunar platformer prototype: astronauts on the moon, with farming and hydroponics to come. Everything is built in code: no asset files.

## Run
1. Godot 4.3 or newer -> Import -> select `project.godot` (or the folder).
2. Let the editor finish the first scan (it registers the `class_name` scripts).
3. Press F5.

## Controls
- WASD move (relative to the camera), Space jump (hold = higher), C / Ctrl duck
- V or the top-left button: over-the-shoulder / third-person
- Right mouse held (or left-drag on empty space): look around. Esc releases the mouse.
- On-screen JUMP / DUCK buttons on the right feed the same input actions.
- F: call the companions (they skip their reaction delay and run to you).
- The bar under the camera button shows how long the jump boost is still active.

## Layout
- Spawn is at the south end of the big platform, heading north (-Z).
- 1 m and 2 m steps on the left (the 2 m one needs a longer jump hold).
- A wall with a 3 m wide gate, 1.3 m clearance: duck to pass.
- A 4 m gap to a second platform: a 100 ms tap jump while moving crosses it.
- The astronaut companions wait at the gate and at ledges. If you get more than
  18 m away they catch up by teleporting behind you.

## Files
- `main.gd` world, craters, stars, light, spawns everything
- `player.gd` movement, hold-to-jump, duck with headroom check
- `astronaut_model.gd` procedural minifigure astronaut and its poses
- `camera_rig.gd` two camera perspectives with collision
- `hud.gd` right-side buttons and camera toggle
- `companion.gd` the two followers
- `footprints.gd` boot prints (pooled, they fade out)

## Tuning
| What | Where |
|---|---|
| Jump heights | `GRAVITY`, `JUMP_START`, `JUMP_HOLD_ACCEL`, `JUMP_HOLD_MAX` in `player.gd` |
| Brightness | `EXPOSURE`, `SUN_ENERGY` in `main.gd` |
| Star count / size | `STAR_COUNT`, `STAR_MIN_SIZE`, `STAR_MAX_SIZE` |
| Crater sizes / counts | `CRATER_SPECS` (count, min px, max px; 10 px = 1 m) |
| Crater relief | `NORMAL_STRENGTH` in `main.gd` (0.25 now; 0.15 soft, 0.5 harsh). Craters look like domes: make it negative |
| Earth size / position | `EARTH_RADIUS`, `EARTH_DISTANCE`, `EARTH_DIRECTION` in `main.gd` |
| Footprint count / fade | `MAX_PRINTS`, `LIFETIME`, `FADE_TIME` in `footprints.gd` |
| Left-drag camera look | `LEFT_DRAG_LOOK` in `camera_rig.gd` |
| Landing dust threshold | `LAND_DUST_SPEED` in `player.gd` |
| Camera framing | `SHOULDER` and `THIRD` in `camera_rig.gd` |
| Companion reaction / delay | exports on `companion.gd`, set in `_spawn_companions()` |
| Companion catch-up distance | `RECOVER_DISTANCE` in `companion.gd` |
