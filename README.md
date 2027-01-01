# Einhand-Racer

A 3D arcade racer you can play with one hand ("Einhand" is German for "one hand").
Runs in the browser on PC and phone. The game is available in English and German.

**[Play it now in your browser](https://gunrot.github.io/einhand-racer/)**

![Cockpit and overview camera](docs/cameras.jpg)

- Fourteen scenes: coast, desert, an African savanna with a crossing wildebeest herd, a lava tube, elephants in the ford and a race against a steam train, forest, vineyards, two mountain passes, a North Sea coast where the road splits in two and the tide decides whether you can take the mudflats, a jungle valley with a river gorge, a waterfall and an overgrown temple, a big city, a rusty Detroit with iron columns in the road and a drawbridge jammed half open, a back garden seen from a toy car seven centimetres long, with a cat, a lawn sprinkler and a snail that has right of way, the real town of Fürth in Bavaria and a 19 km country lap through the real Hickengrund in the Siegerland (plus a village loop at true road width), both built from open map data
- Three modes: Race, Hunt and Endless
- Time gates, traffic lights with cross traffic, ramps and flips, drifting, turbo, police, takedowns
- Six cars to choose from: a fast sports car, a tough SUV, a nimble small car, a powerful V8 that loves to drift, an electric car that charges its turbo while braking and a pickup that charges it with jumps
- A garage to make each car your own: paint, second colour, finish, wheels, tyre rings, turbo light and licence plate
- Three cameras: behind the car, overview, and a cockpit with a working rear-view mirror
- Three routes in twelve of the scenes, from alpine hairpins to a cloverleaf, each with its own records and leaderboard
- Any scene at any time of day, in spring, summer, autumn or winter, in sunshine, fog, rain, thunderstorm, sleet or snow

![Night, winter night, thunderstorm and clear winter day](docs/weather.jpg)

## Play

Open https://gunrot.github.io/einhand-racer/. On an iPhone, open it in Safari and choose
Share, then Add to Home Screen, to install it as an app in full screen. On Android and iPad the game switches to full screen
when you start driving; you can turn this off in the settings.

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

The car accelerates on its own. On Easy it also follows the bends almost by itself. On Normal you have to steer through them,
and on Hard it pays to brake or drift in tight corners.

## Repository

| Folder | Contents |
|---|---|
| `web3d/` | The game, built with three.js |
| `tools/` | Builds the map and car data, `node tools/test.mjs` tests the game |

The first version, built with Godot 4, is kept under the tag [`godot-v1`](https://github.com/gunrot/einhand-racer/tree/godot-v1). Its README is in German.
A later port to Godot 4.7, with the sports car and some of the scenes, is kept under the tag [`godot-v2`](https://github.com/gunrot/einhand-racer/tree/godot-v2/godot).

## License

[MIT](LICENSE), © 2026 gunrot. Third-party parts keep their own licenses.

## Credits

Music by **Umplix**, **Ragnar Random**, **Jason Shaw** and **HoliznaCC0**.
SUV model by **Nieve5677**. Textures from **Poly Haven** and **ambientCG**. Built with **three.js**, the earlier versions with the **Godot Engine**.

The full list with authors, links and licenses: **[CREDITS.md](CREDITS.md)**. It also runs as credits in the game menu.
