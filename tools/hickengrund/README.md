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

The lap keeps its real length of 19 km. Tight corners are widened to a radius of about 60 m, houses next to the road are
moved outwards because the road is wider than in reality, and a few are left out so that the church in Niederdresselndorf
can be seen from the road. Roof shapes, house heights and colours are not in the map data; the game makes them up.
