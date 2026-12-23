# Einhand-Racer (web version)

The game, built with three.js. No build step, no dependencies to install.
`.gdignore` keeps Godot out of this folder.

Start (modules do not load by double-click, hence the small server):

    cd web3d
    python -m http.server 8000

Then open http://localhost:8000.

| File | Contents |
|---|---|
| `js/themes.js` | All scenes: layout, light, colours, plants, buildings (new scene = new entry), plus time of day, weather and winter |
| `js/track.js` | Road layout, terrain height, ramps, time gates and crossings |
| `js/light.js` | Sky, haze, baked shadows |
| `js/world.js` | Terrain, road, water, plants, structures |
| `js/car.js` | Car bodies, paint, wheels |
| `js/cockpit.js` | Cockpit: interior, instruments, rear-view mirror |
| `js/game.js` | Driving, traffic, rivals, ramps, lives, traffic lights, cameras |
| `js/solid.js` | Car outlines for collisions, walls and ground contact |
| `js/post.js` | Glow, motion blur, colour grading |
| `js/fx.js`, `js/audio.js` | Effects and sound |
| `js/main.js`, `index.html` | Menu, settings, display, controls |
| `js/i18n.js` | English texts |
| `js/credits.js` | Credits and music titles (keep in step with `../CREDITS.md`) |
| `js/diag.js` | Diagnostics overlay (F3): frame rate, stutters |

Code comments are in German.

## Languages

The German texts in the code are the keys, `js/i18n.js` holds the English versions. For a new text, write
`tr('…')` in the code and add a line to `js/i18n.js`. The game follows the browser language; players can
change it in the settings.

## Install as an app

GitHub Pages can host the game straight from the repository (once: Settings > Pages > Source "Deploy from a
branch", branch `main`, folder `/ (root)`). Every push to `main` then updates it. The address in the root folder
forwards to `web3d/`. Open it and install:

- iPhone: Safari, Share, Add to Home Screen
- Android and PC: Chrome or Edge, Install app

`sw.js` keeps a copy of the game, so it also runs offline after the first visit. With a connection, the latest
version always loads.

## Sources and licenses

The code is under the [MIT License](../LICENSE). Music and textures are CC0, three.js is MIT, the font is
SIL OFL. Details in [CREDITS.md](../CREDITS.md) and `CREDITS.txt`.
