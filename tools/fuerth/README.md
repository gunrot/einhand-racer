# Map data for the Fürth scene

`web3d/js/fuerth.js` is generated here. The source files are too large for this repository.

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
3. `pip install numpy scipy shapely matplotlib`, then in this folder:
   `python3 auszug.py <folder with the .gml files> 642_5480 642_5482 644_5480 644_5482`,
   `python3 karte.py` (finds the lap and draws a map), `python3 bau.py` (writes `web3d/js/fuerth.js`).

The floor plan is enlarged by 30 %, tight corners are widened and houses next to the road are moved outwards.
