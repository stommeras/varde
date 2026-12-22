# Platforms

The builds, keeping them alike, and the tools for checking an island. [SPEC.md](../../SPEC.md) has
the pitch and the design targets.

## Builds

The game is made in Godot 4.8 with GDScript. It plays in the browser at varde.tommeras.no, and the
same site links to the Windows and Linux downloads on GitHub Releases. A version tag builds and
publishes all three, and the landing page in `site/` deploys from `main` on its own, as
`docs/releasing.md` describes.

- The web build is the `Web` preset in `export_presets.cfg`, with threads, so the island still
  generates on a thread. It needs the `Cross-Origin-Opener-Policy` and
  `Cross-Origin-Embedder-Policy` headers, which varde.tommeras.no sends.
- The web build compiles its shaders while the run's island generates (`game/shader_warmup.gd`), so
  the loading bar moves in jerks on a first visit. Left to the first frame of the run, the
  compiling froze the page for 8 to 10 s after the bar was full. A browser that keeps the compiled
  shaders skips most of it on later visits.
- While the web build downloads, its page (`game/web_shell.html`) shows the landing page's paper
  card over the backdrop with an ink-bordered progress bar that fills marker red. It says in bokmål
  when the browser lacks WebGL 2 or SharedArrayBuffer.
- The desktop builds are the `Linux` and `Windows` presets, x86_64, with the game data inside the
  executable, on Forward+.
- The desktop builds remember fullscreen in `user://settings.cfg` and start in it. The web build
  starts windowed, since a browser enters fullscreen only on a key press or a click. F11 toggles
  fullscreen in every build, and the web build uses the browser's fullscreen. Godot's own Alt+Enter
  shortcut is off, since it wouldn't save the choice.
- The volume is saved in the same file and set at launch, so the title screen plays at it.
- There is no macOS build, because an unsigned macOS app is blocked on its first launch and
  notarizing it needs a paid Apple developer account.

## Keeping the web build alike

The web build has only the Compatibility renderer, so every shader has to look the same there as in
Forward+. Check both after a change to a shader or the light. These rules keep them alike, and the
code comments at each one say why.

- The ramp textures hold linear colors in half floats, not `source_color`, because Compatibility
  doesn't decode a `source_color` texture read with `texelFetch` (`world/ramps.gd`).
- HDR 2D stays off, since it added a second sRGB curve.
- The sun's shadow normal bias is raised, since the default drew shadow acne on sunlit slopes in
  Compatibility (`world/sun.gd`).
- The sun's shadow map reaches `Sun.SHADOW_REACH` toward the sun in Compatibility, since the default
  broke up far mountains' shadows as the camera moved, and lakes flashed (`world/sun.gd`).
- The terrain's shadow copy pushes `VERTEX` in view space, since Compatibility ignores `POSITION` in
  the shadow pass (`world/terrain_shadow.gdshader`).
- Compatibility adds a shadowed light's pass after both passes are in sRGB, so there the lamp's pass
  works out what the sun drew under it and adds the difference (`world/terrain.gdshader`). Inside a
  cast shadow the lamp draws a little dimmer on the web.
- Compatibility draws the window's bars over the game, so the web page sizes its canvas to the
  picture instead (`game/game_window.gd`).
- A browser window can give the picture an odd width or height, which desktop screens don't. There
  the screen's center falls on a pixel's center instead of between pixels, so the dither and the
  ground details' snap move half a pixel (`odd_half()` in `world/dither.gdshaderinc`).
- Compatibility keeps less range past full brightness, so glow halos are smaller and fainter on the
  web.

## Debug tools

- **The debug view** (`debug/debug_view.gd`) shows a generated island's layers as images, with a
  seed field, layer buttons and a free camera, and a 3D view with sliders for the resolution, zoom,
  tilt, summit height and time of day. "Vis alt" marks every cell seen.
- **God mode** (`game/god_mode.gd`) is in debug builds only, and G turns it on and off. It shows the
  whole island without marking any cell, so leaving it shows the fog as the player left it. The
  player walks through anything, fast, and a panel shows what lies under them. The comment at the
  top of the file lists the keys.
- **`debug/shot.gd`** sets up a game state, saves frames and quits. The comment at its top lists its
  arguments.
