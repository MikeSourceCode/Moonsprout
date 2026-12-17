# Two-player co-op: plan (not built yet)

Goal: a second player joins on the same screen, split screen. Player 1 plays as now (a lead plus a companion
following). Player 2 gets **one** character of their own. Either player can swap, but a swap sends your camera to
where that character stands (you "relocate to the other character's position"). Kids 6-12: it must be easy to
start, impossible to get stuck, and never punish the partner.

## What the code assumes today (what has to change)
| Today | Co-op needs |
|---|---|
| `main.player` is *the* lead; `main.cam_rig` is *the* camera; `main.hud` is *the* HUD | A list of **player slots**; `main.player` stays as "slot 0's character" so old code and tests keep working |
| One `InputMap`, actions have no device (`Gamepad` binds device -1 = any) | Per-slot actions (`p2_move_left`, `p2_jump`, ...) bound to one device each |
| `Astronaut.is_lead` + followers walk after the lead; Tab cycles all three | Slot 1's character is *not* a follower and not in Tab's cycle (`player_index`) |
| One `Camera3D` per window; `get_viewport().get_camera_3d()` used by selfie/minimap/intro | One `SubViewport` per player sharing the same `World3D`; each owns a `CameraRig` |
| HUD is one `CanvasLayer` | Per-player panels (hearts, air, role card, skill button, hints) plus shared ones (mission, studs, minimap, toast, boss bar) |

## Design
### Who controls whom
- Slot 0 (P1): lead + one follower, exactly like today. Tab / RB cycles between *their two*.
- Slot 1 (P2): the third character, controlled directly (`is_lead = true`, `leader = null`), never auto-follows.
  If P2 stands still the character just stands still (no AI).
- Default split: P1 = explorer + engineer, P2 = scientist (the claw is fun for a small kid). A "Choose characters"
  card at join time can change it.
- **Swap**: `Swap` button (P2: Y hold / key `Backspace`) shows the three characters; a player can pick any character that
  is *not* the other player's current one. If it is P1's follower the follower becomes P2's and P1's cycle shrinks to
  the characters P1 still owns. The swapping player's camera **glides** to the new character (`CameraRig.set_target` has
  `_glide`) and the old character becomes a follower of the nearest player. Nothing teleports: you *relocate your view*
  to where that character stands, so the team never gets pulled apart by a swap.
- "Trade places" (both players press swap together): the two controlled characters exchange owners, again no teleport.

### Screen
- Two `SubViewportContainer`s side by side (vertical divider; 16:9 gives two near-square views). Each viewport has its
  own `CameraRig` and `Camera3D`; both share `get_viewport().world_3d`. One player = a single full-size viewport
  (identical to today's rendering, so solo play pays nothing).
- When the partners are within ~12 m the divider can fade and the views merge (nice-to-have, phase 6).
- Render cost doubles; add a Settings switch "Split-screen quality" (shadow distance and glow off for slot 1's view).

### Input
- P1: keyboard + mouse **or** pad 0. P2: pad 1, or (no second pad) keyboard cluster `I J K L` + `U` jump, `O` skill
  with P1 on `WASD`. The pause menu has a "Players" page: press A on a free pad (or Enter on the keyboard) to join.
- Implementation: `Gamepad.register_actions(slot)` builds the same action set with a `p<slot>_` prefix and
  `device = pad`. `Astronaut` gets `var actions := &""` prefix and reads `Input.get_vector(actions + "move_left", ...)`.
  Rumble goes to that pad only (`Gamepad.rumble(weak, strong, time, device)`).
- On-screen hints (`Gamepad.hint`) follow each player's device.

### HUD
- Per player (inside their viewport): hearts, AIR bar, role card, skill button, bag, hint row.
- Shared (centre top / corner): mission tracker, stud wallet, minimap (shows both players' characters), toasts, boss bar.
- Studs: one shared wallet (the profile). Cosmetics are per character as today.

### Rules that must stay kid-friendly
- Fainting: the character wakes at the lander like today, **and** a standing partner can revive them early by standing
  next to them for 2 s (heart effect).
- Beacon jobs still need the right *role*, so the players have to cooperate to finish the five beacons.
- Boss: 1.5x health in co-op; both players' attacks count.
- The camera never shows a black "dead" half: a fainted player's view glides to the lander.
- Cargo, build mode and the lander bay are shared; only one player can have the bay open at a time (the second sees
  "Your friend is using the cargo bay").
- Save slots store `players: [{index, device_kind, character}]`; loading a co-op save with one pad asks to continue solo
  (the second character becomes a follower again).

## Build order (each step ships and keeps solo play unchanged)
0. **Player slots**: `PlayerSlot` {index, character, cam_rig, hud, actions}; `main.player` stays as an alias. No visible change. Tests pass as before.
1. **Per-slot input**: prefixed actions, device binding, join/leave in the pause menu, second character takes direct control.
2. **Split screen**: SubViewports sharing one world, two `CameraRig`s, solo = one full viewport. Fix `get_camera_3d()` users (selfie, minimap rotation, intro, boss shake).
3. **HUD split**: per-player panels vs. shared widgets.
4. **Swap and revive** rules above.
5. **Polish**: merge views when close, co-op boss HP, character chooser, co-op save fields, controller hints per device.
6. **Tests**: headless tests drive `Input.parse_input_event` with `device = 1`; screenshot test for the split layout at 16:9 and 4:3.

## Questions for later
- Is local keyboard-sharing worth it, or is "second controller only" enough for kids?
- Should the second player be allowed to pick the *engineer* (needed for most beacons)? If P2 never takes the engineer the build mode lives with P1.
- Do we show both players' studs separately? (Proposal: shared.)

# Other ideas worth considering
Already built from the shortlist: studs, jetpack, minimap, idle actions, boss and boss music, selfie mode, wardrobe.
Left, roughly in order of "fun per effort" for kids 6-12:
1. **Heart pieces**: 4 found = a 4th heart (Zelda). Hidden under rocks, in rings of studs, as boss reward.
2. **Secrets under rocks**: a ground-pound next to a suspicious rock reveals studs or a heart piece. The explorer's axe also cracks them.
3. **Hint sprite**: the glitter sprites point (a trail of sparkles) to the next beacon if you stand still for 20 s.
4. **Collection book** (Pokedex style): every item, creature and place discovered fills a page with a sticker. Pages give studs.
5. **Pets**: a small robot or space-bunny that follows and digs up studs; unlocked with studs.
6. **Mini-games**: a lander-landing game, a star-catching jump game, a rock-skipping game, all 30 s long and score-based.
7. **Per-planet gadgets**: Mars boots (no slipping), ice crampons, fantasy glide cape; unlocked after each boss.
8. **Bosses for each planet**: Mars rover mothership, fantasy dragon, ice yeti-bot, each with one weak spot and one telegraphed attack.
9. **Photo album**: a gallery page for the selfies, with stickers and frames bought with studs.
10. **Daily star**: one tiny optional task a day ("find 3 sprouts") for a bonus stud rain.
11. **Accessibility for little ones**: an "easy" toggle (more hearts, slower bolts, bigger jump window).
