# Design

**Loop.** Intermission (choose a side) → briefing (orders of the day) → a 7-minute shift → newspaper. All lengths and rewards are in `src/shared/Config/GameConfig.luau`.

**Fairness rules** (enforced by `tests/logic.luau`)
- An honest traveler has no flaw at all; everybody else has at least one the guard can find.
- Smugglers are always nervous. Forged seals always look different from the real one. Wanted people match the poster.
- An arrest needs evidence: a find, the UV lamp, the registry, or a mark on the right field.
- The guard's client never receives the truth, only what the guard could see. It also cannot tell a player from an NPC.

**Consequences come later.** Pay and citations arrive after 5–11 s, incidents after 30–75 s, and both feed the four city meters. If one reaches zero the shift is lost.

**Player travelers** get one of four missions (honest, refugee, smuggler, spy). They pass by papers, by a good lie, or through one of two old drains in the wall, which raises the alarm.

**Interface.** One rule: what you *read* is on paper, what you *press* is dark or colored, and nothing else gets a box.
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
- A new order: `Rules.luau` (when it appears), `Evaluator.luau` (what breaks it), `Locale/En.luau` (its text).
- A new document: `Config/Documents.luau`, `CaseGenerator.luau`, texts.
- A new event: one function and one line in `Systems/Events.luau`.
