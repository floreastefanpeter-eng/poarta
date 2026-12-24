# Poarta

A Roblox game about the last open gate of a fictional city. Guards check papers, question travelers and decide who gets in. Other players are among the travelers, with contraband in their pockets and good lies. Who guards is drawn before every shift: the longer you travel, the better your chance. (On Roblox: **Fool the Guard!**, see [the store page](docs/STORE.md). "Poarta" is the name of the project.)

## Play it now

1. Download `build/Poarta.rbxl` from the latest CI run (Actions → newest run → Artifacts), or build it yourself (below).
2. Open it in Roblox Studio and press **Play** (F5).
3. To test guard against traveler: **Test → Clients and Servers → 2 players → Start**.

Progress is not saved in Studio until the game is published and *Game Settings → Security → Enable Studio Access to API Services* is on.

## Work on it

```bash
rokit install        # Rojo, Lune, StyLua, luau-lsp  (https://github.com/rojo-rbx/rokit)
rojo build -o build/Poarta.rbxl
rojo serve           # live sync with the Rojo plugin in Studio
./tools/check.sh     # format, types, build and all tests, same as CI
```

| Folder | What is in it |
| --- | --- |
| `src/shared` | types, balance numbers (`Config`), texts (`Locale/En.luau`), the network API (`Net.luau`) |
| `src/server/Logic` | pure rules: generating travelers, finding flaws, scoring, story characters |
| `src/server/Systems` | the running game: shifts, booths, player travelers, combat, events, saving |
| `src/client` | interface and effects |
| `tools/mapgen` | the code that builds the map and the vehicles |
| `tools/preview` | draws the map and the screens without Studio |
| `tools/art`, `art` | the icon and the store pictures |
| `tests` | the real server and client, run without Studio in virtual time |

More: [how the map works](docs/MAP.md), [design and balance](docs/DESIGN.md), [name, pictures and sound](docs/STORE.md).
