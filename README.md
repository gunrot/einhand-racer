# Einhand-Racer

A 3D arcade racer you can play with one hand ("Einhand" is German for "one hand").
Runs in the browser on PC and phone. The game is available in English and German.

**[Play it now in your browser](https://gunrot.github.io/einhand-racer/)**

![Cockpit and overview camera](docs/cameras.jpg)

- Seven tracks, from a coast at dusk to a rainy night city
- Three modes: Race, Hunt and Endless
- Time gates, traffic lights with cross traffic, ramps and flips, drifting, turbo, police, takedowns
- Three cameras: behind the car, overview, and a cockpit with a working rear-view mirror
- Any track at any time of day, in fog, rain, thunderstorm, sleet or snow

![Night, winter night, thunderstorm and clear winter day](docs/weather.jpg)

## Play

Open https://gunrot.github.io/einhand-racer/. On an iPhone, open it in Safari and choose
Share, then Add to Home Screen, to install it as an app.

To run your own copy, start a small local server
(browsers do not load JavaScript modules by double-click):

    cd web3d
    python -m http.server 8000

Then open http://localhost:8000. For installing on Android or PC,
see [web3d/README.md](web3d/README.md).

| Control | Keyboard | Touch |
|---|---|---|
| Steer | ← → | drag your thumb sideways |
| Turbo | ↑ | push up |
| Brake, drift with steering | ↓ | pull down |
| Flip in the air | ↑ ↓ | push up or pull down |
| Change camera | C | camera button |
| Pause | Esc | pause button |
| Music on/off | M | settings |
| Diagnostics (frame rate, stutters) | F3 | settings |

The car accelerates on its own.

## Repository

| Folder | Contents |
|---|---|
| `web3d/` | The game, built with three.js. This is where new features go first |
| `godot/` | A port to Godot 4.7 with the same cars, tracks, driving rules and settings, in English and German |
| `legacy/` | The first version, built with Godot 4 (git tag `godot-v1`). Its README is in German |

To open a Godot version, choose *Import* in Godot and select `godot/project.godot` or `legacy/project.godot`.

## License

[MIT](LICENSE), © 2026 gunrot. Third-party parts keep their own licenses:

- Music, textures and the car models in `legacy/`: CC0
- three.js: MIT. Barlow Condensed font: SIL Open Font License 1.1
- `legacy/` add-ons Sky3D and GUT: MIT. Milky Way panorama: ESO/S. Brunier, CC BY 4.0

Details: [web3d/CREDITS.txt](web3d/CREDITS.txt), [godot/CREDITS.txt](godot/CREDITS.txt) and the license files in `legacy/`.
