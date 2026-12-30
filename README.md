# Wanted City

A 3D open-world crime game for Windows, made with **Godot 4.8**. Steal cars, do jobs for Rosa Calderón,
escape the police and fly over Port Verano, a sunny coastal city with five districts, traffic, people,
a day and night cycle, weather and radio stations.

![Police chase](docs/screenshots/chase.png)

## Screenshots

| | |
|---|---|
| ![Downtown](docs/screenshots/street.png) | ![Old Town](docs/screenshots/old_town.png) |
| ![Motorbike](docs/screenshots/bike.png) | ![Sunset](docs/screenshots/sunset.png) |
| ![Night rain](docs/screenshots/night.png) | ![Plane](docs/screenshots/plane.png) |
| ![Beach](docs/screenshots/beach.png) | ![Gameplay](docs/screenshots/gameplay.png) |
| ![City from above](docs/screenshots/city.png) | |

## Download and play

1. Download [**WantedCity-Windows.zip**](https://github.com/GarvGoyal0083/Wanted-City-Game/releases/latest/download/WantedCity-Windows.zip) and unzip it.
2. Double-click `WantedCity.exe`. No installation is needed.
3. If Windows shows a warning about an unknown publisher, click **More info > Run anyway**.

You need Windows 10 or 11 (64-bit) and a graphics card with Vulkan support.
If the game is slow, press **F1** in the game to choose a lower graphics preset.

## Run from source

1. Download [Godot 4.8](https://godotengine.org/download) (standard version, not .NET).
2. Download this project: **Code > Download ZIP**, then unzip it. Or clone it with git.
3. Open Godot, choose **Import** and pick `project.godot`. The first import takes a few minutes.
4. Press **F5** in Godot to play.

## Controls

| Key | On foot | In a car or on a bike |
|---|---|---|
| W A S D or arrows | Move | Drive and steer |
| Mouse | Look | Look |
| Shift | Sprint | |
| Space | Jump | Handbrake |
| C or Ctrl | Crouch | |
| Left click | Punch or shoot | Shoot |
| Right click (hold) | Aim | |
| Q, or 1 to 4 | Change weapon | Change weapon |
| Tab (hold) | Weapon wheel | Weapon wheel |
| R | Reload | Reload |
| V | First or third person | Driver's seat or chase camera |
| E or F | Get in a vehicle, use a shop | Get out |
| H | | Horn |
| N | | Radio |

| Key | What it does |
|---|---|
| F1 | Graphics preset: Low, Medium, High, Ultra |
| F2 | Change the weather |
| F3 | FPS counter |
| F4 | Show or hide the controls |
| F5 | 60 FPS limit on or off |
| T | Skip 3 hours |
| Esc | Free the mouse |

**Plane:** Shift and Space change the throttle, S lifts the nose, W lowers it, A and D bank.
**Helicopter:** Shift climbs, Space descends, W and S move forward and back, A and D turn.

## How to play

- Start at the yellow **R** marker in Plaza Verano to take jobs from Rosa. There are 10.
- Crimes raise your **wanted level** (0 to 5 stars). Stay out of sight until the stars disappear.
- Buy weapons and armour at **Bullseye Arms**. Repaint your car at the **Spray Shack** to lose the police.
- Go to the **safehouse** and press **E** to save.

## Project folders

| Folder | What is in it |
|---|---|
| `scripts` | Game code (GDScript) and shaders |
| `models`, `characters`, `textures` | 3D models and pictures |
| `sounds`, `music` | Sound effects, voices and radio music |
| `blender` | Blender files and the scripts that build the models |
| `tools` | FPS test |

[DEVNOTES.md](DEVNOTES.md) explains what each script does.

## Credits and licences

Models and textures by other people are listed in [CREDITS.txt](CREDITS.txt) and keep their own licences.
The "Sports Lite" car is **CC-BY-NC 4.0**, so this project can't be used commercially while it is included.
