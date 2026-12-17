# Nairobi Underground

**NB — NO DOWNLOADS.** Use only files and tools already on this computer. Do not download or install anything.

**Game design and technical plan • Draft 01**  
Windows PC · Offline single player · Third-person 3D · Godot 4 Compatibility · GDScript

## Midnight Blackout update • 17 December 2026

Junction Estate now opens at night. Press G at Junction Garage and choose 1 to start Last Light. Press 2 before starting to change the two opponents. Redline defends its lane, Phantom carries speed through bends and Kingsway favors straight roads. Follow five gates to the bridge, escape the pursuit at Soko and return for payment. The garage sells repairs, engine and brake upgrades, wet tires and roof stripes. The optional Before Kickoff delivery still unlocks the football and relay activities.

The original design below records the earlier phase sequence. See [the play guide](release/PLAY.txt) for current controls, checkpoints, payouts and migration from the original save.

## 1. The first five minutes

You arrive at a garage as the floodlights come on across the estate. A teammate has left the match ball behind. Pick it up, get into your right-hand-drive hatchback and follow the sound of a crowd toward the railway bridge. The road ends at a row of bollards. Park, get out and cut through the market on foot. Hand over the ball at the pitch. Take the stairs back to the road and find your car exactly where you left it.

The first job is called **Before Kickoff**. It teaches the central rule of the city. A car gets you across the district quickly, and walking gets you into places the car cannot reach. You can ignore the job and explore. The pitch, garage and parked car remain part of the same world throughout.

**What should feel good**

- Steering has weight. A quick turn on foot responds immediately. A tap on the brake makes parking easy.
- You recognize the pitch by the floodlights, the garage by a painted shutter and the market by its awnings. You should be able to drive home with the map off.
- Football rewards first touch, direction and timing. Short timed routes reward precise movement, fast restarts and improving your own best time. These are original activities with fictional clubs, characters and branding.

## 2. First district and routes

Build a fictional Nairobi neighborhood called **Junction Estate**. Start with a 400 × 400 metre test area. Use one Godot unit per metre. East is +X and north is −Z. Coordinates below are starting estimates in metres from the southwest corner, expressed as east and north distances. Place the world origin at that corner.

| Place | East, north | Function |
| --- | --- | --- |
| Garage yard | 55, 70 | Spawn, collect ball, practice parking, recover car |
| Matatu stage | 60, 305 | Turn east beside painted shelters and route boards |
| Railway bridge | 225, 305 | Framing landmark, later a timed driving checkpoint |
| Market parking | 330, 250 | Park by the bollards and continue on foot |
| Floodlit pitch | 245, 205 | Hand over ball, later play football challenges |
| Service road | 330, 70 | Faster return to the garage along the south edge |

Connect the garage, stage, bridge, parking and service road in a two-way loop with left-hand traffic. Connect parking to the pitch with an accessible ramp and a shorter stair route. Add a second pedestrian exit toward the garage. Give the road a continuous sidewalk, visible curbs, crossings and at least one wide turn to recover from mistakes. Test both clockwise and anticlockwise approaches. Keep the bridge at road level until slopes work reliably.

**Art and sound.** Start at fixed late afternoon with baked shadows, warm painted kiosks, a cool blue bridge, jacaranda silhouettes and a distant skyline. Use original matatu liveries, fictional signs in English and Kiswahili, layered traffic ambience and a crowd that gets louder near the pitch. No radio tracks without permission. Use simple geometry and clear silhouettes before detailing buildings.

## 3. Controls and player states

| Action | Keyboard and mouse | Proposed controller |
| --- | --- | --- |
| Walk or steer | WASD / A and D | Left stick |
| Look around | Mouse | Right stick |
| Sprint | Hold Shift | Left stick click |
| Jump or handbrake | Space | A / X respectively |
| Interact, enter or exit | E | Y |
| Accelerate | W | Right trigger |
| Brake, then reverse from rest | S | Left trigger |
| Change camera distance | C | Right stick click |
| Map or pause | M / Esc | View / Menu |
| Recover car | Hold R for 2 seconds while stopped | Hold D-pad down |

Use named input actions with remapping. Support adjustable mouse sensitivity, inverted Y, camera shake off, subtitles, separate audio levels and prompts that show the current binding. Keyboard and mouse come first. Verify controller support on real hardware before claiming it works.

### Changing between walking and driving

| State | Guard and action | Failure behavior |
| --- | --- | --- |
| On foot | E near an unlocked door within 2 m, clear line of sight, car below 0.5 m/s | Show why entry is unavailable |
| Entering | Reserve seat, block repeated input, align character, transfer camera and control once | If interrupted, restore original position and release seat |
| Driving | Player body rides with seat, walking collision off, car receives input | At speed, E prompts the player to stop |
| Exiting | Brake, check right door then left and rear for ground, clearance and room for the player capsule | Stay seated if every point is blocked |
| On foot again | Restore collision, camera and movement, set parking brake, preserve car position | Recovery returns the car to a free road marker |

One controller owns input at a time. No teleporting through walls or placing a player over a drop. Pause freezes physics and mission time. Losing window focus releases the mouse and pauses the game. Saving waits until the transfer finishes. A player on foot can recover a lost car from the garage.

## 4. Gameplay and progression

**Before Kickoff** has five persistent steps. Accept at garage → collect ball → drive through the parking approach → exit and cross the pitch gate with the ball → hand it to the organizer. Show one objective at a time. A missed turn never fails the job. Park anywhere in the marked area. After handover, award KSh 500 and 10 reputation points once, save, then return to free roam. These are proposed in-game values. A replay awards a personal best instead of repeating the first reward.

| Activity | First version | Extension after testing |
| --- | --- | --- |
| Street football | Five attempts to pass a moving ball through target gates with timed power | 3v3 with a goalkeeper, passing assistance, switching players and a wider pitch camera |
| Night relay | Run through market gates, drive to the bridge and sprint to the finish | Split times, medals and a replay ghost |
| Garage runs | Deliver a part to a marked shop and return | Multiple routes, cosmetic paint and wheel unlocks |

Football uses a physical ball, contact impulses and a short first-touch assist. Entering a pitch activity freezes the parked car and remembers the entry point. Leaving restores free roam and the same car. Start with one player and one ball. Only add teams when ball control is fun. The relay uses a separate clock and resets the player and car together on retry. Avoid coupling mission progress to frame rate.

**Longer progression.** Link activities through neighborhood reputation. Complete any two introductory events to unlock a bridge time trial. Spend earned KSh on cosmetics first. Add a second district only after the first district performs well. Full league play, online multiplayer, interiors, dynamic weather and large crowds are outside the initial release.

## 5. Project architecture

Use the existing repository as the project root. Put project.godot beside this document. Keep source assets separate from exports. Ignore .godot/ and local builds in Git. Keep an asset credits file recording author, source and license. Use VS Code for scripts and Godot for scene editing, physics debugging and Windows exports.

| Folder | Main scenes or files | Owns |
| --- | --- | --- |
| Project root | Main.tscn | Persistent scene root and CameraRig |
| core/ | Session, ControlRouter, SaveStore | Start, pause, active actor, scene changes and saves |
| world/ | JunctionEstate.tscn, RoadLoop, SpawnRegistry | Streets, collision, landmarks, checkpoints and recovery points |
| actors/ | Player.tscn, InteractionSensor, FollowTarget | CharacterBody3D movement, animation, nearby prompts and camera target |
| vehicles/ | Hatchback.tscn, CarController, Seat, VehicleSpec | RigidBody3D chassis, four suspension rays, steering, braking, wheel visuals and exits |
| activities/ | MissionDirector, BeforeKickoff, PassingGates, Relay | Objectives, timers, rewards and retry logic |
| simulation/ | TrafficManager, PedestrianManager | Later lane following, crossings and distance-based spawning |
| ui/ | HUD, PauseMenu, Map, Settings | Speed in km/h, objective, car marker, prompts and input settings |
| data/ | vehicles/, districts/, jobs/, events/ | Editor-authored Godot resources keyed by stable IDs |
| assets/ | models/, audio/, textures/, licenses/ | Original or licensed art and sound |
| tests/ | TestYard.tscn, save fixtures, route checklist | Repeatable controls, save and performance tests |

**Scene lifetime.** Main holds a persistent Session, World, CameraRig and HUD. World holds the district, player, car and current activity. Start with a single loaded district. Keep the player and vehicle outside disposable street sections when streaming is introduced. Only SaveStore and settings need to survive a return to the title screen.

**Runtime flow.** Input → ControlRouter → active actor on each physics tick. The camera follows the actor using a collision-aware spring arm. InteractionSensor ranks nearby targets by availability, distance and view direction. Each accepted interaction emits one event. MissionDirector validates its current step before advancing. The HUD listens to state changes. The save system writes stable snapshots after completed objectives. UI never grants money or changes physics directly.

**Control and camera contract.** Main owns the only active Camera3D under CameraRig. Add the spring arm there. Actors expose follow targets. Keep the last target during a transfer and switch on commit. Session routes gameplay input once per physics tick to the actor returned by ControlRouter.active_actor(). NONE disables movement input for both actors. Pause and focus loss suspend dispatch and physics. Require a fresh interaction press after resume.

**Transfer contract.** Session validates door, speed and seat availability before calling begin_transfer with the destination actor. Zero means rejected. Store the returned ticket with the reservation. Recheck clearance before committing. Only the current reservation may change collision or seating. Finish once with finish_transfer(ticket, success). Failed entry releases the seat and restores a safe foot position. Failed exit leaves the driver seated. If the vehicle disappears, restore collision at a validated free marker and call recover_on_foot. Keep dispatch suspended if no safe marker exists. Listen to mode_changed(previous, current) for presentation only. Defer saves until control is stable.

**Collision convention.** Layer 1 holds solid world geometry, 2 the player, 3 vehicles, 4 interaction areas and 5 objective areas. Player and vehicle bodies scan layers 1 through 3. Exclude the querying body from its own clearance tests. Check the car body when testing exits. Suspension rays scan layer 1. Interaction queries scan 4 and check visibility against solid geometry. Objective areas monitor 2 and 3. Camera collision queries exclude the tracked actor.

**Mission events.** Send the actor ID, action and target ID to MissionDirector. It checks the active step and emits progress only after accepting the event. Persist the completion ID and reward together before announcing a payout to the HUD.

**Vehicle feel.** Begin with a simple arcade test car. Tune suspension and lateral grip on a flat yard before adding sloped roads. Reduce steering angle at speed, interpolate camera lag and keep braking separate from reversing. Add tire sounds by slip and engine pitch by speed. Use a single vehicle tuning resource so adjustments require no controller edits.

**City life.** First use parked matatus and ambient sound. Add moving traffic along a directed lane graph with stop markers, following distance and a simple queue at crossings. Pedestrians use sidewalk paths and designated crossings. Spawn outside the camera view. Never remove an occupied vehicle, mission actor or the player's parked car.

## 6. Data and persistence schema

Use local files for single player. Store definitions as resources in the project and mutable progress in a versioned JSON file under user://. Never store live scene references. Treat IDs as permanent once saves exist.

| Record | Fields and relationships |
| --- | --- |
| DistrictDef | id, scene, spawn IDs, road node IDs, landmark IDs |
| RoadNode | id, position, outgoing node IDs, speed limit, crossing ID if present |
| Landmark | id, district ID, world position, interaction radius, category, label |
| VehicleSpec | id, scene, mass, drive force, brake force, grip, suspension settings, exit markers |
| JobDef | id, ordered steps containing event and target ID, prerequisite IDs, KSh reward, reputation reward |
| ActivityDef | id, type, start landmark ID, route or targets, medal times, reset markers |
| Save header | schema version, slot ID, timestamp, district ID, safe spawn ID |
| Player | position, yaw, mode, occupied vehicle ID or null, carried item IDs, KSh, reputation |
| Vehicle instance | unique instance ID, spec ID, position, rotation, paint ID, last safe road marker |
| Progress | current job ID and step, completed job IDs, claimed reward IDs, best times in milliseconds, unlock IDs |
| Preferences | separate file for input bindings, graphics preset, volume, camera, subtitles and accessibility |

**Migration plan.** Start at schema 1. Read the version before deserializing progress. Upgrade a copy one version at a time, validate IDs and reward history after each step and keep the original until the upgraded save passes validation. Refuse unsupported versions without writing. Keep a regression fixture for each supported version.

**Save rules.** Write a temporary file, validate it, retain the last good backup and replace the active save. Save progress and claimed rewards together. Restore vehicles before seating the player. Load stationary, with the parking brake applied. If an ID or position is invalid, return to the garage without losing progress. Recover from corrupt data via the backup. Never overwrite a newer unsupported schema. Timed events restart at the starting gate after a reload.

## 7. Laptop performance plan

Target machine is a Dell Latitude 7420 with an i5-1135G7, integrated Iris Xe graphics and 16 GB shared system RAM. These are proposed acceptance targets. No benchmark has been run yet.

- Baseline Windows build at 1280 × 720, Compatibility renderer, 30 FPS cap and 60 Hz physics. Treat 900p and 60 FPS as optional experiments.
- Aim for less than 2 GB private game RAM after warm-up. Start with one shadowed sun, baked lighting, small textures, shared materials, instanced props and simple collision shapes. Keep mirrors, reflections and volumetric effects off initially.
- Build low and medium presets. Begin low with no moving traffic. Test 4 traffic cars and 8 pedestrians, then increase only if the timing budget holds. Reduce shadows and distant activity before reducing control responsiveness.
- Benchmark the exported game plugged in, outside the editor. Warm up once, repeat the same 90-second garage-to-pitch route three times, then run ten minutes of free roam. Log resolution, frame times, peak private RAM and visible hitches. Target 95% of frames within 35 ms, no repeatable 100 ms stalls and no sustained memory growth. Profile the worst intersection before expanding the map.

## 8. Build order and acceptance tests

| Stage | Deliverable | Pass condition |
| --- | --- | --- |
| 0 | Setup | Confirm a stable Godot 4 version, record it and export a blank Windows build that launches offline |
| 1 | Playable test yard | Walk, sprint, jump, enter, drive, brake, reverse, exit and return to the parked car without a loading screen |
| 2 | Junction Estate blockout | Complete both directions of the loop, navigate sidewalks and reach the pitch by either footpath |
| 3 | Before Kickoff | Finish the job, quit, reload, locate the car and verify one reward only |
| 4 | Neighborhood activities | Complete passing gates and timed relay, retry each and preserve best scores |
| 5 | City detail and sound | Add original signs, ambient audio, limited traffic and pedestrians while meeting the laptop benchmark |
| 6 | Windows playtest | Package the executable and required data, controls, credits and a known-issues list. Test a fresh folder offline |

**Stage 1 stress test.** Enter and exit 20 times. Repeat beside a wall, between two obstacles, on a slope, with the car moving, while holding E and during pause. The camera must never stay behind, input must never control two actors, and the character must never appear inside collision. Flip the car and verify recovery. Walk out of sight and return to verify parking persistence.

**Stage 3 regression test.** Save on foot and in the car. Reload with the ball, after delivery and after a repeated handover. Test a missing vehicle, corrupt save and an unavailable checkpoint. Confirm a valid player spawn, the correct objective and no duplicate payout.

**First review point.** Play the test yard on this laptop. Choose steering weight, camera distance and sprint speed from actual play before investing in detailed city art. Decide after that test whether street football or timed movement deserves the next expansion.
