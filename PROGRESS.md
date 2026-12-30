# Graphics upgrade: progress

Last updated: 28 December 2026. **Work continues on the branch `graphics-upgrade`.** `main` has none of this yet,
and also not the changes from 22 December, which are the first commit on this branch (`516bc70`).

## Done
**Step 1: textures** (commit `10abf70`, undo with `git revert 10abf70`). High and Ultra only.
- Roads, pavements, curbs, lawns and hills: noise against repeating patterns, fine normals, uneven roughness, AO maps, puddles.
- Road markings and walls: wear and stains that differ from place to place. Roofs, bark and hedges: AO maps.
- Low and Medium keep their old materials. Slowdown step 2 (`ease_step`) switches the new ones off.
- Code: `scripts/surfaces.gd`, `surface.gdshader`, `road_paint.gdshader`, and the `DETAIL` part of `kit_wall.gdshader`.
- 13 CC0 maps from Poly Haven (`textures/*_arm.jpg`), listed in `CREDITS.txt`.
- Tested by script in every preset, weather and slowdown step without errors. Not yet tested by hand.

Average FPS at 1080p, old and new materials by turns, traffic frozen, slowdown protection off:
- High: day 78 -> 73, rainy night 74 -> 73 (lowest 62)
- Ultra: day 47 -> 44, rainy night 38 -> 38 (lowest 35)
- Low and Medium: no real difference

## Left
2. Sky: CC0 HDRIs for day, sunset and night, blended with time and weather, sun matching the sun light
3. Shadows that get blurrier with distance
4. Better SDFGI and SSR (no hardware ray tracing on the T1200)
5. Emissive lights: windows, neon, street lamps, headlights, brake lights, glow at night
6. Particles: rain splashes, tyre smoke, sparks, dust, steam, leaves
7. Volumetric lights: lamp and headlight beams, sun rays at sunset
8. Motion blur: a light CompositorEffect, only at high speed, with an on/off setting
9. Colour grade: 3D LUT for day, sunset, night and rain

Steps 2 to 9 are not started. First: test step 1 by hand (F1 to High or Ultra, F2 for rain).

## Known problems
- **Roof gaps:** some sloped roofs have a gap above the wall where the sky shows through. Older than step 1, cause not looked into.
- **Grass through the road on the hill:** the ground covers parts of the road near the lookout. Older than step 1.
- **FPS drops to about 36 on High** in `FPS test.bat`, in single places: Beach road 35.6 before step 1, Downtown 36.1 after it.
  Traffic is live and the slowdown protection can step in during that test, so its results jump around. The exact cause is not known.
- **Heat:** the graphics card reaches about 80 °C and slows down. Let it cool before comparing FPS, and compare old and new by turns.

## Good to know
- Without a save file the game starts on Medium on this PC, where step 1 is not visible.
- Files from 16 to 18 December (Blender files, `.import`, `.uid`) are still not committed.
- Two older models are not CC0: Ninja H2R (CC-BY) and Sports Lite (CC-BY-NC, no commercial use).
