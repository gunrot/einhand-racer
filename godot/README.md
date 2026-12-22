# Einhand-Racer (Godot 4)

A port of `web3d/` to Godot 4.7 with the same cars, tracks, textures, music and driving rules. The game texts are
in German. Traffic lights, cockpit, overview camera, settings and selectable weather exist only in `web3d/` so far.

To open it, choose *Import* in Godot, select `godot/project.godot` and press F5. No add-ons needed.

Controls: ← → steer, ↑ turbo, ↓ brake (with steering: drift), ↑ ↓ flip in the air. Esc pause, M music, F11 full screen.
Mouse or finger: hold and drag. The car accelerates on its own.

| File | Contents |
|---|---|
| `main.gd` | Start-up, input, screens, quality control |
| `game.gd` | Driving, traffic, rivals, ramps, flips, lives, time gates, camera |
| `track.gd` | Loads track data, position and height at any point |
| `world.gd` | Builds the track: meshes, materials, sky, sun, water, weather |
| `car.gd` | Cars from mesh, paint shader and wheels |
| `fx.gd`, `blur.gd` | Smoke, sparks, skid marks, motion blur |
| `hud.gd`, `sound.gd` | Menu, display, sound |
| `shaders/` | Terrain, road, foliage, paint, sky, water, facades |
| `data/` | Tracks and cars, exported from the three.js version (`tools/datenexport/`) |

## Changing tracks

Layout, light, plants and buildings are defined in `web3d/js/themes.js`. Export again afterwards:

    pip install playwright zstandard && playwright install chromium
    python godot/tools/datenexport/export.py

## Testing

`godot --headless --path godot -- sim costa,wald race,jagd` lets the autopilot drive and prints statistics.
`godot --path godot -- shot costa race 0.12 1.5` saves pictures to `/tmp` (Linux).
