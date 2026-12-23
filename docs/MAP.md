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
| | `Destination_<id>` | places where buyers wait for whoever came through a drain (`bakery`, `clinic`, `workshop`, `safehouse`, `warehouse`, `powerstation`, `townhall`, `square`, `home`, `terminal`) |
| `Map.Zones` | `City` | being in here without a stamp raises the alarm |

Tags: `Gate` (lets stamped players and NPCs through), `BarrierArm`, `NightLight`, `LitWindow`, `NewsScreen`, `WeightDisplay`, `StatusLamp`, `Beacon`, `Campfire`.

`lune run tests/map` walks every path and reports what is in the way.

**Vehicles** are models in `assets/Vehicles.rbxm`: `Root` is anchored, everything else is welded to it. Parts tagged `Paint` take the color of the car, the label `PlateText` shows the plate, `DriverSeat` marks the driver's head. A better model only needs the same names.
