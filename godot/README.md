# Einhand-Racer (Godot 4)

A port of an earlier state of `web3d/` to Godot 4.7, in English and German. It has the sports car and eight scenes;
the SUV, the newer scenes and routes and the later changes to driving and graphics are missing. The neon signs in the city stay German.

To open it, choose *Import* in Godot, select `godot/project.godot` and press F5. No add-ons needed.

Controls: ← → steer, ↑ turbo, ↓ brake (with steering: drift), ↑ ↓ flip in the air. C changes the camera, Esc pause, M music,
F3 diagnostics, F11 full screen.
Mouse or finger: hold and drag. The car accelerates on its own.

| File | Contents |
|---|---|
| `main.gd` | Start-up, input, screens, quality control |
| `game.gd` | Driving, traffic, rivals, ramps, flips, lives, time gates, traffic lights, cameras |
| `mood.gd` | Time of day, weather and winter: changes the light of a track |
| `cockpit.gd` | Cockpit: steering wheel, instruments, rear-view mirror |
| `track.gd` | Loads track data, position and height at any point |
| `world.gd` | Builds the track: meshes, materials, sky, sun, water, weather |
| `car.gd` | Cars from mesh, paint shader and wheels |
| `fx.gd`, `blur.gd` | Smoke, sparks, skid marks, motion blur |
| `hud.gd`, `sound.gd` | Menu, settings, display, sound |
| `lang.gd`, `diag.gd` | English texts, diagnostics overlay (F3) |
| `shaders/` | Terrain, road, foliage, paint, sky, water, facades |
| `data/` | Tracks and cars, exported from the three.js version (`tools/datenexport/`) |

## Changing tracks

Layout, light, plants and buildings are defined in `web3d/js/themes.js`. Export again afterwards:

    pip install playwright zstandard && playwright install chromium
    python godot/tools/datenexport/export.py

Add a track name to export just that track, or `autos` for cars and cockpit only.

## Testing

`godot --headless --path godot -- sim costa,wald race,jagd` lets the autopilot drive and prints statistics.
`godot --headless --path godot -- ampel stadt` checks that waiting at a red light is safe.
`godot --path godot -- shot costa race 0.12 1.5` saves pictures to `/tmp` (Linux). `ER_COND=nacht,regen,winter` and
`ER_VIEW=cockpit` choose conditions and camera.
