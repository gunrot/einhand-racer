# The SUV

`web3d/models/suv.bin` is generated here from "Opel Grandland X" by Nieve5677 (CC BY 4.0,
https://sketchfab.com/3d-models/opel-grandland-x-9df13722a944446e80093c5edcc397cd).

1. Input is the model sorted into parts, without emblems, lettering, number plates and interior, as the Autostudio demo
   (`tools/prepare-suv.mjs`) prepares it: `raw.json` with `head`, a list of parts (`a` assembly, `m` material, `v` vertices,
   `i` indices, `off` offset), and `raw.bin` with positions and normals (float32) and indices (uint32) of each part.
2. `npm i meshoptimizer`, then `node klein.mjs`: merges and simplifies the parts (930,000 to 51,000 triangles).
3. `pip install numpy embreex trimesh`, then `python3 pack.py`: removes what cannot be seen from outside, calculates
   ambient occlusion and writes `suv.bin`.
4. `node glatt.mjs`: fixes normals of paint and gloss black that no longer match their surface after simplification
   (otherwise reflections zigzag). Works on `suv.bin` directly; running it twice changes nothing.
