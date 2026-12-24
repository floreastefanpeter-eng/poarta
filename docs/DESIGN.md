# Design

**Loop.** Intermission (everybody's chance to be a guard) → briefing (the draw, then the orders of the day) → a 7-minute shift → newspaper. All lengths and rewards are in `src/shared/Config/GameConfig.luau`.

**Fairness rules** (enforced by `tests/logic.luau`)
- An honest traveler has no flaw at all; everybody else has at least one the guard can find.
- Smugglers are always nervous. Forged seals always look different from the real one. Wanted people match the poster.
- An arrest needs evidence: a find, the UV lamp, the registry, or a mark on the right field.
- The guard's client never receives the truth, only what the guard could see. It also cannot tell a player from an NPC.

**Consequences come later.** Pay and citations arrive after 5–11 s, incidents after 30–75 s, and both feed the four city meters. If one reaches zero the shift is lost.

**Who guards.** Nobody chooses. Every player holds a weight, saved with the profile: a shift as a traveler adds 2, every delivery 0.5, and a shift at the gate sets it back to 1 (`GameConfig.Roles`). `Logic/Lottery.luau` turns the weights into real probabilities and draws exactly those, so the percentage on the screen is never a lie. A traveler who never joins a line gains nothing. If the last guard leaves, whoever has the best chance steps in and keeps it. A player alone on a server is always the guard.

**Player travelers are smugglers.** Their papers are in order, their pockets are not. At the bus stop they choose what to carry (`Config/Smuggling.luau`): expensive goods are harder to hide and more people talk about them. In line they can still throw something away. Whoever is let in is paid on the spot and stands at the bus stop again a few seconds later, as somebody else, with the same goods packed. There is no free walk through the city: the game is at the gate. Every run in a row pays 10% more, up to 50%. The gate is the only way in: whoever gets around it is put back at the bus stop.

**Tip-offs.** Somebody calls the guard room and names two things about the look of a person (`Logic/Tips.luau`). Smuggling NPCs and a few honest people get reported too, so a tip is never proof and never says "player". Tips go to guards only.

**The body search** needs a reason: a tip that fits, a mark on something, a nervous reading, a hit in the registry or the order of the day. Without one, finding nothing costs a fine and some trust. A searched player goes through the pockets one by one and has to stop the marker in the green (Space, tap or A) to hide each item. More items leave less time for each. The guard sees the same few seconds as with an NPC, and "nothing found" when everything was hidden; letting that person in is not held against the guard. The server checks every press; a slow connection may explain 0.6 seconds, not more.

**People.** Classic block proportions, one block per limb, clean strong colors, and the small things that make clothes read as clothes. `Outfits.luau` turns a look into pieces: seven cuts (hoodie, t-shirt, college jacket, jersey, stripes, open jacket, dungarees), prints, trousers, joggers or shorts, sneakers, hair, hats and faces made of parts, so nothing has to be uploaded. `Appearance.luau` hangs the pieces on an invisible R15 rig, which keeps the hitboxes and animations; passport photos use the same pieces. The mood of a face, the hat and the glasses may differ from the photo, everything else on the head may not. Guards keep their own Roblox head and get a uniform. To look at a line-up without Studio: `lune run tools/preview/cast cast.rbxm`, then `tools/preview/shot.py`.

**Interface.** One rule: what you *read* is on paper, what you *press* is blue or colored with a darker lip at the bottom. White words over the world sit in a small dark pill, because the world is bright.
- At a post there are three things: the person, a row of questions and checks, and the papers with three stamps. A question you press *becomes* its answer, so there is no separate log.
- Tools you do not own are not shown. City meters appear only when they change or are low.
- Amber is the only accent. Green, orange and red belong to the three verdicts.
- Pointing at a name, number or date lights up the same field on the other papers. It never says whether they match.
- Keys: 1–9 ask and check, J K L stamp (never W, a guard who tries to walk must not turn someone away), Tab opens the orders.
- The booth camera aims so that the traveler's face stays above the desk (`WorldFx`, `HEAD_ON_SCREEN`).

**Goal of the shift.** Every guard gets one small goal (`GameConfig.Goals`). Goal and streak move together with the delayed pay, never right after the stamp, because that would give the answer away. What travelers say on their way out is random for the same reason.

**Difficulty** follows the average number of shifts the guards on duty have finished: more orders, smaller typos, more criminals, raids from day 3.

**Returning people.** Six characters come back; what you decided last time changes what they bring. See `src/server/Logic/Characters.luau`.

**Adding things**
- New clothes: a branch in `Outfits.luau`, its name in `Config/World.luau` (`Tops`, `Hats` …) and a text `clue.*`.
- New goods: an entry in `Config/Smuggling.luau`, its consequences in `Config/World.luau` (`Contraband`), and the texts `good.*` and `contraband.*`.
- A new order: `Rules.luau` (when it appears), `Evaluator.luau` (what breaks it), `Locale/En.luau` (its text).
- A new document: `Config/Documents.luau`, `CaseGenerator.luau`, texts.
- A new event: one function and one line in `Systems/Events.luau`.
