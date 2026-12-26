# Map data for the Hickengrund scene

`web3d/js/hickengrund.js` is generated here. The source files are not part of this repository.

1. Roads, buildings, forest, streams, railway: run this query at https://overpass-turbo.eu and export the raw data
   (© OpenStreetMap contributors, ODbL). Store it as `hick.json.gz`: a list of objects with `y` (n, w or r), `i` (id),
   `t` (tags) and `p` (node: lat, lon), `g` (way: list of lat, lon) or `m` (relation: list of role and geometry):

   ```
   [out:json][timeout:180][bbox:50.670,8.060,50.775,8.205];
   (way[highway][highway!~"path|footway|steps|cycleway"];way[railway=rail];way[building];way[waterway];
   wr[natural];wr[landuse];wr[leisure=park];node[natural=tree];node[place];node[natural=peak];
   way[man_made=bridge];nwr[historic];way[barrier=wall];node[ele];);
   out geom;
   ```
2. Elevation: the four Terrain Tiles `terrarium/11/{1069,1070}/{687,688}.png`, stored as `h1069_687.png` and so on
   (https://registry.opendata.aws/terrain-tiles/).
3. `pip install numpy scipy shapely matplotlib pillow`, then in this folder:
   `python3 route.py` (finds the lap), `python3 karte.py` (draws a map),
   `python3 bau.py 62 ../../web3d/js/hickengrund.js` (writes the game data).
4. Buildings in the centre of Niederdresselndorf, the petrol station and the pharmacy: run this query at https://overpass-turbo.eu, export the
   raw data as `osm_nachtrag.json` and run `node nachtrag.mjs osm_nachtrag.json` after every `bau.py`, before `luft.mjs`:

   ```
   [out:json][timeout:60][bbox:50.7195,8.128,50.7295,8.147];way[building];out geom;
   ```
5. Aerial data by Geobasis NRW (Datenlizenz Deutschland – Zero – 2.0, no key needed). Store in one folder:
   - `rgb.png` and `nir.png`: WMS `https://www.wms.nrw.de/geobasis/wms_nw_dop`, layers `nw_dop_rgb` and `nw_dop_nir`, EPSG:25832,
     box 433700,5617728,440804,5624280, 3552 x 3276 pixels, PNG
   - `h00.tif` to `h11.tif` (first digit west to east, second south to north): WCS `https://www.wcs.nrw.de/geobasis/wcs_nw_ndom`,
     coverage `nw_ndom`, each a quarter of that box, `SCALEFACTOR=0.25`, TIFF

   Then run `node luft.mjs <folder>` (Node 22 or newer, no packages) after every `bau.py`. It adds clearings, broadleaf and conifer forest,
   single trees, roof colours and house heights to `hickengrund.js` and writes `boden.png`. Save that as
   `web3d/tex/hickengrund.jpg`, JPEG quality 72.

The lap keeps its real length of 19 km. Tight corners are widened to a radius of about 60 m, houses next to the road are
moved outwards because the road is wider than in reality. Houses are only left out where the wider road or a junction with
traffic lights needs the space. Roof shapes and wall colours are not in the data; the game makes them up.
