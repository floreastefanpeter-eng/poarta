# The store page

## Name

**Fool the Guard!** (working choice; `GameConfig.GameName`)

Checked on 24 December 2026: not among the first Roblox search results, and no game of that name found on Steam. Other free ones: *Get Past the Gate*, *Stamp or Bust*. Not these: *Nothing to Declare* (a Steam game about the same thing), and anything with "border" (a similar game had to rename itself after moderation).

## Description

> One of you guards the gate. Everybody else tries to get past.
>
> 🎒 TRAVELER: fill your pockets with things you really should not have. Learn your papers by heart. Smile. Answer. Get paid.
>
> 🔎 GUARD: check the papers, look at the face, ask the right question. Somebody in this line is lying.
>
> 🎲 Who guards next? The longer you travel, the better your chance.
>
> 👥 Best with friends: they are the ones worth fooling.
>
> Play alone, too: the line never ends, and there is a new daily challenge every day.
>
> PC · Mobile · Tablet · Console

## Pictures (`art/`)

| File | Where |
| --- | --- |
| `icon.png` (1024×1024) | Creator Dashboard → the place → Icon |
| `1_title.jpg` … `4_guard.jpg` (1920×1080) | Thumbnails, in this order |

A new name only needs `python3 tools/art/compose.py <renders> art "NEW NAME!"`. New poses or things:

```bash
rojo build -o build/Poarta.rbxl
lune run tools/art/poster renders
for s in icon gate behind line; do python3 tools/preview/shot.py renders/$s.rbxm renders/$s.json renders; done
python3 tools/art/compose.py renders art
```

The pictures are drawn with the game's own people and map, not captured in Roblox.

## Sound

Music and long sounds are in `src/client/Controllers/Ambience.luau`, short ones in `src/client/Sounds.luau`. The ids come from the free Creator Store catalogs of **APM Music** (`@APMOfficial`) and **Pro Sound Effects** (`@ProSoundEffects`); nothing was uploaded. To change one, copy another asset id from the Creator Store.

| Sound | Asset |
| --- | --- |
| between shifts | Keeping it Carefree (f), 9038380638 |
| shift, calm / tense | Sneaky Schemes Alt5 / Alt1, 9045117678 / 9045117358 |
| tip-off / you are searched | Sneaky Schemes Hit1 / Hit2, 9045118821 / 9045118824 |
| you are through | Acoustic Sunshine Transition 08, 9040232209 |
| hall, birds, night, traffic, rain | 9112821092, 9112742473, 9112764040, 9112772102, 9112853422 |
| stamp, cash, pockets | 9114348888, 9113726379, 9119069142 |
