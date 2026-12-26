# Junction Estate asset credits

**NB — NO DOWNLOADS.** Use only files and tools already on this computer. Do not download or install anything.

Nairobi Underground is a JUNCTION ESTATE Windows playtest built with Godot 4.8.
The project team created the district, hatchback, runner, match ball, dispatcher,
organizer, challenge gates, signs and interface using Godot primitives and code.
The accompanying GODOT-LICENSES.txt contains the engine license and component
notices generated from the bundled engine for the Windows playtest.

All Phase 5 assets are original procedural work created for Nairobi Underground by Codex on 17 December 2026. The game generates them locally from the source files below. No third-party recordings, models, textures, brands or music are bundled.

| Source | Work |
| --- | --- |
| world/JunctionEstate.gd | Layered skyline, streetlights, tree canopies, market counters, shop lettering and striped shelter trim |
| world/StreetLife.gd | Matatu bodies, liveries, brake lights, route boards, walking figures, synthesized impacts, traffic noise, crowd swell and engine tones |
| world/Midnight.gd | Window and sign lighting, rain streaks, emergency markers and synthesized storm audio |
| vehicles/Bodywork.gd | Crew liveries, roof stripes, scuffs and headlights |
| world/RainSurface.gdshader, Masonry.gdshader and Clouds.gdshader | Locally generated surface grain, wet asphalt, skyline windows and cloud cover |
| core/Coachwork.gd, actors/Player.gd, vehicles/Glass.gdshader and GroundShade.gdshader | Rounded vehicle and character parts, tinted glass, contact shadow and tail lamp reflections |
| vehicles/Enamel.gdshader and Transit.gdshader | Contoured hatchback paint, arches, roof stripes and matatu detailing |
| world/Flats.gdshader and JunctionEstate.gd | Apartment glazing, room lights, balconies, tanks, shopfronts and garage fittings |
| ui/NightMap.gd and activities/LastLight.gd | District map, race gates and garage interface |

These assets are part of the project source. No separate third-party asset license or attribution is required for these procedural additions. Godot and its built-in resources retain their own licenses.

## Driver style • 23 December 2026

The animated driver, headwear, clothing, trainers and wardrobe preview in
`actors/DriverLook.gd` and `ui/Wardrobe.gd` are original procedural work for
Nairobi Underground. They reuse the project's rounded geometry and mesh
batching. No external character models, textures or logos were added.

## Signal Break • 23 December 2026

The crew drone, twin roof emitters, beam and striped lane in
`activities/SignalBreak.gd` are original procedural geometry for Nairobi
Underground. The firing, warning and impact cues use original synthesized
waveforms. No external sound samples, textures or models were added.

## A2 Launch • 23 December 2026

The standing start reuses the project's original Ridge gate geometry.
The mint lane markings in `activities/Launch400.gd` and countdown lights
in `ui/WireBoard.gd` are generated in Godot. No imported assets were added.

## Driving audio • 23 December 2026

`core/DriveAudio.gd` synthesizes the original countdown, start and upshift
tones and a loop of filtered wind noise. The mixer preview reuses the
upshift tone. Tunnel reflections use Godot's built-in stereo delay.
No external recordings or samples were used for these sounds.

## A2 solo ghost • 24 December 2026

The blue pace coupe in `vehicles/PaceCar.gd` is original geometry built
with Godot's SurfaceTool. It uses vertex colours and no external model,
texture or recording. Playback comes from the driver's own solo run.

## December 26, 2026 • Workshop liveries

Codex created the Apex, Chequer, Sunset and Voltage patterns for Nairobi Underground using body coordinates in vehicles/Enamel.gdshader. They use no external images or decals.
