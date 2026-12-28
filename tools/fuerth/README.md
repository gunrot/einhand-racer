# Map data for the Fürth scene

`web3d/js/fuerth.js` and `web3d/tex/fuerth.jpg` are generated here. The source files are too large for this repository.

1. Buildings: download the LoD2 tiles `642_5480`, `642_5482`, `644_5480` and `644_5482` (CityGML) from
   https://geodaten.bayern.de/opengeodata/ (Bayerische Vermessungsverwaltung, CC BY 4.0).
2. Streets, railway, trees, parks: run this query at https://overpass-turbo.eu and save the raw data as `osm.json`
   (© OpenStreetMap contributors, ODbL):

   ```
   [out:json][timeout:120][bbox:49.460,10.970,49.486,11.020];
   (way[highway];way[railway];way[waterway];wr[natural];wr[landuse];wr[leisure];
   node[natural=tree];way[name][building];nwr[historic];nwr[tourism=artwork];
   nwr[amenity=fountain];way[man_made=bridge];);
   out geom;
   ```
3. Roof colours, trees, terrain and ground: from the same site the tiles 643–645 / 5480–5482 of DGM1 (terrain), DOM20 (surface)
   and DOP40 (aerial picture), in folders `dgm1/`, `dom20/` and `dop40/`.
4. `stil.json` holds the building style per house and what is known about single houses (wall colour, storeys, oriels, balconies, tint of the ground floor), by Gunnar,
   with facts from the monument list (see CREDITS.md) and where there is a shop (OpenStreetMap).
   `eckhaus.py` holds measured fronts, also by Gunnar: the corner building Fichtenstraße 43/43a and Benno-Mayer-Straße 6/8 with the long
   house beside it, the Comödie, the brewhouse and the Malzböden of the Humbser brewery.
5. `pip install numpy scipy shapely matplotlib opencv-python-headless`, then in this folder:
   `python3 auszug.py <folder with the .gml files> 642_5480 642_5482 644_5480 644_5482`,
   `python3 karte.py` (finds the lap and draws a map), `python3 zuschnitt.py <folder with the .tif folders>` (crops the tiles),
   `python3 luft.py` (measures roofs and trees, writes the ground picture), `python3 bau.py` (writes `web3d/js/fuerth.js`).

6. `node nachtrag.mjs osm_nachtrag.json` runs last, after every `bau.py`. It changes `web3d/js/fuerth.js` in place and can be run again:
   it closes missing house walls, adds large houses next to the road that the building model lacks, gives houses without a height one (`OHNE`), and adds fences and walls.
   School grounds that are partly fenced on the map get a closed fence; those pieces are a guess, not map data.
   Without a file only the house walls are redone. `osm_nachtrag.json` is the raw data of this query (© OpenStreetMap contributors, ODbL):

   ```
   [out:json][timeout:90][bbox:49.460,10.970,49.486,11.020];
   (way[building];way[barrier];way[amenity=school];);
   out geom tags;
   ```

The floor plan is enlarged by 30 %, tight corners are widened and houses next to the road are moved outwards.
