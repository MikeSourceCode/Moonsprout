# Tests

Headless Godot scripts that play the game's rules without a window: walking all the way round the
moon, camera and WASD directions at several spots, footprints, the shadow wall, crew switching and
tools, saving and loading, audio settings.

    GODOT=/path/to/godot tests/run_tests.sh            # everything
    tests/run_tests.sh t_save t_settings               # some of them

Each prints `ok` / `FAIL` lines and a `RESULT` line. Needs Godot 4.3+.

- The tests never touch your real saves or settings (they use `user://test_saves` and
  `user://test_settings.cfg`).
- Running Godot inside the project folder rewrites the cache in `.godot/`. If that is tracked in git,
  do not commit those changes.
- To add a test: copy a small one such as `t_settings.gd`, `extends SceneTree`, print `ok`/`FAIL`
  lines and `quit()` at the end. The ones that need the world build `res://main.tscn` themselves.
