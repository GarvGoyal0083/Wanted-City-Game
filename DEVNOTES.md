# Wanted City

Open-world crime game. Godot 4.7 (Forward+), GDScript. Almost everything (city, cars, lighting, sounds) is built in code; `main.tscn` only holds `scripts/main.gd`.

This project was recovered from the exported WantedCity.exe, because the original folder was lost:
- Scripts match the exported game, but the original comments are gone.
- Models are Godot `.scn` files instead of the original `.gltf` / `.fbx`. Load them with the `.scn` path.
- Textures were recovered from compressed copies, so prefer fresh 2K originals if you replace any.

## Scripts
- `main.gd` game loop, police, shops, weapons, saving
- `missions.gd` the 10 jobs; `hud.gd` HUD, minimap, weapon wheel
- `day_night.gd` sky, sun, weather, quality presets (F1)
- `materials.gd`, `outfit.gdshader` materials; `mesh_batch.gd`, `assets.gd` mesh helpers
- `city.gd`, `city_layout.gd`, `city_dress.gd`, `vegetation.gd` the city; `airfield.gd`, `aircraft.gd` flying
- `car.gd` driving, traffic and police AI; `car_model.gd` car bodies
- `humanoid.gd`, `player.gd`, `pedestrian.gd`, `cop_officer.gd` people; `follow_camera.gd` camera; `audio.gd` sound and radio

## Careful
- The project name is still "Port Verano (prototype)". The save folder depends on it, so renaming it needs a save migration.
- Save file: `user://port_verano_save.json`. Old saves must keep loading.
- Windows export preset is included and needs the Godot 4.7.2 export templates.
