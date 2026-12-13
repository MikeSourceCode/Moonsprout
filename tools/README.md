# tools

## make_sfx.py
Synthesises the sound effects in `audio/sfx/` from noise and oscillators (numpy + scipy), so they are original
and carry the repository's licence. `python3 tools/make_sfx.py`, then re-import in Godot.

### Swapping in AI-generated or recorded sounds
`sfx.gd` plays `audio/sfx/<name>.wav`; any mono WAV (44.1 kHz is best) with the same name replaces ours. Loops
(`torch_loop`, `thruster_loop`) should be seamless. Check the licence of whatever you use: Stable Audio Open
output is usable under its community licence; CC0 packs (Kenney, freesound CC0) are fine; keep a note below.
Prompts that suit each name:

| name | prompt idea |
|---|---|
| torch_loop | welding blowtorch flame, steady hiss with small crackles, seamless loop, 2 s |
| thruster_loop | rocket engine roar heard from a distance, low rumble, seamless loop, 3 s |
| axe_swing | quick whoosh of a pickaxe swung through air, 0.3 s |
| axe_hit | pickaxe striking rock, sharp metallic clink with a dull thud, 0.6 s |
| claw_launch | mechanical claw arm extending, servo whir with a pneumatic hiss, 0.5 s |
| claw_grab | metal claw clamping shut, short clunk and clink, 0.3 s |
| claw_retract | servo winding a cable back in, descending whir, 0.5 s |
| hatch | spaceship hatch opening, metal clunk and air release, 1 s |
| land_thud | heavy lander touching down on soft dust, deep thump and dust rumble, 1.5 s |
| ground_pound | heavy impact on ground with debris, big boom, 1.5 s |
| land_soft | soft footfall landing in dust, 0.3 s |
| jump | light puff of a low-gravity hop, 0.2 s |
| hurt | short electric buzz zap, damage, 0.4 s |
| pickup | small bright two-note collect blip, 0.3 s |
| chime | bright bell arpeggio, success, 1.5 s |
| gate_open | deep rising sci-fi drone with shimmer, a barrier opening, 2.5 s |
| build_place | metal clunk, clunk, ratchet clicks, construction placing a module, 0.6 s |

### Sources of any non-synthesised sound
(none yet)
