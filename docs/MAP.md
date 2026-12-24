# The map

`assets/Map.rbxm` and `assets/Vehicles.rbxm` are generated: `lune run tools/mapgen/build`.

**Taking over by hand.** Once you start editing the map in Studio, stop running the generator. Right-click `Workspace.Map` → *Save to File…* and overwrite `assets/Map.rbxm`. The generator would overwrite your work.

You can replace any geometry. The code only needs these markers (invisible parts):

| Where | Marker | Meaning |
| --- | --- | --- |
| `Map.Stations.<Id>` | attribute `Kind` | `Pedestrian` or `Vehicle` |
| | `Operator`, `Camera` | where the guard stands; the guard's view |
| | `Window` | where the traveler is checked |
| | `Spawn`, `Enter1…`, `Queue1…` | the way in and the line |
| | `Approve1…`, `Reject1…`, `Arrest1…` | the three ways out |
| `Map.Points` | `GuardSpawn1…`, `TravelerSpawn1…`, `Cell1…` | spawns |
| | `RunnerPath1…`, `RaiderSpawn1…`, `RaiderGoal1…` | events |
| `Map.Zones` | `City` | travelers without a stamp are sent back from here |

Tags: `Gate` (lets stamped players and NPCs through), `BarrierArm`, `NightLight`, `LitWindow`, `NewsScreen`, `WeightDisplay`, `StatusLamp`, `Beacon`, `Campfire`.

`lune run tests/map` walks every path and reports what is in the way.

**Look.** A toy-like town in morning light. All colors are in `B.C` (`tools/mapgen/lib.luau`); materials listed in `PLAIN` become smooth plastic so the world matches the block people. Booth A is teal, booth B is coral, on the signs, the counters and the ropes. Day light is set in `default.project.json`, night light in `WorldFx` (`NIGHT`).

**Vehicles** are models in `assets/Vehicles.rbxm`: `Root` is anchored, everything else is welded to it. Parts tagged `Paint` take the color of the car, the label `PlateText` shows the plate, `DriverSeat` marks the driver's head. A better model only needs the same names.
