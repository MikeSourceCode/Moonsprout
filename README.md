# Moonsprout (Godot 4.3+)

Small 3D lunar platformer prototype: astronauts on the moon, with farming and hydroponics to come. Everything is built in code: no asset files.

## Run
1. Godot 4.3 or newer -> Import -> select `project.godot` (or the folder).
2. Let the editor finish the first scan (it registers the `class_name` scripts).
3. Press F5.

## Controls
- WASD move (relative to the camera), Space jump (hold = higher), C / Ctrl duck
- Jump tricks (tuning constants at the top of `astronaut.gd`):
  - **Double hop**: press Space again in mid-air (one extra jump per airtime).
  - **Chain hop**: land and jump again within 0.25 s; each hop is 15% higher, up to 3 in a row.
  - **Long jump**: run, hold duck (C) and press Space. Low, fast and far.
  - **Jetpack**: the two backpack tanks hold compressed air. Jump, jump again (double hop), then HOLD jump: air puffs you upward for up to 10 seconds (`JET_TIME`). The AIR bar next to the hearts shows what is left; standing on the ground refills it. Tuning: the `JET_*` constants in `astronaut.gd`.
  - **Ground pound**: press duck (C) in mid-air. Hang, slam, dust ring and a shockwave
    (`Astronaut.ground_pounded` signal, plus `on_shockwave` on group `shockwave_listeners`).
- V or the top-left button: over-the-shoulder / third-person
- Right mouse held (or left-drag on empty space): look around. Esc releases the mouse.
- Tab or the SWITCH button: the next crew member takes the lead (the camera glides over).
- Q (hold) or the skill button: use the lead's tool. E: open the lander cargo bay when close to it. I: open your own bag anywhere.
- On-screen SWITCH / skill / JUMP / DUCK buttons on the right feed the same input actions.
- F: call the others (they skip their reaction delay and run to the lead).
- Esc: pause menu (Resume, Save, Load, Settings, Quit). F5 quick save, F9 quick load.
- Settings: master volume, music on/off, music volume. Kept in `user://settings.cfg`.
- Settings also hold the controller options (look sensitivity, stick dead zone, invert look, vibration).
- The bar under the camera button shows how long the jump boost is still active.

## Xbox controller
Plug in a pad and play; the on-screen hints switch to controller names as soon as you touch it,
and back when you touch the keyboard or mouse. The full list is also in the pause menu (Controls).

| Action | Controller |
|---|---|
| Move (analog, a gentle push walks slowly) | Left stick |
| Look (free-look with a response curve) | Right stick |
| Jump / duck, long jump, ground pound | A / B |
| Use, open, repair (and place, in build mode) | Y |
| Bag (and split a stack inside it) | L3 (press left stick) |
| Skill (hold to keep hitting) / call the crew | RT or X / LT |
| Next / previous character (Tab / Shift+Tab) | RB / LB |
| Eat a hot meal | D-pad up |
| Take off (at the lander, mission done) | Back (View) |
| Quick save / load | Back + A / Back + B |
| Camera: shoulder or third person | R3 (press right stick) |
| Build mode / previous, next station | D-pad down / D-pad left, right |
| Pause menu (B goes back inside menus) | Start |
| Inventory: pick up and put down / send across / split | A / Y / L3 (D-pad moves the cursor) |

- Code: `gamepad.gd` (bindings, look curve, hints, rumble). Look speed, dead zone, invert and vibration
  are in `GameSettings` and the pause menu (Settings > Controller settings).
- Rumble on damage, ground pound, building, repairing a beacon and the gate opening.
- Tests: `tests/t_gamepad.gd`.

## Kid-friendly supplies
- The ship starts with everything the missions need (`Lander.STARTER`, plus the planet's `supplies` in
  `stage_def.gd`): hot meals, glow crystals, ancient chips, scrap, and each planet's own materials. Finding
  them from drones or on the ground is a shortcut, never a must. After a flight, `Lander.ESSENTIAL` and the new
  planet's supplies are topped up. `tests/t_extras.gd` checks every stage can be finished from the ship alone.
- The galley can cook 1 freeze-dried meal + 1 ration into 2 hot meals when there are no sprouts.
- Floodlights need no research (the lab still gives data points), and a new one arrives lit (10 minutes). Lights
  within 40 m of the gate pylons count; the build menu shows the distance to the gate, and the tracker tells the
  engineer what to do.

## Display, aim assist and dropping items
- **Text and menu size:** Settings > Display. Window size presets (1280x720 up to 2560x1440), fullscreen, and a
  text size of Auto (follows the window height, 100% at 720p, 150% at 1080p) or 100% to 200%. It sets the window's
  `content_scale_factor`, so every menu and HUD label scales. The default font is 20 px (`ui_theme.tres`).
  The landing title is sized in real pixels (`Intro._unscaled`), so this setting never changes it.
- **Aim assist** (Settings > Controller, on by default): the claw hand locks the nearest item or drone inside a
  ~34 degree cone and 6 m, turns the astronaut toward it, steers toward drones that dodge, and grabs in a wider
  radius. `ClawTool.pick_assist_target`.
- **Drop:** in a bag, G, middle-click or R3 drops the whole stack in front of the owner (beside the lander for the
  ship cargo). Dropped items can't be picked up again for 4 s (`Pickup.drop_lock`). Tests: `tests/t_extras.gd`.

## Mars rovers
- Mars has five red rovers instead of guard drones (`Drone.Kind.ROVER`, `stage_def.gd` "rovers"): six wheels, a
  small solar panel, a camera mast, a buzzing antenna and a stubby cannon. A rover keeps 6 to 11 m away, flashes
  its lamp and antenna for 0.8 s, then fires one slow glowing bolt (`rover_shot.gd`, 7 m/s) at the nearest
  astronaut. A bolt costs one heart and flies chest-high, so a jump clears it. Tools break a rover (5 hp) and it
  drops loot plus iron ore. Tests: `tests/t_rover.gd`; picture: `tests/shot_rover.gd`.

## Drones, loot and health
- `drone.gd`: **harvesters** (small, harmless, work around a site, run when you get close) and **guards**
  (bulky, red pennant with a ring of yellow dots, patrol, chase the LEAD at 4.5 m/s from 14 m, give up at 22 m,
  flash red for 0.6 s, then slam: one heart). Walking speed is 5 m/s, so you can outrun them.
- Tools hurt them: axe 1, torch 1 per second, claw 1 (0.5 on a guard) (`combat.gd`), ground pound shockwave 2.
- Broken drones drop scrap, sometimes a moon sprout or a rare find (`Combat.roll_loot`); loot lies on the
  ground (`pickup.gd`) and is picked up by walking over it, if the bag has room.
- Each crew member has 3 hearts and 1.5 s of safety after a hit. At 0 they wake up at the lander and their
  bag spills where they fell.
- `world_state.gd` places the starting drones and saves/loads drones and loose items.

## Stations and building
- **B** (Engineer only): build mode. A green/red preview follows you; `[` `]` choose, **Enter** builds. The cost is
  paid from the ship's inventory. Stations must be 6-45 m from the lander and 4 m apart (`build_mode.gd`).
- Stations (`station.gd` base, `stations/`): **Lab** (Scientist researches rare finds; the first one unlocks the
  Floodlight blueprint, later ones give data points), **Galley** (Explorer cooks 2 sprouts + 1 ration into
  2 hot meals), **Hydroponic bed** (Scientist plants a seed tray, 4 minutes later it yields 4 sprouts),
  **Floodlight** (Engineer feeds batteries; each lights it for 5 minutes).
- Walk up and press **E**. If your character is the wrong role the prompt says who can use it.
- **H** eats a hot meal: one heart back and a speed boost for a minute.
- To add a station: write `stations/<name>.gd` extending `Station`, add it to `Station.RECIPES` and `PATHS`.
- Stations, blueprints and research points are saved by `world_state.gd`.

## Missions and the dark-side gate (phase 6)
Goal: open the gate in the shadow wall and walk into the dark.
- Five broken **beacons** stand on the lit side (red beam, listed in the HUD under the hearts). Each needs a
  crew role and supplies, and pays back salvage (`stations/beacon.gd`, table `MISSIONS`):
  Relay mast (Engineer: struts, fasteners), Power cell array (Engineer: batteries, panel), Survey marker
  (Explorer: a hot meal), Sample station (Scientist: sample container, glow crystal), Code receiver
  (Scientist: ancient chip). Rare finds come from drones; hot meals from the galley.
- The shadow wall is shown as a glowing curtain along the day/night line, with two pylons at the gate point
  (`dark_gate.gd`). It opens for good when all five beacons are online AND two lit floodlights stand within
  30 m of the gate point. Floodlights need the blueprint (lab research on a rare find), scrap, a panel and a
  battery to build, and batteries to burn.
- Once open, walking 6 m past the line completes the mission. Beacon and gate state are saved.
- Saves from before the missions get fresh beacons when loaded.
- Test: `tests/t_missions.gd` plays the whole chain.

## Landing intro (phase 7)
A new game opens with a cutscene (`intro.gd`): fade in from black, the lander comes down on leg thrusters
whose fire swells near the ground, slows and settles in a puff of dust, the hatch opens, the stairs extend,
the camp props pop in and the three crew walk down. The camera then glides into the game camera.
- Everything is a function of one clock, so skipping (Space, Enter or Esc) lands in the same state.
- It never plays when loading a save, headless, with `MOONSPROUT_NO_INTRO=1` or with `-- --no-intro`.
- Crew are driven by `Astronaut.scripted` (no AI, gravity or damage while it is on).
- Lander cutscene hooks: `set_thrust`, `set_hatch`, `set_ladder`, `set_cargo_progress`.
- Test: `tests/t_intro.gd`.

## Taking off (phase 8)
- The mission is done when all five beacons are fixed and the planet's goal is reached: the dark-side gate on
  the Moon, otherwise the planet's `Goal` node (group `stage_goal`; `Takeoff.objectives_met`). The mission list then says so, and a "take off" button appears at the lander
  (T, or Back / View on a controller).
- The whole crew must be within 22 m of the lander; otherwise they are called and you get a toast.
- `stage_def.gd`, `stage.gd`, `stage_sky.gdshader` the planets: table, builder, sky
- `takeoff.gd`: like the intro, a pure function of one clock. Crew walk to the ladder and climb in one by one,
  the props are collected, ladder and hatch close, the engines light, a 3 s climb, fade to black, then a
  summary card ("Fly to <next>" / Quit). Stations and beacons shrink and fly into the hatch.
  At the end the planet is marked finished (saved) and the ship cargo, crew bags, blueprints and research
  points are captured in `StageDef.carry` and put on the next world (`Main._apply_carry`). Space, Enter, Esc, A or Start skip to the card.
- Test: `tests/t_takeoff.gd`; screenshots: `tests/shot_takeoff.gd`.

## Planets (phases 9 to 11)
Four stages, one table: `stage_def.gd` (`StageDef.DEFS`). `stage.gd` turns an entry into a world: sun and
ambient light, the sky, fog, bodies hanging in the sky, the ground material and scattered scenery. To add a planet
add an id to `StageDef.ORDER` and copy an entry in `DEFS`.

| Stage | Ground | Sky | Extras |
|---|---|---|---|
| Moon | grey craters | black, Earth, stars | the original |
| Mars | red-orange sand, rugged ridges, few craters | dusty orange-yellow, haze, two small moons | rocks, 1.25x gravity |
| Aldebaran | purple sand ripples and pebbles, glints | pink with sparkles, ringed giant planet | glowing crystals, 0.8x gravity |
| Glacier | blue ice with frost lines and cracks, glossy | dark, stars, slow green/violet aurora | ice spikes |

- The sky is `stage_sky.gdshader` (a sky shader measured against the local "up", so it is right all round
  the planet); the ground is `moon_surface.gdshader` with extra switches (rugged, ripple, sparkle, ice).
- Pick a planet with `--stage=mars` (or `MOONSPROUT_STAGE=ice`). The take-off card flies on to the next one
  ("Fly to ..."), and after the last one offers the Moon again. Saves remember their planet.
- Each planet has its own five beacon missions (`Beacon.MISSIONS`, `StageDef` "beacons"), a goal instead of the
  dark gate (Mars: ridge relay, Aldebaran: heart crystal, Glacier: aurora pylon; `goal.gd`), its own finds lying
  about (`finds`, e.g. iron ore, prism shards, ice cores) and weather particles that follow the camera (dust,
  drifting glitter, snow). Aldebaran adds glowing mushrooms and two harmless glitter sprites (`glitter_sprite.gd`)
  that follow you and shed glitter. Glacier is slippery: `grip` scales acceleration and braking.
- Tests: `tests/t_stages.gd`, `tests/t_planets.gd` (full run on each planet, carry-over, ice slide); screenshots:
  `tests/shot_stages.gd`, `tests/shot_scenery.gd`.

## Sound effects
`sfx.gd` plays `audio/sfx/<name>.wav` on the SFX bus (positional, with a little pitch variation). The files are
generated by `tools/make_sfx.py` (original, synthesised from noise and oscillators, so no licence issues), and any
file can be replaced by a recorded or AI-generated one with the same name (prompt ideas in `tools/README.md`).
- Blowtorch: a flame loop while the skill is held. Pickaxe: swing whoosh and a metal hit on the strike frame.
  Claw: launch, grab, reel-in. Lander: engine roar that follows the thrust, touchdown thud, hatch.
- Also: jump, soft landing, ground pound, hurt, item pickup, beacon chime, gate opening, building.
- Test: `tests/t_sfx.gd`.

## Character look: moulded toy plastic
The crew are built like a toy minifigure, in code (`astronaut_model.gd`), with no photo textures:
- glossy ABS-style plastic (clear-coat) on boxes with chamfered edges (`toy_mesh.gd`, `bevel_box`);
- sculpted hair (`hair_styles.gd`): `wavy`, `bob`, `short`, chosen per role with `hair_style`;
- a printed face on a curved strip over the head (`suit_prints.gd`, `face`): eye colour, brow slope and
  mouth are per role (`eye_color`, `brow_slope`, `mouth_down` in `roles/*.gd`);
- a raised chest control panel (printed screen and keys plus real buttons), collar ring, backpack tanks,
  knee pads, elbow bands, shoulder mission patches and C-shaped clip hands.
`suit_textures.gd` adds brushed metal to steel tools and leather to the engineer's pouch.
The old portrait art is kept in `art/` and can be brought back with `Astronaut.USE_CHARACTER_ART := true`.

## Layout
- Spawn is at the south end of the big platform, heading north (-Z).
- 1 m and 2 m steps on the left (the 2 m one needs a longer jump hold).
- A wall with a 3 m wide gate, 1.3 m clearance: duck to pass.
- A 4 m gap to a second platform: a 100 ms tap jump while moving crosses it.
- The astronaut companions wait at the gate and at ledges. If you get more than
  18 m away they catch up by teleporting behind you.

## Crew
Three astronauts, one `Astronaut` class (`astronaut.gd`). The lead is steered by you, the others
follow. What a character can DO lives in its role, one file each in `roles/`:

| Role | Suit | Tool | Skill today | Planned |
|---|---|---|---|---|
| Explorer (Vicka Romakhova) | orange | climbing axe + rope coil | axe swing | anchor the rope, climb |
| Engineer (Lena Kowalski) | blue | blowtorch (hold), hammer on the belt | torch flame | repair, build |
| Scientist (Rafael Ortega) | green | retractable claw hand (claw-machine style) | claw shoots 4.5 m, grabs, reels in | lab work, planting, experiments |

To change what a character does, override the hooks in its role (`skill_pressed`, `skill_held`,
`skill_released`, `on_tool_hit`, `can()`; see `roles/role.gd`). To add a character: write a `Role`
subclass and add one line to `_spawn_crew()` in `main.gd`.

## Lander and inventory
`lander.gd`: a lunar module a few metres from the spawn point. Within 7 m the HUD offers `[E]` to open the
cargo bay: the ship's 8x8 storage on the left, each crew member's 2x2 bag on the right (`inventory_panel.gd`).
- Drag a stack onto another slot (empty: moves, same item: merges, other item: swaps). Or click, then click.
- Shift+click sends a stack ship <-> the leader's bag. Right-click splits a stack. "Sort" tidies the ship.
- `I` (or the BAG button) opens only the leader's own bag, anywhere on the moon.
- `items.gd` is the item list (name, category, stack size, colour). **Never rename an item id**, old saves use it.
- `inventory.gd` is the grid logic, with no UI. Lander and bags are saved with the game.

## Saving (for contributors)
Saves are JSON files in `user://saves/` (slot 0 = quick save, 1 to 3 = manual). Anything with state
that should survive a save joins the group `saveable` and implements `save_key()`, `save_data()` and
`load_data(d)` (optionally `after_load()`). The full recipe is in the header of `save_game.gd`;
`astronaut.gd` and `main.gd` are working examples. Loading reloads the scene and applies the data
once it is ready. Add new fields freely (read them with `d.get("x", default)`), and bump
`SaveGame.VERSION` only when the meaning of an existing field changes.

## Tests
`GODOT=/path/to/godot tests/run_tests.sh` runs the headless tests (see `tests/README.md`). Please run
it before pushing: it takes about two minutes and catches things like falling off the moon or a
broken save.

## Files
- `main.gd` world, craters, stars, light, spawns everything, rotates the lead
- `astronaut.gd` the crew member: lead movement, hold-to-jump, duck, follower behaviour, skill input
- `sphere_walker.gd` base class: gravity towards the moon centre, surface alignment, smooth rendering
- `roles/` `role.gd` (base + helpers), `explorer.gd`, `engineer.gd`, `scientist.gd`
- `astronaut_model.gd` procedural minifigure astronaut, its poses, tool holding and swing
- `camera_rig.gd` two camera perspectives with collision; keeps a heading along the moon surface
- `hud.gd` right-side buttons, crew card, lander prompt
- `items.gd`, `inventory.gd`, `inventory_panel.gd` items, grid logic and the drag-and-drop screen
- `lander.gd` the lunar module
- `settings.gd` audio buses, volume and controller settings
- `gamepad.gd` Xbox controller bindings, free-look, hints, rumble
- `save_game.gd` save slots (JSON), the `saveable` convention
- `takeoff.gd` the leaving cutscene and summary card
- `pause_menu.gd` Esc menu: save, load, settings
- `tests/` headless tests and `run_tests.sh`
- `footprints.gd` boot prints (pooled, they fade out)

## Round-moon notes
Gravity points at the moon centre, so `up` is the surface normal under the feet. Anything that
rotates things "around Y" or compares against world up is wrong on the side of the moon:
CharacterBody3D needs `up_direction` set every physics step (done in `_align_to_surface`), facing
is a world-space tangent vector (`heading`), and the camera yaw is a heading carried along the
surface, not an angle.

## Tuning
| What | Where |
|---|---|
| Jump heights | `GRAVITY`, `JUMP_START`, `JUMP_HOLD_ACCEL`, `JUMP_HOLD_MAX` in `astronaut.gd` |
| Brightness | `EXPOSURE`, `SUN_ENERGY` in `main.gd` |
| Star count / size | `STAR_COUNT`, `STAR_MIN_SIZE`, `STAR_MAX_SIZE` |
| Crater sizes / counts | `CRATER_SPECS` (count, min px, max px; 10 px = 1 m) |
| Crater relief | `NORMAL_STRENGTH` in `main.gd` (0.25 now; 0.15 soft, 0.5 harsh). Craters look like domes: make it negative |
| Earth size / position | `EARTH_RADIUS`, `EARTH_DISTANCE`, `EARTH_DIRECTION` in `main.gd` |
| Footprint count / fade | `MAX_PRINTS`, `LIFETIME`, `FADE_TIME` in `footprints.gd` |
| Left-drag camera look | `LEFT_DRAG_LOOK` in `camera_rig.gd` |
| Landing dust threshold | `LAND_DUST_SPEED` in `astronaut.gd`; dust size and count in `_make_dust()` in `sphere_walker.gd` |
| Camera framing | `SHOULDER` and `THIRD` in `camera_rig.gd` |
| Follower delay / distance / side | `SLOTS` in `astronaut.gd` |
| Follower catch-up distance | `RECOVER_DISTANCE` in `astronaut.gd` |

## Hair, glitter sprites and sunset on Aldebaran
- Hair: Lena (engineer) has a rounded chin-length **bob** with a curved fringe, Vicka (explorer) has **pigtails** with yellow hair ties and bangs, Rafael keeps his short hair, now with a small quiff (`hair_styles.gd`). `tests/shot_hair.gd` renders head close-ups.
- Glitter sprites now **gather** loose glitter within 15 m (up to 4, the orb swells a little) and tip it out near the lead when they come close. They still shed a little glitter now and then.
- Aldebaran has a **day/night cycle** (`"cycle"` in `stage_def.gd`, 240 s per day): the light dims toward sunset (never below about a third of the sun) and the glowing mushrooms shine up to three times brighter. `tests/t_aldebaran.gd` covers it.

## Controller button pictures
With a controller the HUD and the help page show Xbox-style button pictures instead of "(Y)": a dark disc with a bold coloured letter (A green, B red, X blue, Y yellow), bumpers LB/RB, triggers LT/RT, stick clicks L3/R3, a D-pad with the pressed arm lit, Start (menu) and Back (view). They are original SVG drawings in `art/buttons/`, generated by `python3 tools/make_button_icons.py` (edit colours or shapes there and re-run). `Gamepad.set_hint(button, action, label)` picks the picture or the keyboard "[E]" text, and `Gamepad.hint_row(text)` builds the help-page cells. The keyboard still shows text hints. `tests/t_glyphs.gd` checks every button name has a picture.

## Faces
The printed face is drawn in code (`SuitPrints.face`) in an anime style: big glossy eyes with a thick lash line and flick, a shaded iris with two highlights, curved brows, rosy cheeks with hatch strokes, a tiny nose and a small smile. It is a band on a curved mesh that **wraps 110 degrees round the cylinder head**, so it bends with the head (the old one was a narrow patch). Each role still sets eye colour, `brow_slope` and `mouth_down` (kept gentle).

To use your own face art instead, drop a picture named `art/faces/<role>_wrap.png` (engineer, explorer, scientist), about 384 x 160 pixels (wide, 12:5), into the project. It is wrapped round the head the same way, with transparent parts showing the skin colour. Eyes should sit between 25% and 85% of the height: the fringe covers the top and the neck ring the bottom. `tests/shot_faces.gd` renders close-ups.

Rafael (scientist) uses your angry-face picture (printed 1.4x, `SuitPrints.WRAP_SCALE`): `art/faces/scientist_wrap.png`. The band's width follows the picture's shape (so it is not stretched), the edges are feathered, and his skin colour is set to match. Delete that file to go back to the drawn face.

Lena (engineer) and Vicka (explorer) now use the face picture you generated (`art/faces/engineer_wrap.png`, `explorer_wrap.png`; Vicka's is the same face with blue-grey eyes). The drawn anime face in `SuitPrints.face` is only the fallback for a role with no `_wrap.png`.

## Minimap
A round radar in the top-right corner (`minimap.gd`, built by the HUD). The white arrow in the middle is the lead and "up" on the map is where the camera looks. Square = lander (base), coloured dots with a white ring = the other crew, orange = friendly drones, red = hostile ones (Mars rovers, guards), yellow circles = beacons still to fix (green when fixed), purple = the stage goal, big pulsing red = a boss. It measures distance over the round surface (50 m to the rim); anything further sits dimmed on the rim in its direction. `tests/t_minimap.gd` covers it.

## Studs (coins) and the profile
Spinning gold **studs** lie around every planet in short trails (worth 1), with rings of blue ones (worth 3) hanging about 7 m up that you reach with the jetpack. Defeated drones pop 4 to 6 studs and a fixed beacon pops 14. Everyone in the crew picks them up just by walking into them (`stud.gd`). The wallet is shown top right, next to the radar. It lives in the **profile** (`profile.gd`, `user://profile.cfg`), not in a save slot: your studs, the cosmetics you own and what each character wears stay when you load an older save. The remaining studs of a planet are saved with the world (`world_state.gd`). Note for contributors: do not name a static function `reload()` in a script, `Script.reload()` already exists and wipes the static variables. `tests/t_studs.gd` covers it.

## Idle actions
Stand still for 6 seconds (`Astronaut.IDLE_AFTER`) and each character does something silly until you move or press anything (followers do it too when they are standing about):
- **Rafael (scientist):** leans back, looks up, follows invisible butterflies with his eyes and snaps at them with the claw hand, each catch a soft pastel pop.
- **Vicka (explorer):** winds up and throws a copy of her axe at the ground ahead; it sticks in, stays a second, shrinks away with a puff; a new one appears in her hand.
- **Lena (engineer):** holds the blowtorch like a microphone, free hand waving, swaying, with coloured music notes floating over her head (no sound).

To give a role its own idle, override `idle_begin`, `idle_step(user, t, delta)` and `idle_end` in its role script: set `user.model.idle_arm_l`, `idle_arm_r` and `idle_lean` and the model blends them in. Effects live in `idle_fx.gd`. `tests/t_idle.gd` and `tests/shot_idle.gd`.


## The Moon Stomper (final boss)
The moon no longer ends at a dark-side gate. When the fifth beacon comes online, a **Moon Stomper** (a four-legged
walking tank, `walker_boss.gd`) drops about 50 m from the lander. It walks after the crew, fires slow bolts
(jump them, warned by a red eye) and stomps (jump when its leg comes down). Hit the glowing core under its belly:
20 hit points, a health bar appears at the top. Beating it rains studs and unlocks take-off.
`boss_fight.gd` owns the fight, saves it (`boss`) and runs the **boss music**: a 140 bpm beat loop
(`audio/sfx/boss_beats.wav`) that fades in over the normal music as the crew get within about 75 m of the walker.
The old gate still exists for tests: set `StageDef.force_gate = true` before loading the scene.

## Selfie photo mode
Press **P** (controller: hold **Back**, press **X**). The crew squeeze together in front of a slightly tilted
"phone" camera and strike poses, all different: **hand heart**, **blow a kiss** (a heart flies at the camera),
**double peace sign with one leg kicked up**, **star**, **victory cheer** and **superhero**. The lead always gets one
of the first three. **Space/Enter/A** runs a 3-2-1 and saves the picture to `user://photos/`;
**Tab/RB** deals new poses; **Esc/B/P** goes back. Code: `selfie_mode.gd` (the `POSES` table is just arm, leg and
torso angles, so adding a pose is one entry) and the `selfie_*` blend in `astronaut_model.gd`.

## Wardrobe (cosmetics)
Pause menu -> **Wardrobe**. Pick a crew member, flip through **suit colours**, **gloves** and **funny hats** (party,
chef, propeller beanie that spins, cowboy, royal crown) with the arrows, a little model turns round to show it, and
press Buy (paid in studs) or Wear. Everything is in `cosmetics.gd` (`ITEMS`: slot, name, cost, colour); a new hat also
needs a case in `AstronautModel._build_hat`. What you own and wear is saved in the profile (`user://profile.cfg`, not in
save slots), and applied by `Astronaut.refresh_look()`.

## Planned: co-op and more ideas
Two-player split-screen co-op is planned in [docs/COOP_PLAN.md](docs/COOP_PLAN.md) (not built yet), together with the list of
further ideas.
