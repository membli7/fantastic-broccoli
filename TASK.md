# Nairobi Underground • Agent handoff

**NB — NO DOWNLOADS.** Use only files and tools already on this computer. Do not download or install anything.

**NB — NO ZIPs.** Apply updates directly to `build/release-20261217-164535/Fresh Standalone/` with `.\Release.ps1`. Keep this path stable for shortcuts. Older packaging notes are historical.

**Start here.** The goal is a single-player Windows game in which you can walk up to a parked car, drive across a fictional Nairobi neighborhood, get out and return to the same car. The first playable milestone is a test yard. The full design lives in [NAIROBI-UNDERGROUND.md](NAIROBI-UNDERGROUND.md).

## Before editing

1. Use the existing VS Code folder `C:\Users\ADMIN\Documents\New Folder\into the Game`. Confirm `git rev-parse --show-toplevel` points here. Run `git status --short --branch` and check for work already in progress. Preserve other contributors’ changes.
2. Read this checklist and the design sections for the assigned phase. Inspect the current files before creating anything. Keep one project root and the existing `Main.tscn` entry point.
3. Work on the phase requested by the owner. Start at the first unchecked item in that phase. Record the task you own here if another agent is active. Coordinate before editing shared files such as `project.godot` and `Main.tscn`.
4. Keep source, scenes and tests in the repo. Leave `.tools/`, `.godot/`, `build/`, credentials and downloaded archives out of Git. Leave the original README intact. Use original or licensed assets and record attribution.

## Local workflow

In VS Code press **Ctrl+Shift+P**, choose **Tasks: Run Task**, then select a row below. Equivalent PowerShell commands assume the project root.

| Task | PowerShell | When to use |
| --- | --- | --- |
| Nairobi: Setup | Do not run | Ctrl+Shift+B also runs Setup, which can download files. |
| Nairobi: Editor | `.\Nairobi.ps1 Editor` | Open Godot for scene editing. |
| Nairobi: Run | `.\Nairobi.ps1 Run` | Launch the current scene tree for interactive testing. Close with Alt+F4. |
| Nairobi: Check | `.\Nairobi.ps1 Check` | Run headless scene and control tests. |
| Nairobi: District Benchmark | `.\Benchmark.ps1` | Plug in and allow about 16 minutes. Runs a fresh Windows PCK at 1280 × 720. Logs and CSV files go under build/district-<timestamp>. |
| Nairobi: Pack | `.\Nairobi.ps1 Pack` | Check and replace the Windows package without launching it. |
| Nairobi: Update Game Folder | `.\Release.ps1` | Update the existing game folder in place and verify both missions. |
| Nairobi: Export | `.\Nairobi.ps1 Export` | Build Windows x64 and run a 90-frame smoke test. |

Use the existing local Godot 4.8 stable engine and templates. If they are missing, report the missing files. Use Run for everyday testing.

For a quick headless check after changes, run these separately. Check the output for script and resource errors even when the exit code is zero.

~~~powershell
& .\.tools\Godot_v4.8-stable_win64_console.exe --headless --import
& .\.tools\Godot_v4.8-stable_win64_console.exe --headless --quit-after 3
~~~

## Phase 0 • Windows setup

- [x] Configure `project.godot` for 1280 × 720, Compatibility, 30 FPS cap and 60 physics ticks per second.
- [x] Verify editor archive, import `Main.tscn` and run the headless check.
- [x] Run the debug window on Intel Iris Xe. The amber title and Junction Estate subtitle rendered on 15 Dec 2026. This is a launch screen only.
- [x] Verify the export archive, export `build/NairobiUnderground.exe` and check the standalone launch. Confirm the test exits cleanly and no project files are required beside the executable. The Phase 1.7 normal export passed the isolated 90-frame launch test.

## Phase 1 • First playable yard

Complete in order. Use GDScript, simple geometry and keyboard/mouse first. The target laptop has an i5-1135G7, Iris Xe and 16 GB RAM.

- [x] **1.1 Yard** — Instance `tests/TestYard.tscn` under Main/World. Replace the launch labels with a lit ground plane, collision, boundary walls, a ramp, two parking bays, a narrow obstruction and named safe spawn markers. Confirm scale is one metre per unit.
- [x] **1.2 Input** — Define named actions in Input Map. WASD moves and steers, Shift sprints, Space jumps or handbrakes, E interacts, mouse looks, C changes camera distance, Esc pauses, and holding R for two seconds recovers a stopped car.
- [x] **1.3 Character** — Add `actors/Player.tscn` with CharacterBody3D, capsule, gravity, slope handling and a follow target. Add the collision-aware spring arm to Main/CameraRig. Test sprinting, jumping, wall contact, camera clipping and focus loss.
- [x] **1.4 Vehicle** — Add `vehicles/Hatchback.tscn` with a right-hand driver seat, RigidBody3D chassis, four suspension rays and door markers. Tune steering, grip, acceleration, braking, reverse from rest and the parking brake on the ramp.
- [x] **1.5 Transfer** - Wire player and vehicle input through the existing `core/ControlRouter.gd` and implement the transfer contract in design section 5. Transition OnFoot → Entering → Driving → Exiting → OnFoot. Require a visible door within 2 m and speed below 0.5 m/s. Switch character collision and camera once per transfer. Test right, left and rear exit points for ground and capsule clearance. Stay seated if blocked.
- [x] **1.6 Feedback** - Show the current interaction prompt on foot and speed in km/h while driving. Explain blocked exits. Recover on a free marker. Keep the vehicle in the world when the player walks away.
- [ ] **1.7 Verify** — Run 20 enter/exit cycles. Test rapid E, held E, both doors blocked, a moving car, slope, rollover, pause, focus loss and walking out of sight. Confirm no loading screen, duplicated player, lost camera or unintended car movement. Repeat in the exported build. Report steering feel and measured performance before expanding the map.

## Remaining milestones

| Phase | Work | Evidence to record |
| --- | --- | --- |
| 2 | **Complete** — 400 m square Junction Estate blockout with road loop, garage, stage, bridge, market and pitch. | Both driving directions and both walking routes passed in source and exported PCK. See the Phase 2 handoff. |
| 3 | **Complete** — Before Kickoff, versioned saves, parked vehicle persistence and one-time rewards. | Source and exported PCK passed reloads before and after handover, damaged-save recovery, failed-write and replay tests. |
| 4 | **Complete** — Passing gates and mixed driving/running relay. | Both retries and saved records passed the 17 Dec 2026 source checks. |
| 5 | **Complete** — Original scenery, synthesized audio, traffic and pedestrians. | All three routes and ten minutes of free roam passed on AC power. Worst segment p95 was 34.708 ms. Peak private memory was 461.37 MB. |
| 6 | **Complete** — Windows playtest with direct EXE, sibling PCK, controls, credits, licenses and known issues. | Fresh extraction, no-argument launch, rendered smoke test and network-restricted core loop passed. Use the direct-launch handoff below. |

## End every handoff

Update only completed checkboxes. Append a dated entry with owner, files changed, tests run, actual results, unresolved issues and the next concrete task. Keep planned targets separate from measured results. State whether the export reflects the current source. Report any untested behavior to the owner.

## 15 Dec 2026 • Phase 0 verification by Alpha

- [x] Verified the Godot 4.8 export archive SHA-256 against the official release. The Setup task built the current launch screen as a 104,547,296-byte Windows x64 executable.
- [x] Tested a separate PCK export with the signed Godot 4.8 engine from a directory containing only the pack. It initialized OpenGL on Iris Xe and exited with code 0 after 90 frames. The restricted test environment reported certificate-store and editor-cache errors. This test covers local scene loading only.
- [ ] **Standalone launch blocked.** Windows Application Control rejected the unsigned EXE in both build and a clean folder (Code Integrity event 3077). Setup and Export can therefore end with a launch error after building successfully. No signing certificate was available in the current user's personal store. Keep the standalone check open until a policy-approved signed build launches independently. Do not change Windows protections.

**Next agent** — Use **Nairobi: Run** to test locally. No download is needed on this laptop. The project still contains only the Phase 0 screen. When assigned Phase 1, start with 1.1 above. Retest the standalone build separately once approved signing is available.

## 15 Dec 2026 - Framework review by Nova

- [x] Updated Main.tscn, project.godot and core/ControlRouter.gd. The root scene owns one camera, Session and World. Added collision layer names and transfer state handling.
- [x] Added tests/Framework.gd and updated Nairobi.ps1, export_presets.cfg and .vscode/tasks.json. Check passed with Godot 4.8, including 20 simulated cycles, failed transfers, duplicate requests and invalidated callbacks. Pack rebuilt the current Windows package (104,549,200 bytes) in a fresh directory. The test script was excluded. The known certificate-store error was logged and allowed for offline checks.
- [x] Aligned this checklist and NAIROBI-UNDERGROUND.md on camera ownership, collision queries, event handling and future save migrations.
- [ ] Standalone launch remains unverified. Pack skips launch. Export and Test require a successful launch before replacing the output. Timeout cleanup has not been exercised. No actual vehicle physics, input or performance tests yet.
- Next development task when assigned is 1.1. The simulated checks do not satisfy 1.7.

## 15 Dec 2026 - Phase 1.1 verified by Nova

- [x] Replaced the launch screen in Main.tscn with tests/TestYard.tscn under World. Added tests/TestYard.gd and its UID, expanded tests/Framework.gd and updated this checklist. One unit represents one metre. The level uses an unscaled 48 x 32 m ground slab and a marked 10 m reference with 1 m intervals.
- [x] Nairobi Check passed on Godot 4.8. Physics rays hit all four walls and the divider, measured a 3 m passage and verified six heights across the ramp (2 m rise over 10 m) and landing. Both 3 x 6 m bays and RecoverySpawn cleared a 2.2 x 2 x 4.5 m box. PlayerSpawn cleared 0.9 x 2 x 0.9 m. CarSpawn sits in bay 02. All four locations have ground at y=0. The 20 router cycles still pass.
- [x] Inspected the rendered overview on Intel Iris Xe. Both numbered bays, wheel stops, boundary stripes, divider, scale marks and ramp are visible. Godot reported certificate-store and shader-cache write errors in this environment but rendered the scene.
- [x] Nairobi Pack passed and includes the current yard (104,556,968 bytes). Standalone launch remains unverified under Windows Application Control. Actor traversal and vehicle handling require later phases.
- Next is 1.2 Input. No input actions or gameplay controllers were added in 1.1.

## 15 Dec 2026 - Phase 1.2 verified by Nova

- [x] Added 11 physical key actions in project.godot. Main.tscn now connects core/GameInput.gd and core/YardView.gd (with Godot UIDs). Click inside the yard to capture the mouse and orbit the overview. C toggles zoom. Esc pauses, shows a notice and releases the mouse. Focus loss pauses until explicit resume.
- [x] Extended tests/Framework.gd. Nairobi Check and a windowed Godot 4.8 run on Iris Xe passed using synthetic events. Verified normalized WASD movement, Shift, Space as jump or handbrake, steering and brake/reverse signals, single E presses, transfer input lock, C, Esc, mouse orbit and simulated focus loss. Yard and router checks still pass. Certificate-store and windowed shader-cache errors persist.
- [x] R emitted one recovery request at 120 consecutive stopped ticks (60 Hz). Release and movement reset the timer. Unknown speed blocked recovery. The chosen stopped tolerance is 0.05 m/s. The vehicle must supply speed_provider and a later recovery handler must validate a free marker.
- [x] Nairobi Pack rebuilt the current unsigned Windows package (104,567,168 bytes) with both scripts. Standalone launch remains unverified under Application Control.
- This verifies commands only for future actors. Walking, driving, door interaction and physical recovery still require later phases. Next is 1.3 Character. Connect foot_input to the player and replace the temporary yard orbit with the follow camera.

## 15 Dec 2026 - Phase 1.3 verified by Nova

- [x] Added actors/Player.tscn, Player.gd and its UID. Main.tscn connects foot_input to the capsule character at PlayerSpawn. The original block runner is a prototype. Initial tuning uses 4 m/s walk, 7 m/s sprint and a 45 degree slope limit. Click to capture the mouse, use WASD relative to the camera, Shift to sprint, Space to jump, C for 3 or 5 m follow distance and Esc to pause.
- [x] Replaced the overview in core/YardView.gd with a spring arm following the character. Updated tests/Framework.gd and Nairobi.ps1 for longer fixed-step physics checks. The spawn query excludes only the player's own body at PlayerSpawn.
- [x] Godot 4.8 headless and windowed Iris Xe tests passed with simulated inputs. Verified walk and sprint speeds, jump (0.989 m sampled), no midair repeat, landing, ramp ascent and descent, wall contact and position freeze on focus loss. The 5 m arm shortened to 2.402 m near the sign, hid the runner on full compression and restored visibility and distance in open space. Previous yard, router and input checks passed.
- [x] Pack rebuilt the current Windows executable (104,573,072 bytes). Standalone launch remains unverified under Application Control. Certificate-store and shader-cache errors persist. Manual movement feel and performance remain unassessed.
- Next is 1.4 Vehicle. No vehicle implementation was started.

## 15 Dec 2026 - Phase 1.4 verified by Nova

- [x] Main.tscn now instances vehicles/Hatchback.tscn at CarSpawn. Added Hatchback.gd, Bodywork.gd, VehicleSpec.gd and their UIDs. The 1,050 kg RigidBody3D has four suspension rays, rotating wheels, right-hand seat, right/left/rear door markers and a follow target. It starts parked. VehicleSpec holds tuning including a 0.30 s reverse delay at rest.
- [x] Extended tests/Framework.gd and the Nairobi.ps1 test frame budget. The CarSpawn clearance check excludes its own car. Godot 4.8 headless checks passed twice including Pack. At 60 Hz direct drive commands reached 5.59 m/s after 1.5 s, braked to within 0.01 m/s of rest, then reversed. Reapplying reverse while coasting and braking to park passed. Both turns kept four contacts and reached 3.57 m lateral displacement after 1.75 s.
- [x] The parking brake held on the 20 percent grade both after placement and after driving uphill and braking. Both five-second observations measured 0.0 m drift after settling. Earlier yard, input, router and character checks passed.
- [x] Inspected the parked model in a temporary preview view on Iris Xe. Pack rebuilt the current unsigned 104,583,680-byte executable. Standalone launch remains unverified under Application Control. Certificate-store and shader-cache errors persist.
- Next is Phase 1.5 Transfer. Connect vehicle_input to drive only during driver ownership and call park on exit. Entry, driver camera switching and manual steering feel remain untested. No transfer implementation was added.

## 15 Dec 2026 - Phase 1.5 verified by Nova

- [x] Main.tscn connects core/Transfer.gd (and UID) to the existing input and control router. Updated core/YardView.gd and tests/Framework.gd. Press E within 2 m of an unobstructed side door below 0.5 m/s. Transfers also require an upright car with angular speed below 0.5 rad/s. The same camera follows the active actor.
- [x] Nairobi Check passed in VS Code using Godot 4.8 and simulated key events. Verified distant and occluded entry rejection, seating, acceleration, refusal to exit in motion, braking, right exit, left and rear fallbacks, and remaining seated if blocked. Fixed an exit impulse by restoring car contact after the capsule position synchronizes. The regression test checks parked speed below 0.05 m/s and restored collisions.
- [x] Nairobi Pack passed and included the new transfer script in the current Windows build. Standalone launch remains unverified under Application Control. Manual steering feel and the full Phase 1.7 stress test remain outstanding.
- Next is 1.6 Feedback. Prompts, speed display, blocked-exit messages and recovery placement have not been implemented.

## 15 Dec 2026 - Phase 1.6 verified by Nova

- [x] Main.tscn loads ui/YardHUD.gd (with UID). Added interaction notices and driver recovery in core/Transfer.gd. Hold R for two seconds while stopped to use RecoverySpawn or the empty CarSpawn bay. Each destination must clear the vehicle envelope and support all four wheels. If both are occupied the car stays put.
- [x] Extended tests/Framework.gd. Nairobi Check and Pack passed with simulated inputs. Verified entry and exit prompts, speed in km/h, moving and blocked exit messages, non-overlapping HUD bounds at 1280 x 720, both recovery destinations, refusal when blocked, exit after recovery and parked-car persistence after walking over 5 m away.
- [x] Pack rebuilt the current Windows executable. Standalone launch remains unverified under Application Control. The debug preview remained paused during visual inspection, so active HUD appearance and manual feel remain unconfirmed.
- Next is Phase 1.7 verification. The complete stress test and exported gameplay checks remain outstanding.

## 15 Dec 2026 - Phase 1.7 verification by Nova

- [x] Expanded tests/Framework.gd and added tests/YardBenchmark.gd and its UID. Updated Nairobi.ps1, .vscode/tasks.json and export_presets.cfg. Nairobi Check runs the source tests. Nairobi Verify runs those tests again against an exported PCK using Godot and measures a rendered driving run. The normal export excludes both test scripts.
- [x] Source and exported PCK each passed 20 physical entry and exit cycles with simulated key events. No duplicate character, lost camera, scene replacement or parked displacement over 5 cm was detected. Rapid and held E, moving exit refusal, blocked side doors, all exits obstructed, pause, focus loss, walking out of view and back, slope transfers and roof-down recovery passed.
- [x] Rendered PCK on Intel Iris Xe at 1280 x 720 with the 30 FPS cap. Over 180 frames after warm-up, average 30.00 FPS, 95th percentile 33.77 ms and maximum 34.53 ms. This short yard run is not a district benchmark. Scripted left and right turns each moved 3.57 m laterally over 1.75 s with four wheel contacts. The rendered right turn changed heading by about 83 degrees before stopping. Manual steering feel remains unassessed.
- [x] Nairobi Export built the normal game in a fresh staging folder and passed the 90-frame Windows launch test. The playable build/NairobiUnderground.exe reflects the current gameplay source. No Windows protection settings changed.
- [ ] Full standalone stress verification is inconclusive. The normal executable exited with code 0 without confirming external test execution. Windows Application Control explicitly blocked the separate Nairobi Standalone instrumented build. The exported PCK results above are independent of that block.
- Next review steering manually and repeat the standalone suite with an approved test build. Phase 2 remains untouched.

## 15 Dec 2026 - Phase 2 verified by Nova

- [x] Main.tscn now opens world/JunctionEstate.tscn with JunctionEstate.gd and UID. The 400 x 400 m blockout includes a two-way road, sidewalks, crossings, marked garage bays, matatu shelters, railway bridge, service road, market parking, bollards, stairs, ramp, floodlit pitch and western exit. Buildings and trees are prototype geometry. The stairs use continuous sloped collision under visible treads.
- [x] Updated actors/Player.gd, vehicles/Hatchback.gd and core/Transfer.gd for district spawns and recovery. core/YardView.gd follows the turning car after a manual orbit delay. tests/Framework.gd and tests/YardBenchmark.gd retain the Phase 1 yard as a separate fixture. Nairobi.ps1 allows longer tests and saves previews under build.
- [x] Nairobi Verify passed the previous regression suite and the new district tests in source and exported PCK. Automated steering drove the real hatchback in both directions around the 973.72 m centreline, finishing within 2 m of the start. Maximum lateral offsets were 3.00 m and 3.63 m. Checked garage entry, movement and exit separately. The character reached the raised pitch by stairs and ramp from the market, then walked west to the sidewalk. Fixed a bollard blocking the ramp approach.
- [x] Rendered estate, bridge, market and garage previews using Godot on Intel Iris Xe. The 90-frame static market view had 34.59 ms p95 and 44.16 ms maximum frame time. This is a short sample. Manual handling and the longer Phase 5 district benchmark remain open.
- [ ] Windows Application Control blocked the Phase 2 standalone launch during Nairobi Export. The previous build/NairobiUnderground.exe still contains the Phase 1 yard. Use Nairobi: Run in VS Code for the current district. No protections changed.
- Next is Phase 3, Before Kickoff and versioned saves. No mission or save implementation started.

## 15 Dec 2026 - Phase 3 verified by Nova

- [x] Added activities/BeforeKickoff.gd and core/SaveStore.gd with their Godot UIDs. Updated Main.tscn, core/Transfer.gd, Nairobi.ps1, tests/Framework.gd and tests/YardBenchmark.gd. Use Nairobi: Run, approach the garage dispatcher and press E. Collect the ball, drive to Soko, park in the marked area, walk onto the pitch and press E beside the organizer. The first delivery grants KSh 500 and 10 reputation. Replays track the best time.
- [x] Schema 1 uses user://junction-slot1.json with a validated temporary write and a .bak fallback. Checkpoints run at objectives, after transfers, every ten seconds, on pause and on normal window close. Saves include the player, car, seating, carried item, mission step, claimed reward and time. Invalid placements fall back to the garage. A newer schema stays protected.
- [x] Nairobi Verify passed source and exported PCK tests using isolated temporary slots. Tested acceptance, collection, carrying on reload, seated reload, parked car persistence, walking from parking to the pitch, reloading before handover, walking to the organizer, and reloading after payout. A failed save granted nothing. Repeated interaction and replay retained exactly KSh 500 and 10 reputation. Damaged primary, unavailable car, invalid spawn, invalid player position and schema 99 tests passed. The test positioned the car at the market for mission checks. Both road laps were exercised separately.
- [x] Yard and district regressions passed. Preview saved to build/kickoff.png. No manual end-to-end playthrough was performed.
- [ ] Windows Application Control blocked the Phase 3 standalone launch after packaging. The existing build/NairobiUnderground.exe remains the earlier yard build. Use Nairobi: Run to play Phase 3.
- Next is Phase 4, passing gates and the timed relay. Neither activity has been started.

## 15 Dec 2026 - Phase 3 recheck by Codex

- Rechecked current mission and save code after a restricted `Nairobi Check` run failed at mission acceptance and cascaded through later checks. The suite writes isolated temporary slots under Godot's `user://` directory, outside this workspace's write sandbox.
- Reran `Nairobi Check` with approved access outside the sandbox, without changing gameplay or tests. It exited successfully in 7.98 seconds and reported `MISSION_CHECK_FINISHED failures=0`, `CHALLENGE_CHECK_FINISHED failures=0` and `FRAMEWORK_CHECK_OK`. Yard and district checks also passed. This supports an environment-access cause for the earlier failures, not a demonstrated gameplay regression.
- Verified mission progression, reloads, one-time reward and replay, failed-write behavior, corrupt-save fallback, invalid-location fallback and future-schema protection through the existing automated suite. Only TASK.md changed in this recheck.
- No new export was built. The earlier exported-PCK passing log remains historical evidence; the standalone executable was not refreshed or retested. Manual end-to-end play and standalone verification remain outstanding.
- Next concrete task: manually play Before Kickoff from acceptance through delivery and reload, then verify the current standalone package when Windows permits its launch.

## 17 Dec 2026 - Phase 5 district and performance checks by Codex

- Added skyline, market counters, shop signs, shelter trim, streetlights and fuller trees in world/JunctionEstate.gd. world/StreetLife.gd builds two parked and eight moving matatus, ten walkers, marked crossing queues and synthesized traffic, engine and pitch crowd loops. Original assets are listed in assets/CREDITS.md. Moving traffic and walkers are ambient and have no physical impact response. No runtime respawning or removal of the player's car.
- Updated project.godot and world/JunctionEstate.tscn for VSync off, a 30 FPS cap and lighter sun shadows. VSync off can allow tearing. Batched each van's fixed parts. Removed a pole that blocked the relay. Source and fresh Windows PCK checks passed with Nairobi Verify, including traffic spacing, crossing activity, both driving directions, walking, saves, retries and records. Inspected the rendered market preview. Audio balance and manual play remain unassessed.
- Added Benchmark.ps1, DistrictReport.ps1, tests/DistrictRun.gd, test exclusions and a VS Code task. The driver disables focus pausing only for its own session via core/GameInput.gd. It enters at the garage, drives to Soko, parks, walks to the pitch and pans until 90 seconds. Free roam drives repeated laps. The test uses temporary slots. Private bytes are sampled every 500 ms.
- Measured a fresh PCK outside the editor with Godot 4.8 on AC power, Intel Iris Xe, Compatibility, 1280 × 720. After one warm-up the following results were recorded under build/district-20261217-133532/ in district.log, frames.csv, memory.csv and summary.csv. This local PCK reflects the retained gameplay changes. The standalone EXE was not refreshed.

| Segment | Frames | p95 ms | Maximum ms | Frames ≥100 ms |
| --- | ---: | ---: | ---: | ---: |
| Route 1 | 2700 | 35.245 | 40.954 | 0 |
| Route 2 | 2701 | 35.225 | 40.114 | 0 |
| Route 3 | 2701 | 34.968 | 40.954 | 0 |
| Free roam, 600 s | 18001 | 34.914 | 45.065 | 0 |

- Peak sampled private memory including startup was 467,066,880 bytes. Free roam stayed near 259–260 MB over four complete laps and part of a fifth. No 100 ms stalls were measured. The combined p95 was 35.009 ms and 94.96% of frames met 35 ms. DistrictReport failed the timing target. Two later pacing experiments also missed individual route targets and were reverted. Their partial logs are not acceptance evidence.
- Next task is to profile CPU and GPU frame timing on the west road, bridge and market approach, then repeat the same benchmark. Keep the target at 35 ms and peak private memory below 2 GB.

## 17 Dec 2026 - Phase 5 rendering optimization by Codex

- Profiled wall-clock frame stages and draw calls on the garage-to-market drive. These timings include scheduling and render submission, not isolated GPU execution. The first west-road sample dropped from 254 to 73 draw calls after combining fixed meshes. Added core/RigidVisual.gd for player body parts, car panels, wheels and mission characters. Kept wheel and limb transforms independent. Updated activities/BeforeKickoff.gd to resize the objective only on changes. Distant labels are culled. The car uses a common material roughness for its combined panels.
- The intermediate export in build/district-20261217-140846 recorded route p95 values of 35.057, 34.994 and 35.172 ms. A 139.98 ms market frame and 117.404 ms free-roam start frame were recorded. This trial was stopped before free roam finished. It cannot establish acceptance for the revised district.
- Then split world/JunctionEstate.gd geometry into 100 m cells, switched world/JunctionEstate.tscn to one shadow projection and updated world/StreetLife.gd to upload the pedestrian batch once per displayed frame. Source and exported PCK passed Nairobi Verify with zero regression failures. Rendered previews checked. The short battery-powered market preview measured 35.91 ms p95 across 90 frames. No new standalone EXE was built.
- Pending AC power for the full timed run on these changes. Run .\Benchmark.ps1 after plugging in. Check summary.csv, district.log and memory.csv for all three 90-second routes, ten minutes of free roam, stalls and memory growth before closing Phase 5.

## 17 Dec 2026 - Phase 5 accepted by Codex

Ran `.\Benchmark.ps1` from clean revision `404bdd3` on AC power. A fresh Windows PCK ran in Godot 4.8 outside the editor on Intel Iris Xe at 1280 × 720, Compatibility, VSync off, 30 FPS cap. After one warm-up, the automated driver repeated the garage-to-pitch trip three times and drove four full laps plus part of a fifth during ten minutes of free roam. The command exited 0 with DISTRICT_RUN_OK.

| Segment | Frames | p95 ms | Maximum ms | Frames ≥100 ms |
| --- | ---: | ---: | ---: | ---: |
| Route 1 | 2700 | 34.399 | 39.013 | 0 |
| Route 2 | 2700 | 34.294 | 39.691 | 0 |
| Route 3 | 2700 | 34.604 | 44.064 | 0 |
| Free roam, 600 s | 18001 | 34.708 | 39.825 | 0 |

Cross-checked the raw CSV files against the report. Across 26,101 frames, 97.55% finished within 35 ms and combined p95 was 34.637 ms. Private memory sampled every 500 ms peaked at 461,369,344 bytes including startup. Free-roam memory averaged approximately 239.4 MB in the first minute and 234.6 MB in the last. No sustained growth or 100 ms stalls were observed.

Local evidence is in `build/district-20261217-142235/` (district.pck, district.log, summary.csv, frames.csv and memory.csv). Only TASK.md changed during acceptance. The PCK reflects the tested gameplay. The standalone EXE remains older. Manual audio balance and steering feel remain unassessed. Next is Phase 6 Windows packaging and the independent offline launch and playthrough.

## 17 Dec 2026 - Phase 6 Windows playtest by Codex

- Built and extracted both Windows x64 ZIPs in `build/release-20261217-144750/`. SHA256SUMS.txt records the archive hashes. All extracted files matched their sources. No installation, downloads or protection changes. Use the portable ZIP on this laptop. Extract all files and run Play.cmd. The older build/NairobiUnderground.exe was left untouched.
- Release.ps1, .vscode/tasks.json, release/, export_presets.cfg and assets/CREDITS.md provide packaging, controls, credits, known issues and engine notices from Godot 4.8. The standalone ZIP embeds game data. The portable ZIP includes the signed Godot desktop binary and a separate PCK. It opens in game mode without an editor window but includes editor capabilities.
- Play.cmd started the extracted game and a separate 90-frame rendered launch exited 0 on Iris Xe. The external tests/DistrictRun.gd playtest drove the extracted portable PCK using its bundled engine under network restrictions. It walked to dispatch, collected the ball, drove from garage to market, exited, delivered, returned to the same parked car, re-entered and reloaded the scene with KSh 500 and 10 reputation. Two runs reported WINDOWS_PLAYTEST_OK using isolated temporary slots. The restricted headless environment logged the known certificate-store warning. Recheck with `.\release\VerifyPortable.ps1 -Folder build\release-20261217-144750`.
- Windows Application Control denied both the unsigned release template and the extracted standalone game. No standalone playthrough is claimed. The computer was not physically disconnected. Remaining acceptance is to launch an approved standalone build from a fresh extraction without the editor or network and repeat the core loop.

## 17 Dec 2026 - Phase 6 direct-launch acceptance by Codex

- Use `build/release-20261217-145651/NairobiUnderground-Windows-x64-Standalone.zip`. Extract all files and double-click NairobiUnderground.exe. Keep NairobiUnderground.pck beside it. This replaces the earlier blocked standalone archive for playtesting. The older embedded EXE remains blocked.
- Updated Release.ps1, release/VerifyPortable.ps1, release/PLAY.txt and release/KNOWN-ISSUES.txt. The EXE is byte-identical to the existing signed Godot 4.8 desktop engine. Its signature verifies the engine only. The engine discovers the matching game pack automatically and runs in game mode. The window shows DEBUG. No separately installed editor, scripts, installation or security policy changes are needed to play.
- Extracted file hashes matched. Launching without arguments created the Nairobi Underground game window, confirmed by process-specific window enumeration, and preserved the existing save hash. A separate 90-frame run loaded Main.tscn on Iris Xe and exited 0. The external automated driver passed twice, including under network restrictions with the known certificate-store warning. It walked to dispatch, collected the ball, drove to Soko, exited, delivered, returned to the same car, re-entered and reloaded a temporary slot with one payout. No physical network disconnection was performed.
- Evidence includes SHA256SUMS.txt, graphics.log and playtest logs in that release folder. Recheck using `.\release\VerifyPortable.ps1 -Folder build\release-20261217-145651 -Standalone`. The six planned phases now have a Windows playtest package. Manual handling and audio feedback remain useful for future tuning.

## 17 Dec 2026 - Vehicle contact update by Codex

- Use `build/release-20261217-154426/Fresh Standalone/NairobiUnderground.exe` with its sibling PCK. Earlier builds have non-solid moving traffic. No downloads or installs. Added the owner's no-downloads notice to all four Markdown files.
- Updated StreetLife, BeforeKickoff, Bodywork and Hatchback. Moving matatus are 2,350 kg rigid bodies with lane steering, braking, lateral grip and collision response. They remain upright on the flat traffic loop. Added brake lights, synthesized impact audio and clearance around restored saves. Updated the release notes and credits.
- Framework checks passed in source and exported PCK, including rear, side and head-on impacts at 17 m/s hatchback speed, braking behind a parked car, restored-position clearance, both road laps, missions, saves and challenges. The extracted game passed the delivery, re-entry and reload test.
- YardBenchmark ignores focus changes only in unattended previews. The first rendered yard run had one 1,523 ms frame. The repeat averaged 30 FPS with a 34.39 ms maximum. Market p95 was 35.08 then 34.77 ms. These are short previews. The full Phase 5 benchmark predates the traffic changes. Next check manual handling and sound balance in the new build.

## 17 Dec 2026 - Midnight Blackout 0.0.2 by Codex

- Current extracted game is in `build/release-20261217-164535/Fresh Standalone`. Keep NairobiUnderground.exe and NairobiUnderground.pck together. ZIP and SHA256SUMS.txt are one level up. No downloads or installs.
- LastLight, NightDriver, Midnight and NightMap add the garage, race, pursuit and return. BeforeKickoff, SaveStore, GameInput, Transfer, vehicle scripts, StreetLife and JunctionEstate integrate saved progress, damage, upgrades, controls and night driving. The original junction-slot1.json stays intact. See release/PLAY.txt.
- Nairobi.ps1 Verify passed the source and PCK suites and rendered previews. Release.ps1 validated the extracted files and both headless mission runs with temporary slots. DistrictRun checks migration, keys, rivals, capture, blackout, escape, re-entry, return via retry, purchases and saved rewards. Capture timing was staged. Manual pursuit handling and audio balance remain subjective.
- Benchmark.ps1 on Iris Xe AC at 720p recorded 30 FPS on three routes and 29.92 FPS in ten minutes of free roam. See build/district-20261217-162445/summary.csv. Peak private memory was 486666240 bytes. All p95 values were under 35 ms. Six free-roam frames exceeded 100 ms, two near the garage and four near the bridge on different laps. The longest took 1032 ms. Investigate if repeatable. This benchmark excludes the race and pursuit.

## 17 Dec 2026 - Graphics update by Codex

- Updated the existing Fresh Standalone folder in place via Release.ps1. No ZIP, installation or download. Coachwork, Bodywork, Player, StreetLife, Midnight and JunctionEstate now use rounded shapes, lights, planted verges and a cloud dome. Five local shaders provide material, cloud, glass and ground effects. Reflections are approximate. Assets are listed in assets/CREDITS.md.
- Nairobi.ps1 Verify passed in source and exported PCK. Both executable mission checks passed. Rendered previews are in build/grid.png and build/kickoff.png. DistrictRun --quick now records frame times when rendered. The game EXE run in build/graphics-20261217-185400 recorded 2541 frames over 84.70 s at 720p, 35.527 ms p95, 74.402 ms max and no frames over 100 ms. Market preview p95 was 35.16 ms. Both p95 readings slightly miss the 35 ms goal. Full free-roam and pursuit timing remain unverified on this version.

## 17 Dec 2026 - Vehicle and streetscape detail by Codex

- Updated Fresh Standalone in place with Release.ps1. No ZIP, downloads or installs. Bodywork, Enamel, Glass, GroundShade, Transit, StreetLife, JunctionEstate, Flats and Midnight now build tapered cars, detailed matatus, rounded walkers, new apartment and garage facades. Room lighting follows blackout state. These facades simulate interiors. Collision shapes and tuning remain unchanged.
- Nairobi.ps1 Verify passed both source and exported gameplay suites. YardBenchmark adds body.png, apartments.png and matatu.png in build. Market preview p95 was 35.45 ms. Release.ps1 passed Before Kickoff and Last Light on the updated EXE.
- Two 720p garage-to-pitch runs in build/graphics-20261217-194730 and build/graphics-20261217-194901 recorded p95 of 34.851 and 34.834 ms. The first had 167 and 491 ms stalls on the west road. Neither repeated on the second run. Monitor on longer drives. These runs exclude live chase timing.

## 19 Dec 2026 - Pursuit, crew and mission checks

Reviewed phase2 at 6ca4b79 in the cloud. The Windows release folder was untouched.

- [x] Preserve AI acceleration bonuses, grip and speed settings through collisions while reducing power for damage. Show current and proposed workshop limits at current wear. Show the active district for a deployed defender.
- [x] Share observed velocity among patrols, project highway traffic at the estimated roadblock arrival time and keep lane guidance visible while searching. Block aerial sightings under bridge and tunnel decks, including portal edges.
- [x] Require northbound travel during Road Survey scans and Side Channel escape timing. Test both directions of roadblock guidance.
- [x] Correct two outdated tests. Verify ownership before staking a defence and verify the loaned build during it. Attach the sound test to a car so it can read the model.
- [x] Godot 4.8 Linux source, headless at 60 fixed FPS. All 18 runs passed with no script errors in the final logs. Run with a writable build directory and NAIROBI_PREVIEW set to its absolute path. Use godot --headless --fixed-fps 60 --script tests/WireRun.gd -- --direction for the new checks. Also passed WireRun default, ops, teams, crew, turf, city, races and showroom, PoliceRun default, fines and maneuvers, PursuitRun, SpeedRun, HandlingRun, Framework and DistrictRun playtest and night.
- [ ] Windows playtest at 1280 × 720. Check banner overlap with simultaneous heat, roadblock and air messages, spotlight alignment at both tunnel portals, workshop readability, engine audio and post-impact pursuit difficulty. Rebuild Fresh Standalone on Windows after review.

## 19 Dec 2026 - Open Road and highway territories

Based on def67d3 on fix/phase2-pursuit-and-crew. Controls and reward details are in release/PLAY.txt.

- [x] Free roam has no speed enforcement. P invites a pursuit with Heat 2 and 3 escape bounties. Highway patrols split their search, commit to a lane for barricades and sweep the last observed course by air. Deck cover breaks the aircraft lock.
- [x] Added four highway sectors, mission records, rival disputes, defence bonuses and the unlockable Crown Circuit. City turf stays independent. Saves without frontier or kit fields load with defaults.
- [x] Added three workshop kits with per-car ownership, crew loan support and purchase rollback. F now has distinct crew effects for Zuri, Kamau and Amani.
- [x] Godot 4.8 headless source checks on Linux. The previous 18 checks and eight FrontierRun cases passed. Run tests/FrontierRun.gd with -- followed by 0, 1, 2, 3, "3 surge" (two arguments), --systems, --tactics or --crown. Use the same fixed 60 FPS and build directory as above. Both Last Voltage routes passed with distinct payouts. Crown Circuit finished in 218.15 seconds with a saved Bronze time. The heist driver now takes the open lane at a roadblock. Two consecutive crew runs passed after the change.
- [ ] Test the rendered territory board, air search ring and kit text at 720p, check traffic and pursuit difficulty by hand, then rebuild the Windows package in place. The cloud run did not modify the existing executable or PCK.

## January 3 cloud release candidate • December 22
- [x] Restored cloud touch controls and added persistent driver settings under Esc or II. Godot 4.8 headless TouchRun passed and Windows PCK booted. No hardware benchmarks yet.
- [ ] Owner expanded scope to scalable PC and mobile, original combat, racing, crew territories and multiplayer. Start with host/join and two-client synchronization tests. Preserve offline play. Verify rendered UI, frame pacing and device builds before release.

## December 22, 2026 • Night Convoy on upgrade/jan03

Based on 82cfd84. The cloud checkout matched Git tree 89501b9 before edits. No new assets or services. Existing runner and vehicle visuals are reused.

- [x] Optional LAN free roam. Open Esc or II → LAN / Night Convoy. Host plus two clients on trusted IPv4 LAN, UDP 27103. Offline by default. ENet sends 44-byte poses at up to 20 Hz and host rosters of up to 88 bytes per recipient. Remote drivers have no collision or gameplay authority. Android preset requests network permission. See release/PLAY.txt.
- [x] Godot 4.8 stable 6b1d9928d, Linux headless. After import, run `bash tests/convoy.sh` in real time. Two consecutive final runs each reported CONVOY_OK host, a and b. Three separate processes used loopback, isolated user data, mouse host/join and simulated touch join. Verified invalid address rejection, on-foot peers, vehicle entry, distinct paint/rim IDs, movement over 2 m, distinct highway positions 30 m apart, visibility flags, pause, client departure, host departure and an accelerated timeout. An earlier test missed client departure before host shutdown. Sending the full roster each update fixed stale markers.
- [x] Offline source checks at fixed 60 FPS with NAIROBI_PREVIEW pointing to build passed without script errors. TouchRun --touch, Framework (including 20 transfer cycles), HandlingRun, DistrictRun --playtest and --night, WireRun --races and FrontierRun --systems. Both Windows Desktop and Android preset PCKs exported and booted for 90 frames each with Linux headless Godot, using --touch for Android.
- [ ] Native exports attempted. Godot 4.8 Windows x64 and Android APK templates absent. Android also reports invalid Java SDK setup, missing platform-tools and no debug keystore configured. No EXE or APK produced. Windows standalone untouched.
- [ ] Check rendered labels, map and touch layout, physical LAN and reconnects, packet loss and 4 GB Android frame pacing. Traffic, progression and race results remain local. Shared competitive races still pending.

## December 22, 2026 • Ridge 400 flying sprint

Based on 0194e46 on upgrade/jan03. The cloud source matched Git tree 10357bc before edits. Baseline Night Convoy passed. No new dependencies, downloads or third-party assets.

- [x] A1 in free roam, 660–1060 m north of the origin. Enter either end moving forward. The clock interpolates start, split and finish crossings. The HUD compares the 200 m split to the saved run. Each original gate uses one combined unlit mesh plus a label. The minimap marks the course. The optional save fields ridge_ms and ridge_split default to zero for existing players.
- [x] Night Convoy shows the fastest run per connected driver. Each device times its own car. The host relays a separate 12-byte score message per entry about twice a second. Session times clear on departure. Existing pose messages, campaign payouts and car physics are unchanged.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/RidgeRun.gd -- --traffic` or omit the traffic flag for an empty road. Both passed. Scripted entry speeds of 64 and 42 m/s produced northbound 6.128 s (3.112 split) and southbound 7.892 s (4.203 split). Checked pause, invalid crossings, slower retry, best reload, unchanged money and reputation, and campaign suppression. Fixed a lingering finish banner hiding the next approach.
- [x] Two consecutive final `bash tests/convoy.sh` runs passed. Separate host, mouse client and simulated touch client on loopback agreed to the millisecond on 6.128, 8.019 and 6.908 s respectively. The controlled LAN runs disabled street traffic. Checked session cleanup, player departure and host loss. The test compares numeric results separately from local driver labels.
- [x] TouchRun --touch, Framework, HandlingRun, SpeedRun, DistrictRun --playtest and --night, WireRun --races and FrontierRun --systems passed at fixed 60 FPS. The first Framework run reported two leaked objects when removing the mission before startup. Deferred gate creation to node readiness and the verbose rerun passed without leaks.
- [x] Windows Desktop and Android preset packs included both new runtime scripts. Each booted for 90 frames under Linux headless Godot, Android with simulated touch.
- [ ] Native exports still blocked by missing Windows and Android 4.8 templates. Android also reports invalid Java SDK, missing platform-tools and no debug keystore. No EXE or APK created. Verify gate visibility, HUD readability, device frame pacing, Wi-Fi and packet loss on hardware. Timings are for friendly competition with local traffic, without a synchronized grid or host adjudication.

## December 23, 2026 • Driver style

Based on 5d20475 on upgrade/jan03. The cloud checkout matched Git tree f405197 before editing. RidgeRun --traffic and the three-process Night Convoy baseline passed. No downloads, third-party assets or services.

- [x] Esc or II → Driver style. Preview and rotate a driver, choose a cut, jacket colour, headwear, bottoms, trainers and skin tone, then save or cancel. Reset changes only the draft. A separate local driver-look.cfg holds the selected outfit. Campaign state, physics, currency and collision dimensions are unchanged.
- [x] The same original five-mesh runner appears in play, in the wardrobe and on other players' screens. The isolated 400 × 470 viewport renders on changes and is released on close. A separate 12-byte style message keeps the existing pose and score formats. Clients report their own selections and the host relays them. Range, sender and rebuild frequency checks bound remote changes.
- [x] Linux Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/WardrobeRun.gd` and repeat with `-- --touch`. Both passed. All 12,288 selection codes round-tripped. Each menu option was exercised. Checked preview bounds across eight angles, five mesh groups, camera isolation, cancel/reset, failed save, stride preservation, enter/exit and resume with an uncommitted preview. In a separate isolated profile, saved code 12287 from desktop and read it back on a fresh simulated touch launch.
- [x] Two post-change runs of `bash tests/convoy.sh` passed. Host, mouse client and simulated touch client changed clothes while connected on loopback. All three verified both remote outfits, rejected invalid and misattributed updates, then entered cars and agreed on Ridge times of 6.128, 8.019 and 6.908 s. Client and host departure checks passed.
- [x] Headless fixed 60 FPS suite also passed RidgeRun --traffic, TouchRun --touch, Framework including 20 transfer cycles, HandlingRun, SpeedRun, DistrictRun --playtest and --night, WireRun --races and FrontierRun --systems. Fixed a temporary orphaned label found during boot checks. Both platform PCKs contained the new runtime scripts and booted for 90 frames with Linux Godot, Android with simulated touch.
- [ ] Verify actual lighting, outfit clipping and touch targets on hardware. Camera projection was checked headlessly. The cloud display could not start a graphical session. Physical Wi-Fi and 4 GB Android frame pacing remain unverified. Native export attempts still lack Windows x64 and Android 4.8 templates. Godot also reports invalid Java SDK configuration, missing Android platform-tools and no debug keystore. No EXE or APK built.

## December 23, 2026 • Signal Break

Started from 9dfad19 on upgrade/jan03, matching Git tree e8bbb56. WardrobeRun --touch, RidgeRun --traffic and the host with two clients passed before editing. No downloads or new dependencies.

- [x] Junction Garage → B / Jobs → Radio → 5. Take the selected car onto a closed A2 stretch. Hold W and F or steer while holding PULSE on touch. Line up at 50+ km/h and evade a striped lane marked 1.85 s before impact. Text directions and three synthesized cues supplement colour. Clear Redline, Phantom and Kingsway in 42 s. The final drone switches lanes. Local solo play works offline. Night Convoy does not replicate combat.
- [x] Three combined meshes plus the targeting eye and beam. No new dynamic lights or physics bodies. Highway traffic and patrols stay off the course through the result screen. Attacks drain event shields. Ordinary collision wear still applies. First clear awards KSh 800 and 10 REP. The optional pulse_best field defaults to zero for existing saves.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/PulseRun.gd` and repeat with `-- --touch`. Desktop used scripted steering and throttle with real physics and key events for menus and firing. Touch used simultaneous stick and PULSE events. Both cleared twice with nine hits, two dodges, three shields and 1524 points per run. Simulated touch also passed at fixed 30 FPS. These are simulation settings, not performance measurements.
- [x] Checked stationary lockout, warnings, depletion and recharge, pause, mobile repairs overlay, shield loss, retry, return on foot, reload, replay without duplicate pay, leaving while firing and a locked save rollback. An accelerated test exited while two WAVs were still releasing. Allowed the mixer 350 ms after scene cleanup. Final desktop and touch runs exited without warnings.
- [x] Regression passes at fixed 60 FPS included WardrobeRun desktop and touch, RidgeRun --traffic, TouchRun --touch, Framework, HandlingRun, SpeedRun, DistrictRun --playtest and --night, WireRun default and --races, FrontierRun --systems. Two post-change `bash tests/convoy.sh` passes on loopback verified a host and two clients including simulated touch, remote outfits, vehicle movement, pause, client and host departure and matching Ridge times of 6.128, 8.019 and 6.908 s.
- [x] Windows Desktop and Android preset data packs contained SignalBreak and excluded PulseRun. Each booted for 90 frames on Linux headless Godot, with simulated touch for Android.
- [ ] Native release exports failed. Missing Windows x64 and Android 4.8 templates, invalid Java SDK setup, missing Android platform-tools and no debug keystore configured. No EXE or APK produced. Verify camera and stripe visibility, sound mix, touch layout and performance on 4 GB Android and PC hardware. Physical Wi-Fi testing remains open.

## December 23, 2026 • Optional six-speed manual transmission

Started from 21ae41b on upgrade/jan03. The cloud checkout matched Git tree 00bd3bc. Signal Break on simulated touch and the three-process Night Convoy baseline passed before editing. The existing untracked CrewOps UID was left alone. No downloads, external assets or new dependencies.

- [x] Pause → Transmission → Manual. Shift up with L and down with K. Tap UP or DOWN on touch, or slide GAS to UP and back, BRAKE to DOWN and back. A swipe holds the pedal and changes gear once. Automatic remains the default. The setting persists in drive.cfg independently of campaign saves. Shifts use the existing player car, suspension, grip and audio. No new geometry, sound players or network messages.
- [x] Manual mode holds gears, reduces pull at low RPM in a tall gear, interrupts torque during shifts and adds engine braking on lift. The speed display shows RPM and shift cues. Early upshifts and downshifts above the lower gear's redline are rejected with text feedback. A stop selects first. Reverse retains the existing brake delay.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/ShiftRun.gd` and repeat with `-- --touch`. Desktop used keyboard shift events and action pedals. Touch used simulated taps and drags at fixed 60 and 30 FPS. On the empty A2 test straight all three held first at 57.59 km/h, reached 237.63 km/h in sixth and lost 3.76 m/s over the first second after lifting. The run ends the acceleration check at 66 m/s. These figures describe the simulation, not hardware performance or maximum speed.
- [x] Checked pause menu bounds, persisted selection, shift lockout and warnings, safe downshift, brake to reverse, return to automatic and touch pedal retention. The test explicitly enabled the normally disabled headless soundscape. Motor pitch scale fell from 2.83 to 1.79 after the first shift. Fixed test startup ordering and allowed the audio mixer 350 ms to finish after cleanup. Verbose desktop and touch reruns exited cleanly.
- [x] The fixed 60 FPS automatic suite passed with PulseRun and WardrobeRun desktop and touch, RidgeRun --traffic, TouchRun --touch, Framework, HandlingRun, SpeedRun, DistrictRun --playtest and --night, WireRun --races and FrontierRun --systems. Stock SpeedRun reached 100 km/h in 5.02 s, peaked at 257.20 km/h and stopped from 70 mph in 47.96 m. TouchRun, PulseRun and WardrobeRun also passed at fixed 30 FPS with simulated touch.
- [x] `bash tests/convoy.sh` and `CONVOY_MANUAL=1 bash tests/convoy.sh` passed on loopback. Host and two clients agreed on Ridge 400 times of 6.128, 8.019 and 6.908 s in automatic. In the mixed run the touch client shifted from fifth to sixth under throttle and all peers recorded 6.808 s for that driver. The timed runs use scripted rolling starts and disabled traffic. Checked outfits, movement, pause, departures and offline fallback. Each driver still controls their own car and timing.
- [x] Both Windows Desktop and Android preset PCKs included SupraDrive and excluded ShiftRun. Both booted for 90 frames under Linux headless Godot with simulated touch for the Android pack.
- [ ] Native export attempts still lack Godot 4.8 Windows x64 and Android templates. Android also reported invalid Java SDK setup, missing platform-tools and no debug keystore configured. No EXE or APK created. Hardware checks remain for rendered HUD clearance, pedal ergonomics, audible engine transitions, Wi-Fi play and frame pacing on 4 GB Android and PC.

## December 23, 2026 • A2 Launch standing 400

Started from 5f36c4a on upgrade/jan03. The cloud checkout matched Git tree 7ce219d. Baseline ShiftRun --touch and the mixed-transmission three-process Night Convoy passed. The existing untracked CrewOps UID was left alone. No downloads, external assets or new services.

- [x] Junction Garage → B / Jobs → Radio → 6. Start from rest on a closed stretch of A2 with the selected car. Three lights and text signal the start. Keep between the mint stripes, check the 200 m split and cross the finish within 30 seconds. The HUD shows remaining distance and estimated LAN position. No fee, cash or REP. The optional launch_best field holds the local best. Garage return uses the existing job snapshot. The course reuses the three Ridge arches and draws 100 lane dashes in one MultiMesh without additional lights or physics bodies.
- [x] Offline solo runs pause normally. In Night Convoy the host waits for every connected driver's opt-in, assigns two or three non-colliding grid slots and sends the countdown. Each driver times their run from the received start signal with pause time included. The host relays the sorted results using separate reliable 36-byte messages. Existing pose, wardrobe and Ridge messages remain unchanged. Driver times are self-reported. Latency, frame pacing and the 20 Hz remote positions can affect close calls. Intended for friendly play.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/LaunchRun.gd` and repeat with `-- --touch`. Desktop and simulated touch passed at fixed 60 and 30 FPS. Full throttle took 13.191 s with an 8.686 s split and 176 km/h finish. Nitro replay improved to 12.618 s on desktop and 12.619 s with simulated touch, both at 185 km/h. Checked start lock, solo pause, traffic closure, lane violation, retry, garage return and record reload. The fixed FPS settings do not measure device performance.
- [x] Real-time loopback `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed with separate host, desktop and simulated touch clients. All three reported the same lane times of 13.294, 13.200 and 13.897 seconds. One client intentionally delayed launch. `CONVOY_LAUNCH=duo bash tests/convoy.sh` passed at 13.217 and 13.194 s. Both tests verified the second grid, a withdrawal, host exit and safe return. The original `bash tests/convoy.sh` and `CONVOY_MANUAL=1 bash tests/convoy.sh` passed with two clients each.
- [x] Fixed 60 FPS regression suite passed ShiftRun, PulseRun and WardrobeRun on desktop and simulated touch, RidgeRun --traffic, TouchRun --touch, Framework including 20 entry and exit cycles, HandlingRun, SpeedRun, DistrictRun --playtest and --night, WireRun --races and FrontierRun --systems.
- [x] Both Windows Desktop and Android preset data packs included Launch400 and LaunchGrid and excluded LaunchRun. Each booted for 90 frames in Linux headless Godot, Android with touch simulation.
- [ ] Native exports attempted. No EXE or APK produced. Both platforms lack Godot 4.8 export templates. Android also reports invalid Java SDK configuration, missing platform-tools and no debug keystore. Verify rendered lights, HUD and lane visibility, physical Wi-Fi with latency and loss, and performance on PC and 4 GB Android hardware.

## December 23, 2026 • Sound mix and driving cues

Started from d74153f on upgrade/jan03 with matching cloud tree ae934d3. Baseline offline touch A2 Launch and a host with two clients passed. Preserved the existing untracked CrewOps UID. No downloads, new services or third-party sounds.

- [x] Pause → Sound mix on desktop and touch. Adjust Master, Vehicle, Traffic, Weather, Radio, Action and Race cues in 20% steps. Test compares channels with the same tone. Race focus lowers distracting sounds. Both presets preserve Master. Settings use drive.cfg and retain the old master preference. Offline play and visual prompts remain available.
- [x] Added synthesized three-beat countdown, higher start tone and rising manual UP chirp. Wind varies with speed and stops at rest. Covered highway sections fade the rain, reduce wind and add 58 and 113 ms stereo reflections on Vehicle. The two-second mono wind loop and tones use 11,025 Hz 16-bit samples generated once per scene. No per-frame sample synthesis or additional network traffic.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/SoundRun.gd` and repeat with `-- --touch`, then both at 30. All four passed. Checked 1280 × 720 control bounds, mouse and simulated touch, legacy and malformed values, save failure, presets and reload. With Master at 60% and Race focus, AudioEffectCapture measured preview peaks of 0.14582 for Race cues and 0.02916 for Radio. Sending the same signal through the muted Radio bus gave 0.00000 while Race cues remained at 0.14582.
- [x] SoundRun enabled audio in headless play, checked three counts, GO and one shift chirp while holding first at 57.59 km/h, then another after shifting. Wind gain rose from 0.0572 to 0.1702 on the fast approach and fell to 0.0538 under cover. Rain dropped from −25 to −43 dB and recovered outside. Verified the delay switches off. LaunchRun passed offline on desktop and simulated touch at fixed 30 and 60 FPS with countdown assertions.
- [x] Framework initially reported a missing campaign node in isolated vehicle scenes despite a zero exit code. Moved DriveAudio under BeforeKickoff. Framework rerun and final import were clean. Fixed 60 FPS regressions passed ShiftRun, PulseRun and WardrobeRun on desktop and simulated touch, RidgeRun --traffic, TouchRun --touch, HandlingRun, SpeedRun, DistrictRun --playtest and --night, WireRun --races and FrontierRun --systems.
- [x] Real-time loopback `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed. Host, desktop and simulated touch clients each triggered three counts and one GO, agreed on lane times of 13.213, 14.063 and 13.247 s and verified the second grid. `CONVOY_MANUAL=1 bash tests/convoy.sh` passed with all three recording Ridge times of 6.128, 8.019 and 6.808 s.
- [x] Exported Windows Desktop and Android preset PCKs and booted each for 90 frames on Linux headless Godot with touch simulation for Android. Verified seven buses and the Vehicle delay in each pack. Both included DriveAudio and SoundMix and excluded SoundRun.
- [ ] Native exports attempted. No EXE or APK created. The cloud lacks Windows x64 and Android templates for Godot 4.8. Android also reported invalid Java SDK setup, missing platform-tools and an unconfigured debug keystore. Check actual speakers and headphones, UI rendering, Wi-Fi and frame pacing on 4 GB Android and PC. Fixed simulation rates do not measure hardware performance.

## December 24, 2026 • Race your A2 solo ghost

Started from b1fa5ef on upgrade/jan03 with matching cloud tree f2cb1e2. Baseline SoundRun on simulated touch and A2 with a host and two clients passed. Preserved the untracked CrewOps UID. No downloads, external assets or new services.

- [x] Junction Garage → B or Jobs → Radio → 6. Finish A2 Launch solo and retry to race a blue coupe on the right. It replays the fastest recorded solo distance trace, independent of the overall best and LAN standings. The progress bar marks the ghost even when out of sight. The HUD states the gap in metres and the signed time difference at 200 m. Results compare finish times and splits. The ghost uses a single unlit mesh with no physics, lights, shadows or network messages.
- [x] Sample longitudinal position in centimetres every 100 ms of simulation time and interpolate through the exact finish. At most 301 points per slot. Older slots retain their overall times. Ignore invalid optional traces. Only a faster solo finish replaces the replay. A failed checkpoint rolls the change back.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/LaunchRun.gd`, repeat with `-- --touch`, then both at 30. All four passed. The 13.191 s run saved 133 points in 742 bytes of JSON. The ghost reached 199.9926 m at the 8.686 s split. Nitro beat it by 0.573 s on desktop (12.618 s) and 0.572 s on simulated touch (12.619 s). Verified ahead and behind indicators, live split gain, pause, lane DNF, retry cleanup, reload and slower finish, invalid samples, legacy record and failed write. The failed-write test points a private test slot at an invalid path because a protected slot suspends mission updates.
- [x] Real-time loopback `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed with separate host, desktop and simulated touch clients. Seeded all three with local ghosts, verified no ghost spawned and the records survived the race and reload. All peers reported lane times of 13.196, 13.938 and 13.187 s, then verified a second grid and withdrawal. `CONVOY_MANUAL=1 bash tests/convoy.sh` passed with Ridge times of 6.128, 8.019 and 6.808 s, a touch upshift, peer pause and departures.
- [x] Fixed 60 FPS regressions passed SoundRun, ShiftRun, PulseRun and WardrobeRun on desktop and simulated touch, RidgeRun --traffic, TouchRun --touch, Framework, HandlingRun, SpeedRun, DistrictRun --playtest and --night, WireRun --races and FrontierRun --systems. Corrected a GDScript type inference error in the wheel mesh during development and reran the affected launch and LAN checks.
- [x] Exported Windows Desktop and Android preset PCKs with LaunchGhost and PaceCar and without LaunchRun. Both booted for 90 frames in Linux headless Godot. A separate 300-physics-frame probe in each pack seeded a 10 s linear replay and left the player stationary. Both showed a 79.3 m deficit at 1.98 s with a single 668-triangle mesh. Android used touch simulation.
- [ ] Native exports attempted. No EXE or APK produced. Missing Godot 4.8 Windows x64 and Android templates. Android also reported invalid Java SDK setup, missing platform-tools and no configured debug keystore. Rendered ghost visibility, UI clearance, physical LAN and frame pacing on 4 GB Android and PC still need hardware checks.

## December 24, 2026 • Traffic radar and crossing warnings

Started from 1890ed2 on upgrade/jan03 with matching cloud tree e625b09. Baseline offline LaunchRun at fixed 30 FPS on simulated touch and three-process A2 Launch passed. Preserved the existing untracked CrewOps UID. Original Godot drawing code with no external assets, downloads or services.

- [x] Choose Traffic view in pause or cycle Mirror → Radar → Off with M or MORE → TRAFFIC. Desktop defaults to Mirror and touch to Radar. The choice persists in drive.cfg. Switching away from Mirror releases its viewport. The radar uses a vehicle-relative diagram, text and symbols, with clean-pass progress in pursuit. It hides on foot, in menus, during A2 Launch and during Signal Break.
- [x] A 10 Hz scan projects nearby local traffic, patrols and rivals at their current velocities for up to 2.4 seconds. Warn about the earliest predicted overlap or occupied crossing, with independent left and right blind-spot indicators. Crossing occupancy uses the same check as police enforcement. No steering, braking, collision, reward or network changes. The estimate can miss turns and sudden changes. Scenery, spike strips and non-colliding peers and ghosts are outside the scan.
- [x] Godot 4.8 stable 6b1d9928d on headless Linux. Run `godot --headless --fixed-fps 60 --script tests/RadarRun.gd`, repeat with `-- --touch`, then both at 30. All four passed. Verified mouse, simulated touch and M, control bounds, malformed preference fallback, saved view and frame cap, pause, reload and mirror viewport release. Tested a live traffic stream, then isolated three traffic bodies for repeatable projection checks. Parallel, diverging and merging paths, rear priority and simultaneous blind spots passed at headings 0°, 90° and 180°. Occupied crossing showed YIELD at 2.0 s and cleared for travel away or a walker back at the curb.
- [x] Braking test with traffic AI suspended and a lead vehicle moving at 18 m/s. From 36 m/s the player received an AHEAD estimate of 1.87 s. After two seconds on the brake, speed was 15.44 m/s, centre separation 22.12 m and warning clear. An early test allowed unrelated vehicles to drift into the scan. Parked them outside range for the controlled checks.
- [x] Fixed 60 FPS regression suite passed LaunchRun, SoundRun, ShiftRun, PulseRun and WardrobeRun on desktop and simulated touch, RidgeRun --traffic, TouchRun --touch, Framework, HandlingRun, PoliceRun, SpeedRun, DistrictRun --playtest and --night, WireRun --races and FrontierRun --systems. PoliceRun logged 18 overtakes, 19 signalled moves and zero damage on the A2 return.
- [x] Real-time loopback `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed with separate host, desktop client and simulated touch client. All reported A2 lane times 13.195, 13.933 and 13.190 s. `CONVOY_MANUAL=1 bash tests/convoy.sh` passed with all peers agreeing on Ridge times 6.128, 8.019 and 6.808 s. Verified the touch upshift, pause and departures.
- [x] Both preset PCKs included TrafficRadar and RearMirror, excluded RadarRun and booted for 90 frames in Linux headless Godot. A separate probe in each pack confirmed the expected default, one camera in Radar, AHEAD at 0.639 s for nearer bus traffic, then YIELD at 2.0 s when buses were moved clear. Android used simulated touch.
- [ ] Attempted both native exports. No EXE or APK produced. Missing Godot 4.8 Windows x64 and Android templates. Android also reported invalid Java SDK setup, missing platform-tools and an unconfigured debug keystore. Still need rendered readability, physical Wi-Fi and performance tests on 4 GB Android and PC. Fixed simulation rates are not hardware benchmarks.

## December 24, 2026 • Per-car handling and touch menu repair

Restored the cloud checkout from upgrade/jan03 at b34e8d5 and verified all 205 tracked files against tree 61b8504. Baseline RadarRun on simulated touch at 30 FPS and a three-process manual Ridge race passed. Preserved the untracked CrewOps UID. Original code and UI only. No new assets, downloads, network dependencies or services.

- [x] Fixed a touch regression reproduced with garage rival selection and workshop input. LastLight and NightJobs consumed finger events while their panels were open. They now leave raw touches and drags for TouchDrive to translate. Verified the garage, crew selection, Back, Tune, Fit Build and closing the board with simulated finger events.
- [x] At Junction Garage press V or tap Garage → Tune. Use 7 to preview Street, Touring, Sport or Drift and Enter or Fit Build to save. Each car has a free setting. The driver HUD shows the profile and absolute slip angle during a drift. Steering changes blend in between 8 and 30 m/s. The original Street response remains the default for old saves and AI. No added rendering passes or changes to the speed limiter, shift mode or brake input.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/TuneRun.gd`, repeat with `-- --touch`, then both at 30. All four passed. Covered invalid and legacy records, cancelled previews, insufficient funds, a failed write with a KSh 350 engine upgrade, refund and retry, stock refit, changing among four cars and reloading. The failure uses an invalid path on a private test slot.
- [x] Controlled A1 runs with traffic and police updates suspended gave identical readings in all four runs. Sampled throttle after three physics ticks from 32 m/s. Measured lateral travel 90 ticks after a 55 m/s entry with 15 ticks of steering. Measured slip 22 ticks into a handbrake turn from 32 m/s in each direction. After 50 ticks of release, lateral speed was below 1 m/s and yaw rate below 0.2 rad/s.

| Profile | Throttle fraction | Lateral travel | Slip |
| --- | ---: | ---: | ---: |
| Street | 0.45 | 2.511 m | 11.52° |
| Touring | 0.25 | 1.852 m | 8.37° |
| Sport | 0.75 | 2.815 m | 11.52° |
| Drift | 0.45 | 2.531 m | 14.92° |

- [x] 18 fixed 60 FPS regression cases passed across HandlingRun, WireRun (direction, crew, races), ShiftRun (desktop and touch), RadarRun, LaunchRun, TouchRun, Framework, SpeedRun, RidgeRun --traffic, PulseRun, SoundRun, WardrobeRun, DistrictRun (playtest and night) and FrontierRun --systems. Repeated TouchRun, ShiftRun, RadarRun, LaunchRun, PulseRun, WardrobeRun and SoundRun with simulated touch at 30 FPS after the UI changes. All seven passed.
- [x] Real-time ENet loopback with a host and two clients (desktop and simulated touch). `CONVOY_LAUNCH=1 CONVOY_MANUAL=1 bash tests/convoy.sh` passed with all peers reporting A2 lane times of 13.184, 13.927 and 13.210 s, a second grid and withdrawal. `CONVOY_MANUAL=1 bash tests/convoy.sh` passed with matching Ridge times of 6.128, 8.019 and 6.808 s, moving remote cars, pause and departure.
- [x] Both Windows Desktop and Android preset PCKs included the handling code and excluded TuneRun. Each booted for 90 frames in Linux headless Godot. A separate pack probe opened the garage, fitted Touring for free, closed the board and reloaded the scene from the slot. Android used simulated touch. An initial assertion compared raw JSON floats with integer IDs. The repeat through the game loader verified Touring and normalized IDs [1, 0, 0, 0] in both packs.
- [ ] Native exports attempted. No EXE or APK produced. Missing Godot 4.8 Windows x64 and Android export templates. Android also reported invalid Java SDK setup, missing platform-tools and no configured debug keystore. Rendered UI, physical Wi-Fi, actual phone touch and frame pacing on 4 GB Android and PC still need hardware testing. Fixed simulation rates do not establish device performance.

## December 26, 2026 • Neon Weave and two-thumb drifting

Nova started from 5f8fd39 on upgrade/jan03. Verified the 207-file checkout against tree 2e5c1ac. Baseline TuneRun on simulated touch and a three-process Ridge race passed. Left the unrelated CrewOps UID alone. Original geometry and code, no new downloads, paid services or assets.

- [x] At Junction Garage open Jobs → Radio → 7. Clear four of six alternating drift strips over 448 m under the A2 canopy in 35 seconds. NeonWeave and NightJobs score new forward distance with directional slip, on-road contact and consecutive clears. Each strip uses one combined 240-triangle unlit mesh and a 170 m visibility limit. WireBoard shows approach direction, release guidance and OK or X markers. RearMirror and TrafficRadar hide during the event. TouchDrive supports sliding between GAS and DRIFT. Updated release/PLAY.txt and export_presets.cfg.
- [x] Godot 4.8 stable 6b1d9928d on headless Linux. Run `godot --headless --fixed-fps 60 --script tests/WeaveRun.gd` with and without `-- --touch`, then both at 30. All four passed. Digital steering scored 1,567 points and simulated touch scored 1,559 in 16.33 s for six strips at both rates. A straight pass scored zero and failed. A four-strip replay scored 837 and 838 respectively, retaining the higher record. Verified pause, retry, missing and invalid records, a failed save with no payout, reload, one KSh 650 and 10 REP payout, return to the garage and course cleanup.
- [x] Early trials missed real slip while the tyres regained grip after release. Counted this phase while the car is still sliding. Fixed a HUD type inference error and repeated the import. In a separate 30 FPS simulated touch probe using the workshop, Touring, Sport and Drift cleared all six with 1,345, 1,567 and 1,785 points respectively.
- [x] 22 fixed 60 FPS regression cases passed. TuneRun, PulseRun, LaunchRun and RadarRun used desktop and simulated touch. ShiftRun, TouchRun, SoundRun and WardrobeRun used simulated touch. Also passed WireRun --direction, --crew and --races, Framework, HandlingRun, SpeedRun, RidgeRun --traffic, DistrictRun --playtest and --night and FrontierRun --systems.
- [x] Real-time loopback host plus desktop and simulated touch clients passed `CONVOY_LAUNCH=1 CONVOY_MANUAL=1 bash tests/convoy.sh` with all peers reporting 13.191, 13.954 and 13.179 s on A2. `CONVOY_MANUAL=1 bash tests/convoy.sh` agreed on Ridge times of 6.128, 8.019 and 6.808 s.
- [x] Windows Desktop and Android preset PCKs included NeonWeave and TouchDrive and excluded WeaveRun. Both booted for 90 frames and passed the external WeaveRun driving and save checks at fixed 30 FPS on Linux, with simulated touch for Android.
- [ ] Native export attempts produced no EXE or APK. Missing Godot 4.8 Windows x64 and Android templates. Android reported an invalid Java SDK, missing platform-tools and an unconfigured debug keystore. The existing Windows installation remains unchanged. Next verify strip visibility and touch timing on a 4 GB Android phone, rendered PC UI, physical Wi-Fi and frame pacing.

## December 26, 2026 • Night Convoy drift standings

Nova verified the live upgrade/jan03 base at 4b07ec7 (tree e3c0815) and preserved the pending drift standings work and unrelated untracked CrewOps UID. No new assets, services or downloads.

- [x] Host or join before choosing Jobs → Radio → 7. NeonWeave and NightJobs now send successful saved scores to Convoy. The host relays a separate 12-byte message per score. ConvoyPanel and WireBoard show session bests. Drivers can start independently. Only the best result per connected driver counts. The host trusts each device's scoring. Local records and payouts stay separate. See release/PLAY.txt and release/KNOWN-ISSUES.txt.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Repeated `CONVOY_WEAVE=1 bash tests/convoy.sh` with a host, desktop client and simulated touch client in separate real-time loopback processes. WeaveRun drove six, four and five strips respectively. All three ranked scores 1,559, 1,174 and 837. Verified live rival target, pause panel, out-of-range scores, sender and session checks, no replacement by lower scores, a local 3,000-point best excluded from standings, no repeat reward, departures and offline return.
- [x] A2 Launch and manual Ridge three-process regressions agreed to the millisecond at 13.198, 13.960, 13.195 s and 6.128, 8.019, 6.808 s. Eleven fixed 60 FPS checks passed including WeaveRun desktop and touch, RidgeRun --traffic, TouchRun, PulseRun, LaunchRun, TuneRun, WardrobeRun and SoundRun on touch, FrontierRun --systems and Framework.
- [x] Both preset PCKs booted for 90 frames and passed standalone 30 FPS WeaveRun probes. A Windows preset host and desktop client with an Android preset simulated touch client agreed on the same three scores. In a separate probe the host left after strip two at 9.55 s. All three finished offline and reloaded 1,559 points, KSh 650 and 10 REP. All probes ran under Linux Godot.
- [ ] No EXE or APK. Both native template sets are missing. Android export also lacks valid Java SDK configuration, platform-tools and a configured debug keystore. Next verify Wi-Fi disconnects, rendering and frame pacing on real devices.

## December 26, 2026 • Live Neon Weave points comparison

Nova continued from 40e4576 on upgrade/jan03. No new assets, downloads or network messages.

- [x] NeonWeave, NightJobs and WireBoard now show the value of a qualifying strip before the far edge, then compare completed strips to the top connected rival or the saved personal best. A bar and text distinguish points needed to beat the target, a tie and a lead. The comparison stays hidden until a target exists. Updated release/PLAY.txt.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. WeaveRun passed at fixed 30 and 60 FPS on desktop and simulated touch. Checked first run, target after reload, rival priority, 1,499 vs 1,500 requiring two points, tie, lead, maximum target text width, failed writes and no repeat rewards. Six strips scored 1,567 on desktop and 1,559 on touch at both rates. A four-strip replay retained the higher record.
- [x] Real-time loopback `CONVOY_WEAVE=1 bash tests/convoy.sh` passed. Host, desktop client and touch client agreed on 1,559, 1,174 and 837 points. The last starter saw a live rival score. Both current PCKs passed 90-frame boots and standalone 30 FPS driving probes under Linux. A mixed run with the Windows preset on host and desktop and the Android preset on simulated touch reproduced the same standings.
- [ ] Native exports retried. No EXE or APK produced. Godot 4.8 export templates for both targets are absent. Android also reports an invalid Java SDK, missing platform-tools and no configured debug keystore. Next check the comparison above the touch controls on a physical 4 GB phone and test Wi-Fi timing and PC rendering.

## December 26, 2026 • Workshop liveries and Night Convoy car details

Nova verified upgrade/jan03 at 5c6f7c2, tree 1ba5c96. Preserved the existing untracked CrewOps UID. Baseline simulated touch TuneRun at fixed 30 FPS and a three-process Neon Weave contest passed. Original shader patterns credited in assets/CREDITS.md. No downloads, services or external assets.

- [x] Junction Garage → Tune → 8 previews Apex, Chequer, Sunset, Voltage or Plain. Enter or Fit Build stores the choice per car. Workshop, Hatchback, Bodywork, NightJobs, TouchDrive, WireBoard and Enamel.gdshader handle input, preview, fitting and save rollback. Optional records default to Plain. The patterns reuse the paint material. Updated release/PLAY.txt.
- [x] Fixed remote cars missing fitted body kits, underglow and roof stripes. Convoy and ConvoyRider now carry these and the livery in a separate 12-byte update per driver about twice a second. Remote cars retain the glow surface and tubes without the two extra local OmniLights. The 44-byte movement format, physics and rewards are unchanged.
- [x] Linux headless Godot 4.8 stable 6b1d9928d. Run `godot --headless --fixed-fps 60 --script tests/TuneRun.gd` with and without `-- --touch` and repeat at 30. All four passed. Checked every preview, cancel, failed paid bundle, refund, retry, model changes, reload, malformed records and existing handling measurements. TouchRun --touch, LaunchRun --touch and WireRun --direction passed at fixed 60. Godot reported the livery, striped, coupe and paint uniforms.
- [x] Real-time `CONVOY_MANUAL=1 bash tests/convoy.sh` passed on loopback with host, desktop and simulated touch clients. Each verified both remote drivers' patterns, stripes, kit geometry, glow colours, no dynamic kit lights, invalid sender and range checks, update throttling and movement. All three reported Ridge times of 6.128, 8.019 and 6.808 seconds. Corrected GDScript constant-expression and test variable name errors during development and reran the affected checks.
- [x] Both current Windows Desktop and Android preset PCKs include Enamel.gdshader and ConvoyRider, and booted for 90 frames under Linux Godot. Android used simulated touch.
- [ ] Native exports retried. Missing Windows x64 and Android 4.8 templates, invalid Android Java SDK setup, missing platform-tools and no configured debug keystore. No new EXE or APK. Headless tests checked material parameters and scene structure. Next inspect actual graphics on all four vehicles, Wi-Fi, frame pacing and memory on 4 GB Android and PC hardware.

## 2026-12-27 • Adaptive headlights • Nova

Verified upgrade/jan03 at 3e3ec4e, tree 033285a. Preserved the untracked CrewOps UID. Baseline touch TuneRun at fixed 30 FPS and CONVOY_MANUAL=1 with two clients passed. No downloads, services or added assets.

- [x] BeforeKickoff drives AdaptiveLights on the player's existing two spots. Auto follows yaw up to 9 degrees, raises range at 22 m/s and dips below 16 m/s. A 10 Hz check for nearby street traffic, police and rivals ahead holds low across short gaps. No additional lights or cameras. Remote convoy markers do not trigger dipping. DriveSettings, TouchDrive and release/PLAY.txt cover I while driving and the saved Auto / Low / High pause option. Low disables steering movement. Settings stay local.
- [x] Linux headless Godot 4.8.stable.official.6b1d9928d. Ran `godot --headless --fixed-fps 60 --script tests/LightsRun.gd` with and without `-- --touch`, repeated at 30. All four passed. Measured spot ranges of 85 m on a clear road, 35 m behind a repositioned traffic car, 35 m during hold and 85 m after clearance. Checked malformed preference, low override, high reload, reverse, both yaw directions and damage on all four models. RadarRun desktop and simulated touch plus TouchRun --touch passed at fixed 60.
- [x] Corrected an input type inference error found during import and the first launch test. Clean import and real-time `CONVOY_LAUNCH=1 bash tests/convoy.sh` rerun passed. Host, desktop client and simulated touch client on loopback agreed on [13191, 13973, 13199] ms.
- [x] Windows Desktop and Android --export-pack included AdaptiveLights and excluded LightsRun. Both booted for 90 frames with Linux headless Godot, Android using --touch.
- [ ] Retried both --export-release presets. Missing 4.8 Windows x64 and Android templates, invalid Java SDK setup, missing Android platform-tools and unconfigured debug keystore. No EXE or APK produced. Next verify actual illumination, GPU cost and frame pacing on PC and 4 GB Android, plus multiplayer across physical Wi-Fi devices.

## 2026-12-27 • Pedal overlap fix and analog gamepad driving • Nova

Verified upgrade/jan03 at e6019a8, tree 76849e7. Preserved the untracked CrewOps UID. Baseline simulated touch LightsRun at fixed 30 FPS and real-time three-process A2 Launch passed. No downloads or new assets.

- [x] Reproduced a pedal bug before editing. From 32 m/s after eight settling ticks, pressing W and S together for one second left the signed pedal at zero, brake lights off and speed at 30.66 m/s. GameInput, Transfer and Hatchback now prioritize braking, suppress nitro and keep reverse disengaged during overlap. Analog service braking scales with trigger pressure. AI, handbrake and parking force retain full braking.
- [x] Added named controller bindings in project.godot and device-sensitive prompts in Transfer and YardHUD. See release/PLAY.txt for the Xbox layout, walking, orbit, analog steering, triggers, drift, boost, manual shifts, recovery and pause. Keyboard, mouse or touch still needed for job and garage menus.
- [x] Godot 4.8.stable.official.6b1d9928d Linux headless. Ran `godot --headless --fixed-fps 60 --script tests/PadRun.gd` with and without `-- --touch`, repeated at 30. Four passes with synthetic joypad events. All measured 30.66 / 26.59 / 21.61 m/s after one second of coast / half / full braking. Keyboard W + S and touch Nitro + Brake each matched full braking with brake lights on, stayed stopped and allowed delayed reverse after releasing gas. Checked dead zones, walk, sprint, entry, camera, pause, throttle, steering, boost, drift, shifts, recovery hold, exit and simulated disconnect pause. Fixed an invalid input API call during development and reran import cleanly.
- [x] Fixed 60 FPS Framework, HandlingRun, ShiftRun desktop and simulated touch, TouchRun --touch and RadarRun --touch passed. LightsRun --touch passed at 30. Real-time `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed on loopback. LaunchRun used a simulated right trigger for client A and touch for B. Host and clients agreed on [13224, 13972, 13190] ms.
- [x] Windows Desktop and Android preset resource packs included GameInput, excluded PadRun and booted for 90 frames each under Linux Godot. Android used --touch.
- [ ] Native exports still blocked by absent Godot 4.8 Windows x64 and Android templates. Android also reported invalid Java SDK setup, missing platform-tools and no debug keystore configured. No new EXE or APK. Verify controller mapping and hot unplug on real devices, rendered prompts, 4 GB Android performance, PC performance and physical Wi-Fi.

## 2026-12-27 • Night Wire Radio controller selection • Nova

Fast-forwarded the cloud checkout to 59aefdd on upgrade/jan03 after verifying the eleven changed blobs and tree dcf0604. Preserved the unrelated untracked CrewOps UID. Baseline PadRun --touch at fixed 30 FPS and host plus two clients in A2 Launch passed. No downloads, new assets or services.

- [x] At Junction Garage press D-pad up to open Radio. Up and down cycle all seven jobs with a pointer, brief, input tip, reward or record and solo or LAN mode. A starts or retries after results, B backs out of the list or fires the fictional pulse weapon during Signal Break. View leaves a job. D-pad up returns from results to the selected row. LAN setup and other garage menus still require keyboard, mouse or touch. Updated release/PLAY.txt, project.godot, BeforeKickoff, NightJobs, SignalBreak and WireBoard.
- [x] Reproduced the results board closing when returning from a seated start. LastLight now places the driver at the seat in the same physics tick as the car so garage checks see both together. Corrected a GDScript type inference error in the new row layout and verified a clean reimport.
- [x] Godot 4.8.stable.official.6b1d9928d headless Linux. Ran `godot --headless --fixed-fps 60 --script tests/RadioRun.gd` with and without `-- --touch` and repeated at 30. Four passes with simulated gamepad events. Started and exited all seven jobs on foot, then entered the car and completed Signal Break via trigger, stick and B. All four runs recorded 9 shots, 3 drones down, 3 shields left, 2 dodges, 1524 points, KSh 800 and 10 REP. Tested pause cancellation, retry, loss and seated return to the same row without a second reward. Also passed PadRun --touch at 30, TouchRun --touch, WeaveRun --touch and PulseRun desktop and --touch at 60.
- [x] Real-time `CONVOY_LAUNCH=1 bash tests/convoy.sh` with three loopback processes passed twice. LaunchRun client A joined through the existing keypad, then used controller events to select A2 Launch, accelerate, queue the second grid and leave after host loss. Final host, client A and simulated touch client B agreed on [13191, 13957, 13205] ms.
- [x] Windows Desktop and Android preset packs included WireBoard, excluded RadioRun and booted 90 frames each under Linux Godot. Android used --touch.
- [ ] Native exports retried. Missing both 4.8 export templates, invalid Android Java SDK setup, missing platform-tools and no configured debug keystore. No EXE or APK produced. Still verify rendered layout, physical gamepads, Wi-Fi and frame pacing on PC and 4 GB Android.

## 2026-12-28 • Night Convoy two-driver starts • Nova

Verified upgrade/jan03 at 864e347, tree b29837c. Preserved the unrelated untracked CrewOps UID. Godot 4.8.stable.official.6b1d9928d Linux headless baseline passed RadioRun --touch at fixed 30 FPS and A2 Launch with a host and two clients. No downloads, assets, network services or changes to packet sizes.

- [x] At Junction Garage, Z, D-pad right or A2 GRID queues a connected driver directly. The host can repeat the shortcut to start with one ready rival when a third driver wants to stay in free roam. All-ready starts remain automatic. Joining after an invitation now receives the waiting count. The LAN panel shows live and final lane times. Added controls to release/PLAY.txt.
- [x] LaunchGrid and Convoy retain the host's lane assignment and 36-byte state messages. NightJobs rechecks eligibility at dispatch. BeforeKickoff, Launch400, TouchDrive, WireBoard and ConvoyPanel show readiness and controls. Touch updates the shortcut without resetting held controls.
- [x] Ran `CONVOY_LAUNCH=pair bash tests/convoy.sh` twice on loopback using three processes with separate user directories. PairRun verified offline rejection, two late arrivals, host-only selection, an unseated third player entering and leaving a car during the race, then joining a three-driver rematch by touch. Final run agreed on [13222, 13223] ms in all processes. Checked spectator results in Pause → LAN, no spectator reward or best time, rematch lanes and withdrawals. Inputs used keyboard, simulated controller and simulated touch.
- [x] Standard three-driver regression `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed. All peers agreed on [13179, 13936, 13208] ms and rejoined the next grid. Withdrawal and host loss checks passed.
- [x] Source regressions at fixed 30 FPS passed RadioRun and LaunchRun with --touch. At 60 FPS passed LaunchRun and PadRun on desktop and TouchRun --touch. Both Windows Desktop and Android resource packs included LaunchGrid and ConvoyPanel, omitted PairRun and booted 90 frames under Linux Godot, with --touch for Android.
- [ ] Native export attempts still failed. Missing Godot 4.8 Windows x64 and Android templates, invalid Java SDK setup, missing Android platform-tools and unconfigured debug keystore. No EXE or APK produced. Next check rendered prompts, physical controllers, Wi-Fi timing, memory and frame pacing on PC and 4 GB Android.

## 2026-12-28 • Night Stakes slipstream and photo finishes • Nova

Verified upgrade/jan03 at b0d4693, tree 62a2e0b. Left the unrelated CrewOps UID untracked. Baselines passed WireRun --races and the three-process A2 pair test. No downloads, new assets, save fields or services.

- [x] Reproduced an incorrect solo loss. The player crossed a third of the way through the tick, the rival at four ninths, but the rival ended farther past the line. StreetRace now interpolates the finish time and compares arrival fractions. DraftRun tests both orders, the 1.9 ms margin, the winning 27006 ms record and payout. A repeat race with traffic updates suspended also exposed stale hazards. AI now skips freed bodies.
- [x] In solo and crew Night Stakes the player, teammates and rivals can slipstream. Align 14–20 m behind a racer at speed. StreetRace checks only the two or four competing cars and uses the strongest wake. Hatchback reduces existing aerodynamic drag by up to 30%. Wind gain drops in DriveAudio. WireBoard shows DRAFT or a CLOSE warning. Braking and unsafe closing cancel the benefit. No new lights, viewports or physics bodies. Updated release/PLAY.txt.
- [x] Godot 4.8.stable.official.6b1d9928d Linux headless. Ran `godot --headless --fixed-fps 60 --script tests/DraftRun.gd` with and without `-- --touch`, then both at 30. Four passes. After 120 physics ticks coasting from 55 m/s with a moving rival, clear versus aligned speeds were 51.62479 and 52.03025 m/s. Linear wind gain was 0.182838 versus 0.129251. Checked braking, fast closing, both road directions, offset, opposing headings, AI parity and cleanup. Corrected a type error during development and aligned the fixture with the AI lane. Final import and test logs clean.
- [x] Fixed 60 FPS WireRun --races and --teams passed all three routes, rewards and territory checks. SoundRun --touch passed. Real-time `CONVOY_LAUNCH=1 bash tests/convoy.sh` returned [13207, 13944, 13199] ms on all three processes. Final `CONVOY_LAUNCH=pair bash tests/convoy.sh` on loopback agreed on [13191, 13196] ms including the spectator, followed by a three-driver rematch.
- [x] Both preset packs included StreetRace and DriveAudio, excluded DraftRun and booted 90 frames under Linux Godot with simulated touch for Android.
- [ ] Native exports retried. Missing Windows x64 and Android Godot 4.8 templates, invalid Android Java SDK setup, missing platform-tools and no configured debug keystore. No EXE or APK produced. Actual sound, HUD readability, physical Wi-Fi, PC performance and 4 GB Android frame pacing remain unverified.

## 2026-12-28 • Reduced effects for pursuits and nitro • Nova

Started at upgrade/jan03 ced3b8a, tree 503e32e. Kept CrewOps.gd.uid untracked. Baseline DraftRun at 30 FPS with touch and a host plus two clients in pair mode passed. No downloads, new assets or services.

- [x] Pause → Reduced effects on desktop and touch saves locally, default Off. Steady patrol lenses and map color, no flashing patrol lights or helicopter beacon, no nitro flame or automatic boost and air camera widening or tilt. Keeps manual look, sirens, warnings and the saved boost zoom choice. See release/PLAY.txt. Other flashes may remain.
- [x] Godot 4.8.stable.official.6b1d9928d Linux headless. Fixed a camera type inference error during development. Final import clean. Ran `godot --headless --fixed-fps 60 --script tests/ComfortRun.gd` with and without `-- --touch` and repeated at 30. All four passed. Exercised invalid preference fallback, real menu input, layout bounds, scene reload and toggling off mid-pursuit. Over 60 physics samples the map stayed one color and both roof lenses held 1.0 with zero active strobe lamps. Simulated simultaneous boost and air support held 65° FOV versus 83° restored.
- [x] Fixed 60 FPS PoliceRun, ShiftRun both layouts, TouchRun, LightsRun and RadarRun with simulated touch, and WireRun --races passed. Real-time `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed on loopback. Host and both clients agreed on [13207, 13957, 13199] ms and verified a second grid.
- [x] Windows Desktop and Android packs included DriveSettings, excluded ComfortRun and booted 90 frames on Linux Godot with simulated touch for Android.
- [ ] Both native export attempts failed. Missing Godot 4.8 Windows x64 and Android export templates, invalid Java SDK setup, missing Android platform-tools and no configured debug keystore. No EXE or APK. Rendered light and mirror behavior, device performance on 4 GB Android and PC and physical Wi-Fi remain unverified.

## 2026-12-29 • A2 Launch sector timing and deadline fix • Nova

Verified upgrade/jan03 a71fb7a, tree 578c528. Left the unrelated CrewOps.gd.uid untracked. Godot 4.8.stable.official.6b1d9928d Linux headless. Baseline ComfortRun passed at 30 FPS with touch and 60 on desktop. Baseline pair LAN test agreed on [13191, 13206] ms with a spectator and three-driver rematch.

- [x] Reproduced an incorrect DNF when the car crossed at 29.995 s but the tick ended at 30.010 s. Check interpolated arrival against the inclusive deadline. SectorRun at fixed 60 FPS desktop and 30 with --touch accepted 29.995 and 30.000 s, rejected 30.005 s and preserved the faster best.
- [x] A2 now times four 100 m sectors. Three transverse stripes reuse the lane MultiMesh. The live meter shows the last sector and the results show all four, with signed differences against the previous solo ghost or cumulative times in LAN and first runs. Optional marks travel with the local replay. Old ghosts and malformed marks retain playback without sector comparisons. No new assets, lights, services or network messages. Updated release/PLAY.txt.
- [x] Final import clean. Ran `godot --headless --fixed-fps 60 --script tests/LaunchRun.gd` with and without `-- --touch` and repeated at 30 FPS. All four passed. At 60 desktop the first cumulative times were [5872, 8686, 11062, 13191] ms. Nitro improved individual sectors by [86, 236, 144, 107] ms, matching the 573 ms win. Verified reversed differences after reload, retry, DNF, invalid data, failed write rollback and offline return. RadioRun desktop 60 and ComfortRun touch 30 also passed.
- [x] Real-time `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed on loopback. One host and two clients using keyboard, simulated controller and touch each timed four local sectors, agreed on [13191, 13940, 13199] ms, then checked rematch, withdrawal and host loss. No LAN changes to solo ghosts.
- [x] Both export packs included Launch400 and WireBoard, excluded SectorRun and booted for 90 frames on Linux Godot with simulated touch for Android.
- [ ] Native export attempts failed. Missing Godot 4.8 Windows x64 and Android templates, invalid Java SDK setup, unavailable Android platform-tools and unconfigured debug keystore. No EXE or APK. No downloads or ZIPs. Headless MultiMesh transform readback failed, so that assertion runs only with a display. Verified instance count headless. Check rendered stripes, results layout, real Wi-Fi and performance on PC and 4 GB Android.

## 2026-12-29 • Cross traffic and high-speed braking warnings • Nova

Verified upgrade/jan03 b826749, tree 96a0e9e. Left CrewOps.gd.uid untracked. Baseline SectorRun touch 30, LaunchRun desktop 60 and a host plus two clients in pair mode passed. No downloads, new external assets, save changes or services.

- [x] Reproduced RadarRun returning no warning for a vehicle approaching from 20 m right, 40 m ahead. The old scan dropped every contact outside 12 m laterally. Now it checks whether incoming traffic can reach the player's path within 2.4 s. CROSS L and CROSS R identify the side. Distant threats stay inside the diagram.
- [x] Radar estimates the gap to slower traffic and shows BRAKE using relative speed, a 0.7 s response allowance, brake strength and tyre grip including punctures. Looks up to 350 m ahead in the existing 10 Hz scan. Assumes steady speed and heading. No automated braking, extra physics queries or cameras. BRAKE, CROSS and YIELD trigger an original double beep on Traffic, rearmed after the warning clears. Updated release/PLAY.txt.
- [x] Godot 4.8.stable.official.6b1d9928d Linux headless. Ran `godot --headless --fixed-fps 60 --script tests/RadarRun.gd` and SoundRun with and without `-- --touch`, then repeated at 30 FPS. Eight passes. Both crossing directions warned at 1.793 s. Faster traffic clearing the path gave no warning. Closing at 50 m/s triggered BRAKE at 160.13 m, 3.203 s before projected contact. Checked upgraded brakes and tyres, punctures, oncoming and departing vehicles. A separate player braking run from 60 m/s reached 0.78 m/s with 47.93 m centre separation.
- [x] Verified cue suppression during continuous warnings, rearming and pause. Moved audio measurement outside pause and allowed real-time mixer cleanup in fixed-FPS tests. Captured peak 0.16889 with Traffic up and 0.00000 with Traffic off. Final test logs clean. TouchRun, LightsRun, DraftRun and PadRun passed at 60. WeaveRun, ComfortRun and LaunchRun passed with touch at 30.
- [x] Real-time `CONVOY_LAUNCH=1 bash tests/convoy.sh` passed on loopback. Host and two clients agreed on [13182, 13930, 13182] ms and checked rematch, withdrawal and host loss. Both preset packs included TrafficRadar and DriveAudio, excluded RadarRun and SoundRun and booted 90 frames in Linux Godot with simulated touch for Android.
- [ ] Native exports failed. Godot 4.8 Windows x64 and Android templates missing, invalid Java SDK setup, Android platform-tools unavailable and debug keystore unconfigured. No EXE or APK. Verify HUD legibility, audible balance, real Wi-Fi and frame pacing on PC and 4 GB Android.

## 2026-12-29 • Night Convoy controller setup and rapid taps • Nova

Verified upgrade/jan03 a7d494e, tree 7ea002a. Preserved untracked CrewOps.gd.uid. Baseline RadarRun touch 30, SoundRun desktop 60 and the two-racer spectator LAN test passed. Godot 4.8.stable.official.6b1d9928d on headless Linux. No downloads, services, new assets or changes to LAN packets and saves.

- [x] Reproduced two Host taps before the next idle frame replacing session 1 with session 2. Night Convoy now locks Host and Join immediately. Repeated the two taps at fixed 30 with simulated touch and observed one session. Both multiplayer tests also send two rapid Join taps for client B and require a single session.
- [x] Start then Y opens LAN on desktop and touch layouts. D-pad moves focus, A selects, Y adds a dot, X deletes, RB focuses a valid Join and B returns to pause. The keypad and network code share IPv4 validation. A first trial moved focus but did not activate buttons, so the panel now handles A explicitly. Added controller help and updated release/PLAY.txt.
- [x] Real-time `CONVOY_PAD=1 CONVOY_LAUNCH=1 bash tests/convoy.sh` passed using separate host and two client processes on loopback. Simulated controllers hosted and joined by entering 127.0.0.1 with a correction, client B used touch. All three agreed on [13190, 13957, 13199] ms. Client A selected Radio, drove and retried with controller input. Verified withdrawal, host leaving by controller and return to offline play. `CONVOY_LAUNCH=pair bash tests/convoy.sh` with mouse and touch setup passed with [13207, 13207] ms including spectator agreement and the full rematch.
- [x] PadRun passed at fixed 30 and 60 FPS on desktop and simulated touch, including offline cancel, invalid entry, focus return and mixer isolation. RadioRun desktop 60 and touch 30, ComfortRun desktop 60, TouchRun and solo LaunchRun touch 30 passed. Clean import. Both preset packs included ConvoyPanel and DriveSettings, omitted LaunchRun and ConvoyRun and booted for 90 frames under Linux Godot with simulated touch for Android.
- [ ] Native export retries failed. Missing Godot 4.8 Windows x64 and Android templates, invalid Java SDK setup, missing Android platform-tools and unconfigured debug keystore. No EXE or APK. Physical gamepad, Wi-Fi, screen readability and performance on PC and 4 GB Android remain unverified.

## 2026-12-30 • Night Stakes gate judging and live results • Nova

Started from upgrade/jan03 fd6af96, tree 07cb6cb. Preserved the existing untracked activities/CrewOps.gd.uid. Godot 4.8.stable.official.6b1d9928d on headless Linux. Original code only. No downloads, new assets, services, save format or LAN protocol changes.

- [x] DraftRun reproduced a false loss at the Bridge finish. The first car crossed at x=59.99 m but ended the tick at 60.01 m. Solo and 2v2 now judge the car centre at the interpolated crossing. The crew player's personal time also stops at that crossing.
- [x] The Night Stakes HUD names the first driver through each arch. The result shows each winning elapsed time or an unclaimed gate. Solo still requires a first-place finish. A crew needs two points and the player must finish. Updated release/PLAY.txt.
- [x] DraftRun passed at fixed 60 desktop and 30 simulated touch. Swapping the cars reversed the 1.9 ms photo finish, winning time 27.006 s. In a controlled 2v2 race the rival cut in too late, Zuri cleared the opposite edge, and the gate order was Zuri, rival wing, Zuri at 10.006, 19.000 and 26.000 s. The 2–1 win waited for the player at 28 s.
- [x] WireRun at fixed 60 passed --races, --teams, --turf and --crew. Checked score resets and times across all three routes, including southbound. The Bridge team run logged 11969, 19012 and 25191 ms. RadioRun desktop 60 and PadRun, solo LaunchRun and WeaveRun touch 30 passed.
- [x] Real-time loopback with a host and two clients passed both runs. CONVOY_LAUNCH=pair bash tests/convoy.sh agreed on [13207, 13206] ms including spectator and rematch. CONVOY_PAD=1 CONVOY_LAUNCH=1 bash tests/convoy.sh agreed on [13206, 13199, 13957] ms including controller setup, withdrawal and host loss.
- [x] Clean import. Windows Desktop and Android preset packs both booted 90 frames and passed the edge tests at fixed 30 with simulated touch under Linux Godot. For packed tests, combined DistrictRun and DraftRun into one external script with the base initializer renamed because the packs omit test scripts and external inheritance failed. The Windows preset pack also passed DistrictRun --playtest and --night. Private sibling pack for the existing Godot 4.8 Fresh Standalone executable, 532168 bytes, SHA-256 508b3c2806a154685bd92687bcd2f9c7db10c9903f9c90b32a91d1a69d6d9bc9.
- [ ] Both native export attempts failed. Missing Windows x64 and Android Godot 4.8 templates, invalid Java SDK setup, missing Android platform-tools and unconfigured debug keystore. No new EXE or APK. Verify native launches, gate label readability, input and frame pacing on PC and 4 GB Android, plus real Wi-Fi.

## 2026-12-30 • Night Stakes on gamepad and touch wager safety • Nova

Verified upgrade/jan03 fe3c19b, tree f97af89. Left the unrelated untracked activities/CrewOps.gd.uid untouched. Godot 4.8.stable.official.6b1d9928d, headless Linux. Original code, existing assets, no downloads, services, save schema or LAN protocol changes.

- [x] Reproduced a double tap on touch crew confirmation starting job 10. Split Select from Start Race, refreshed stale hit targets and replaced ineffective race Retry controls. Also reproduced a tap changing the wager after Start Race but before physics. Pending entry now locks the selection. TouchRun at fixed 30 and 60 on simulated touch kept KSh 200 after two taps, charged the selected KSh 100 once despite a late Stake tap, and checked two-step forfeit and board return.
- [x] D-pad left opens Night Stakes at Junction Garage. Added rival, car, stake, roster, front row, start, crew boost, forfeit and result controls. A confirms a driver, RB starts a race. Fixed the board swallowing pause. Updated prompts and release/PLAY.txt.
- [x] RadioRun passed at fixed 60 desktop and 30 simulated touch. Tested insufficient funds, pause, repeated confirmation, crew boost, withdrawal, solo selection, Radio jobs and a full controller-driven Bridge Sprint. Two rapid RB taps charged one KSh 100 stake. With car 3 in the test fleet, split times were 12568, 19767 and 26051 ms. The win returned the stake and awarded KSh 250 for a final balance of KSh 1050. WireRun --teams, --races and --turf plus DraftRun passed at 60. PadRun and TuneRun passed at 30 with simulated touch.
- [x] Real-time loopback, one host and two separate clients. CONVOY_LAUNCH=pair bash tests/convoy.sh agreed on [13196, 13202] ms with spectator and full rematch. CONVOY_PAD=1 CONVOY_LAUNCH=1 bash tests/convoy.sh agreed on [13176, 13187, 13948] ms, checking withdrawal, host loss and offline return.
- [x] Clean import. Both preset packs booted for 90 frames under Linux Godot. External tests combined each test's base scripts with renamed initializers because tests are excluded from the packs. Windows Desktop pack passed RadioRun at 60 and Android pack passed TouchRun at 30. Private Windows sibling pack updated for the existing Godot 4.8 Fresh Standalone executable, 536344 bytes, SHA-256 6de1ceb81832d228773b3387bfe1b8fb4051185cd2518adf9a03a19fbdeedb20.
- [ ] Native exports failed. Both sets of Godot 4.8 templates are missing. Android also lacks valid Java SDK configuration, platform-tools and a configured debug keystore. No new EXE or APK. Verify native startup, physical gamepads, actual touch layout, Wi-Fi and frame pacing on PC and 4 GB Android.

## 2026-12-30 • A2 Launch live LAN sectors and finish-line judging • Nova

Verified upgrade/jan03 0d21a82, tree 753f52e. Preserved the unrelated untracked activities/CrewOps.gd.uid. Godot 4.8.stable.official.6b1d9928d, headless Linux. Original code only. No downloads, new assets, external services or changes to saves.

- [x] Reproduced a false DNF on a controlled 29.995 s finish as the car drifted over the lane edge after crossing. The game now checks lateral position at the same instant as the finish time. SectorRun fixed 30 simulated touch and 60 desktop accepted 29.995 and 30.000 s and rejected an earlier lane departure and a late finish.
- [x] Live and final sector comparisons show the fastest reporting rival lane for each 100 m and the signed time difference. Spectators see cumulative times at the latest stripe until a driver finishes. Three optional reliable reports per client use existing 36-byte control packets. Host snapshots hold up to nine split times. Pose packets, solo ghosts and finish ranking are unchanged. Updated release/PLAY.txt.
- [x] SectorRun checked stale, duplicate, skipped, backwards and early reports, spectator submissions, withdrawal, invalid snapshots and heat resets. Solo LaunchRun passed at fixed 30 touch and 60 desktop with replay, save rollback and retry checks. DraftRun 60, TouchRun and WeaveRun 30 passed.
- [x] Real-time loopback with CONVOY_PAD=1 bash tests/convoy.sh and CONVOY_LAUNCH set to 1, pair and duo. Host and two clients agreed on all nine splits and finishes [13191, 13215, 13957] ms. The host gained 27 ms versus L2 in sector one and lost 7 ms versus L2 in sector two. The spectator test saw the 200 m board and agreed on [13173, 13191] ms before a three-driver rematch. Host plus one client agreed on [13192, 13199] ms. Checked controller and touch setup, withdrawal, host loss and offline return.
- [x] Clean import. Both preset packs booted 90 frames and passed SectorRun with external test scripts under Linux Godot. For a packed loopback race the host and client A loaded the Windows Desktop pack and touch client B loaded the Android pack. All three agreed on every split and finishes [13207, 13199, 13941] ms. The external harness combined base scripts with renamed initializers since packs exclude tests. Updated the private sibling pack for the existing Godot 4.8 Fresh Standalone executable, 539432 bytes, SHA-256 54dd65323d34610b68660172768970cf202bc91c034ecfcdbf641a19b3ab4d24.
- [ ] Native exports failed. Windows x64 and Android 4.8 templates missing. Android also reported invalid Java SDK configuration, missing platform-tools and no configured debug keystore. No new EXE or APK. Verify native startup, visual and input timing, physical Wi-Fi with latency and loss, PC and 4 GB Android frame pacing. LAN times remain self-reported for friendly races.

## 2026-12-30 • One-thumb touch driving and More menu input fix • Nova

Verified upgrade/jan03 3496fcc, tree 6c654a4. Preserved the untracked activities/CrewOps.gd.uid. Godot 4.8.stable.official.6b1d9928d, headless Linux. Original code and existing assets. No downloads, external services, campaign format or LAN protocol changes.

- [x] Reproduced More releasing steering and gas while driving. TouchRun at fixed 30 saw no held fingers and pedal 0.0. Changing only the extra buttons kept both touches and pedal 1.0 through More and Less.
- [x] Pause on touch and switch Stick from Steer Only to One Thumb. A square stick combines steering with proportional acceleration and braking. A neutral band allows coasting and the readout shows stick input. Existing buttons still work. Stored the opt-in choice alongside graphics quality and updated release/PLAY.txt.
- [x] TouchRun passed at fixed 30 and 60, including reload, walking, readout clearance, half throttle at 60% travel, diagonal full throttle, coasting, brake priority against nitro, focus loss, pause and restoring Steer Only. PadRun passed desktop 60 and simulated touch 30. ShiftRun, ComfortRun, RadioRun, WeaveRun and TuneRun passed touch 30. Solo LaunchRun passed desktop 60 and CONVOY_STICK=1 touch 30 with 13.191 s, then 12.619 s with nitro, ghost reload and failed save rollback.
- [x] Real-time CONVOY_STICK=1 CONVOY_PAD=1 CONVOY_LAUNCH=1 bash tests/convoy.sh passed. One host and two loopback clients agreed on [13206, 13199, 13957] ms with client B driving by touch stick. The spectator run with CONVOY_LAUNCH=pair agreed on [13196, 13212] ms and checked a full rematch.
- [x] Clean import. Both packs booted 90 frames. Under Linux Godot, the Windows Desktop pack passed DistrictRun --playtest and --night. The Android pack passed TouchRun. One host and client A using Windows data and client B using Android data with simulated one-thumb input agreed on all splits and [13173, 13939, 13198] ms. External test scripts combined base classes with renamed initializers because packs exclude tests. Updated the private Windows sibling pack for the existing Godot 4.8 Fresh Standalone executable, 541864 bytes, SHA-256 aa312b7706db4297e00226da8195639a86ae800efdabcc0a2a17a1a080ca18fe.
- [ ] Native exports failed. Missing Godot 4.8 Windows x64 and Android templates. Android also reports invalid Java SDK configuration, missing platform-tools and no debug keystore. No new EXE or APK. Check thumb reach and visibility on real screens, Wi-Fi, native startup and performance on PC and 4 GB Android.

## 2026-12-31 • Night Stakes workshop and race entry • Nova

Started at upgrade/jan03 40f3f2e, tree 77ff295. Left the existing untracked activities/CrewOps.gd.uid untouched. Original code and existing assets. No change to save format or network protocol. Godot 4.8.stable.official.6b1d9928d on headless Linux. Fixed frame rates below are simulation settings.

- [x] Reproduced the wrong-car preview in TuneRun at 60 desktop and 30 simulated touch. Race ride 3 opened showroom 0. Tune now targets the selected Violet GT from both Night Stakes and Crew, keeping street car 0 parked. The same car supplies the preview, wear-adjusted limiter, price and saved parts. The solo board shows the fitted setup. The board warns when cash falls below the selected stake.
- [x] TuneRun passed at both rates. Checked refusal on loan, rollback on failed save, KSh 900 retry for Stage 1 and Fast refill, free refit, retained wager, rejected unaffordable entry, free race launch at 81 m/s limiter with Touring, return to car 0 and save reload. Touch has eight named part controls. Updated release/PLAY.txt.
- [x] RadioRun passed at 60 desktop and 30 simulated touch using controller events. D-pad right from Night Stakes opens Tune. Up/down wrap rows, left/right preview, A fits and B discards further edits. Verified a single stake and Bridge Sprint win at 26.055 s with KSh 1050. WireRun --showroom, --direction, --races, --teams, --ops and FrontierRun --systems passed at 60. TouchRun passed at 30 and PadRun at 60 desktop.
- [x] Real-time host and two loopback clients agreed on all splits and finishes. CONVOY_STICK=1 CONVOY_PAD=1 CONVOY_LAUNCH=1 bash tests/convoy.sh returned [13207, 13957, 13207] ms. CONVOY_LAUNCH=pair returned [13191, 13207] ms with spectator, rematch and withdrawals.
- [x] Clean import. Both exported packs booted 90 frames. Windows Desktop data passed external RadioRun, DistrictRun --playtest and --night. Android data passed external TuneRun --touch. Packed LAN used Windows data for host and A and Android data for B using one-thumb input. All three reported [13207, 13199, 13957] ms and identical splits. All ran under Linux Godot.
- [x] Private test data SHA-256, Windows Desktop c755d1fd8e5604da2757161d56df03ce8f840fd16630c92c743158203a8c5eef and Android 7b1ca259ef5ad4d55c23a2645cc4583762107e8d3b0b2152ec0c20fe9f32f734. PCK files require a compatible Godot 4.8 runtime.
- [ ] Both native exports failed. Missing Windows x64 and Android 4.8 templates. Android also reports invalid Java SDK setup, missing platform-tools and no configured debug keystore. No EXE or APK produced. Still need native startup, rendered UI, physical controllers and Wi-Fi, and frame time and memory checks on 4 GB Android and PC. No downloads, public release or paid services.

## 2026-12-31 • Watch A2 and shared LAN places • Nova

Started at upgrade/jan03 cc3504c, tree 73b4fc1. Preserved the untracked activities/CrewOps.gd.uid. Godot 4.8.stable.official.6b1d9928d on headless Linux. Original code using existing poses and timing packets. No new assets, network fields, cameras or save changes.

- [x] Reproduced a live ordering error with a controlled 100 m split. The leaderboard listed L2 DNF ahead of L3 still racing. Active lanes without a time now precede retirements. SectorRun checked the corrected order, an 8 ms win, joint first followed by third, one finisher, no finishers and deadline crossings at fixed 60 desktop and 30 simulated touch.
- [x] At Junction Garage, Z, D-pad right or Watch A2 opens live timing during another pair's heat. Return resumes local play. The LAN panel uses the disabled keypad area for estimated distance bars, four cumulative times and places. Racers get final places, winning margins and ties on the finish card. Updated release/PLAY.txt.
- [x] CONVOY_STICK=1 CONVOY_PAD=1 CONVOY_LAUNCH=pair bash tests/convoy.sh passed with a host and two real-time loopback clients. All reported [13191, 13197] ms. The spectator tested keyboard, controller, touch, progress before 100 m, watching through the finish without earnings or entry, then racing in the rematch and withdrawing. With CONVOY_LAUNCH=1 all three agreed on [13199, 13940, 13199] ms, L1 and L3 tied. Also checked disconnect, keypad recovery and host loss.
- [x] Solo LaunchRun passed at fixed 60 desktop and 30 one-thumb touch including ghost replay and save failure. TouchRun and TuneRun passed at 30 touch. RadioRun passed at 60 desktop.
- [x] Clean import. Both packs booted 90 frames under Linux Godot. Windows Desktop data passed DistrictRun --playtest and --night. Android data passed SectorRun --touch. External scripts combined test base classes with renamed overridden methods. Packed loopback used Windows data on host and A and Android data on B. All agreed on all splits, [13183, 13192] ms in the spectator run and [13210, 13995, 13204] ms with three drivers.
- [x] Private WatchA2 data pack SHA-256 values are 75b5ad41df244994628dad47fd7583669f32205e5ce3b5b84eb7ba26ba3196fe for Windows Desktop and 4d30eeb63dd1f12b0fff705cef8a2524591b9ea3d46c7ba6b250b5b3afdfc20e for Android.
- [ ] Both native exports failed. Missing 4.8 Windows x64 and Android templates. Android also reported invalid Java SDK setup, missing platform-tools and no configured debug keystore. No new EXE or APK. Need rendered UI checks, native startup, actual Wi-Fi latency, physical inputs and memory and frame time measurements on 4 GB Android and PC. No downloads, public release or paid services.

## 2026-12-31 • Highway braking guidance • Nova

Fast-forwarded the cloud checkout to upgrade/jan03 eaf21d9 and verified tree 11e3cb2. Preserved the existing untracked activities/CrewOps.gd.uid. Godot 4.8.stable.official.6b1d9928d on headless Linux. Original code and a synthesized falling tone. No changes to saves, vehicle forces or LAN packets.

- [x] Reproduced a late warning with a Stage 3 Violet GT and engine upgrade at 96 m/s. With a 0.7 s reaction and then full braking from the old 420 m prompt, it crossed both boundaries at 90.3 km/h. A comparison using sustained boost from 600 m until the old threshold gave 90.8 km/h at North Turn and 92.0 km/h at city entry.
- [x] The minimap now gives turn direction, target speed and a countdown to braking. It allows 0.7 s plus one nominal map refresh and estimates straight-line deceleration using the same brake, grip and flat tyre calculation as radar. A falling Race cues tone marks braking. Crown Circuit directs the player right onto A2 and skips the city prompt before the finish. Updated release/PLAY.txt.
- [x] RadarRun started at 600 m, held throttle and nitro to the cue, waited 42 physics ticks, then braked. At fixed 60 and 120 desktop the prompts came at 484.4 m and 504.7 m. The car reached 79.8 km/h with 64.0 m left and 49.7 km/h with 67.5 m left. At fixed 30 simulated touch it reached the targets with 60.5 m and 67.5 m left. Checked reversal, approach from either road, setup changes, punctures, one cue per run and no pedal override. Fixed rates are simulation tests.
- [x] FrontierRun --crown passed with 218.13 s, KSh 1500, 40 REP and reload. HandlingRun and PadRun passed at 60 desktop, SoundRun at 60 desktop and 30 touch, ComfortRun and TouchRun at 30 touch.
- [x] Real-time loopback with one host and two clients. CONVOY_STICK=1 CONVOY_PAD=1 CONVOY_LAUNCH=1 bash tests/convoy.sh agreed on every split and [13190, 13183, 13941] ms, including host loss recovery. CONVOY_PAD=1 CONVOY_LAUNCH=pair passed with [13191, 13207] ms, spectator controls and a three-player rematch.
- [x] Clean import. Both preset packs booted 90 frames and passed external RadarRun under Linux Godot. Windows data passed DistrictRun --playtest and --night. The packed Windows host and client A and simulated touch Android client B matched all splits and [13207, 13202, 13940] ms. Private BrakeGuide pack SHA-256 values are 94ddbeea5db302bf8d5e14baab09cd2c492b9da43af70a34f8caa9ae17ce5ea6 for Windows and 96191667c18e2464b2d12db301c352cdef4decc0ee2dbf6fdc6b5dbcf9e8da7e for Android.
- [ ] Both native exports failed. Missing Windows x64 and Android Godot 4.8 templates. Android also reports invalid Java SDK setup, missing platform-tools and no configured debug keystore. No EXE or APK produced. Pending rendered UI, audible cue balance, physical Wi-Fi, native startup, frame times and memory on 4 GB Android and PC. No downloads, public release or paid services.

## 2027-01-01 • Overtaking warnings • Nova

Verified upgrade/jan03 at 96d94c1, tree 265adea. Godot 4.8.stable.official.6b1d9928d, headless Linux. Original code only. No new cameras, raycasts, assets, input overrides, network messages or save fields.

- [x] Before the fix, RadarRun missed two adjacent overtakes from 40 m and 24 m behind. DraftRun showed a visible mirror with no right warning for a Night Stakes rival approaching from 40 m at a relative 20 m/s.
- [x] Mirror and Radar now show seconds until a car enters the blind spot, up to two seconds ahead within 65 m. They keep an occupied side marked until clear. The mirror now includes story drivers and race opponents. Updated release/PLAY.txt.
- [x] RadarRun at fixed 60 desktop and 30 simulated touch showed L 1.5 s and R 1.4 s together while retaining AHEAD at three headings. Tested earliest arrival, occupancy, departing and receding traffic, height separation and previous braking cues. DraftRun at 60 checked the rival countdown, RIGHT ! and clearance, drafting, photo finishes and crew scoring.
- [x] Clean import. HandlingRun, PadRun, DistrictRun --playtest and --night passed at 60 including Last Light reload. ComfortRun and TouchRun passed at 30 with --touch. Fixed rates are simulation checks.
- [x] Real-time loopback host and two clients agreed on all splits. CONVOY_STICK=1 CONVOY_PAD=1 CONVOY_LAUNCH=1 bash tests/convoy.sh returned [13212, 13206, 13957] ms and verified host loss. CONVOY_PAD=1 CONVOY_LAUNCH=pair returned [13207, 13205] ms and checked spectator controls and a full rematch.
- [x] Both private preset packs booted 90 frames and passed external RadarRun. Windows data also passed DraftRun. A Windows data host and client A with simulated touch Android data client B agreed on splits and [13206, 13200, 13940] ms in LaunchRun. All used Linux Godot. Overtake pack SHA-256 for Windows a57522ebeb0c44e5ae0e1a0bbd316324b8194fae1cd74c9fcaa00b3336b05098 and Android 02bcb92435a878061ce92006d3e2fd227351a815d1879ed5e1a5fa5b51e24120.
- [ ] Native debug exports failed. Both 4.8 template sets are absent. Android also reports invalid Java SDK setup, missing platform-tools and no debug keystore configured. No EXE or APK. Pending rendered legibility, native startup, physical Wi-Fi and frame time and memory measurements on 4 GB Android and PC. No tools installed, public release or paid services.

## 2027-01-02 • Night Convoy host update recovery • Nova

Verified upgrade/jan03 a7125b2 and tree 8761116. Left the generated activities/CrewOps.gd.uid out of the change. Godot 4.8.stable.official.6b1d9928d on headless Linux. Original code, unchanged assets, save format and packet format.

- [x] Reproduced premature roster loss in an established session. The 1.5 s rider cleanup erased the host timestamp, so the next timeout check used the join time. With periodic host sends withheld, each client lost both remote scores before the five-second deadline.
- [x] Keep the roster and standings during a brief host delay. Hide stale models and pins, show WAIT on the map and time to timeout in Night Convoy. A2 keeps timing, suspends estimated place and falls back to confirmed remote splits on the spectator board. New positions restore the drivers without interpolating from old locations. Updated release/PLAY.txt.
- [x] After an intermittent movement check failure, ConvoyRun now observes both remote cars throughout the drive and allows for late updates. It still requires at least two metres of travel and rejects the highway teleport.
- [x] Real-time ENet loopback with a host and two clients. CONVOY_GAP=1 bash tests/convoy.sh withheld periodic host sends for about 2.3 s after Ridge 400. Both clients resumed on the original session with the same riders and standings (6128, 8019, 6908 ms). ENet still polled throughout. This simulates gaps in position updates, not full Wi-Fi loss.
- [x] CONVOY_GAP=timeout bash tests/convoy.sh returned the two drivers to offline play at 5019 and 5069 ms and cleared their session state.
- [x] CONVOY_GAP=1 CONVOY_LAUNCH=1 CONVOY_PAD=1 CONVOY_STICK=1 bash tests/convoy.sh interrupted host positions during A2. Both clients saw the waiting message, recovered and finished. All splits and results matched at [13434, 14055, 13411] ms. Checked withdrawal and host departure too.
- [x] Clean import. Both private preset packs booted 90 frames. Windows data passed external DistrictRun --playtest and solo LaunchRun including ghost playback. Android data passed TouchRun and RadarRun at fixed 30 with simulated touch. All packs ran under Linux Godot.
- [x] Packed A2 gap test passed with Windows data on the host and client A and Android data with simulated touch on B. Both clients recovered in the original session. Splits and final times [13209, 13957, 13247] ms matched across the three processes.
- [x] Jan02 pack SHA-256 for Windows 7aef8b00b25d922fcac99015246a1ae31b5b50af8c13812a80d90acd7622f426 and Android 95caf55332f1a77a99f668f7ce62e5353c3acbdc5f901107a0a8a6ab0735785a.
- [ ] Native debug exports failed. Missing Windows x64 and Android 4.8 templates. Android also reported invalid Java SDK setup, absent platform-tools and no configured debug keystore. No EXE or APK. Pending physical Wi-Fi, rendered guidance, native startup and 4 GB Android and PC frame time and memory checks. No tool downloads, paid infrastructure or public release.

## 2027-01-02 • Lift first reverse setting • Nova

Fast-forwarded the cloud checkout from a7125b2 to upgrade/jan03 c7e1b8b, tree 5b1eee6. Kept the unrelated untracked activities/CrewOps.gd.uid. Godot 4.8.stable.official.6b1d9928d, headless Linux. Original code only. No new assets, physics forces, campaign fields or LAN messages.

- [x] From 12 m/s, holding the touch brake for three seconds resulted in −3.095 m/s with the original Hold behavior. Added Pause → Reverse → Lift first to keep braking through rest, with a HUD cue to release and press again. Kept Hold as default and saved the choice in drive.cfg. Updated release/PLAY.txt.
- [x] PadRun passed at fixed 60 and 120 desktop and 30 simulated touch. Lift first held the car within 0.001 m/s of rest with brake lights on. After lifting, 48 ticks of braking gave −1.414 m/s. Also passed manual one-thumb reversal via the neutral band, held controller trigger across pause, default reverse delay, invalid preference fallback, menu bounds and setting reload. The reload fixture resumes the paused tree after the simulated controller disconnect.
- [x] ShiftRun and ComfortRun passed on desktop and simulated touch. TouchRun and RadarRun passed at 30 touch. HandlingRun, SoundRun and DistrictRun --night passed at 60, including Last Light reload.
- [x] Real-time loopback host and two clients. CONVOY_GAP=1 CONVOY_PAD=1 CONVOY_STICK=1 CONVOY_LAUNCH=1 bash tests/convoy.sh matched all splits and [13209, 13228, 13919] ms, including update recovery. CONVOY_LAUNCH=pair CONVOY_PAD=1 matched [13184, 13179] ms including spectating and rematch.
- [x] Clean import. Both private preset packs booted 90 frames and passed external PadRun in Linux Godot. Windows data also passed DistrictRun --playtest. LiftFirst SHA-256 for Windows 6e778e0add60212d659a152d89ec9ccf3c633f8e1dbcaa050a4a48e82aab99ee and Android 4fc764e4cc5f9fab71ae7cbf73faba68cb891e0c04bcd4998d5ce05f8dd6144e.
- [x] Mixed data pack A2 run with Windows host and client A and simulated touch Android client B matched all splits and [13184, 13218, 13955] ms on Linux.
- [ ] Native debug exports failed. Missing Godot 4.8 Windows x64 and Android templates. Android also reported an invalid Java SDK setup, missing platform-tools and no configured debug keystore. No EXE or APK. Pending physical Wi-Fi, native startup, rendered menu and HUD checks, frame time and memory measurements on 4 GB Android and PC. No tool downloads, paid infrastructure or public release.

## 2027-01-02 • Junction Garage on-foot recall • Nova

Godot 4.8.stable.official.6b1d9928d on Linux, headless. Started from 77de94a on upgrade/jan03.

- [x] Reproduced a stranded player at Junction Garage with the car stopped at (60, 0.62, -1700). Holding recovery on foot left the car there and blocked the race menu. In free roam, walk to the garage and hold R, D-pad down or MORE → RECALL for two seconds. The HUD shows progress. The existing car returns to a clear bay and the player remains on foot. Updated release/PLAY.txt.
- [x] Ran tests/PadRun.gd at fixed 30 with --touch, 60 with controller input and 120 with --keyboard. Verified early release, leaving the garage mid-hold, mission and patrol restrictions, both bays blocked, fallback to (59, 0.63, -90) when standing in the first bay, normal recall to (48, 0.63, -85), garage access and re-entry. The slot retained foot mode, the recalled position, cash and 17% wear.
- [x] Clean import and Framework.gd passed with zero failures including seated recovery, transfer stress, missions and challenges. HandlingRun, PoliceRun, ComfortRun and DistrictRun --night passed at 60 including Last Light reload. TouchRun and ShiftRun passed at 30 with simulated touch.
- [x] Real-time loopback host and two clients via CONVOY_GAP=1 CONVOY_PAD=1 CONVOY_STICK=1 CONVOY_LAUNCH=1 bash tests/convoy.sh. Both clients recovered live on the original session. All three matched every split and finish times [13216, 13199, 13942] ms.
- [x] Both Recall preset data packs booted 90 frames and passed external PadRun for recall, blocked bays, cancellation, save and re-entry in Linux Godot. Windows data passed DistrictRun --playtest. Repeated the loopback race using Windows data for host and client A and Android data with simulated touch for B. All splits matched and all three reported [13202, 13190, 13967] ms.
- [x] SHA-256 for NairobiUnderground-Windows-Recall.pck is 6cf76bcba3a1082d70b9f24abf43629623e6eb882de298a9caed130d5e748294 and NairobiUnderground-Android-Recall.pck is 4860b5ba27bd8b996046b0698d974fcc0d937229205345177df20079cd996d0a.
- [ ] Both native debug exports failed due to absent 4.8 export templates. Android also reported invalid Java SDK setup, missing platform-tools and no debug keystore configured. No EXE or APK. Still need native startup, rendered HUD, real Wi-Fi, frame time and memory checks on a 4 GB phone and PC. No new assets, downloads, public release or paid services.
