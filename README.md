![Robbery Partner: a Vice City sunset behind the mod title](media/banner.jpg)

# Robbery Partner (VISE script)

**Script:** `robbery_partner.luau` (see [Install](#install))

Jason or Lucia already copy stealth and melee. This VISE Luau mod for GTA VI `1.0.2.1` adds robbery work after the player starts it, and it mirrors the weapon the player has drawn.

The partner is `PLAYER::_GET_PARTNER_PED` (`0xDA47D31E9BE29968`). Lucia inventory id `0xC0000002`, Jason `0xC0000003`.

> **Status: early.** Offline checks pass. A live store robbery, jewelry smash, drug pickup, and weapon change still need a look in game.

## What it does

The partner waits until the player starts the robbery, then takes a different item of that kind. The item nearest the player stays with the player. One job runs at a time.

| Player action | Partner does |
|---|---|
| Takes a store cash bundle within 3.5 m | Goes to a different cash bundle |
| Damages or empties a jewelry case, till, or drug bag | Goes to a different item of that kind |
| Draws a weapon | Draws the same weapon, or the closest one they already own |
| Holsters, and nobody is fighting | Holsters |

Defense stays in charge. Shooting, combat, melee, a recent hit, or a hostile near the player or partner cancels this mod's task with `TASK::_CLEAR_SPECIFIC_PED_TASK`.

## What it leaves alone

- Door watch, stealth, driving, and the game's own combat.
- Safes, lockboxes, alarms, CCTV, and cameras.
- Gun-store cases and displays, until a live gun-store robbery shows the player looting those models.
- Jewelry pieces, which are case contents.
- Pawn-shop displays. The catalog has clerk models and map labels, and no pawn prop names.
- Bags. Each protagonist carries two stash bags. No confirmed native reads whether the partner's bags are full, so this version leaves bag passing alone.
- Weapon grants. The partner uses only weapons they already own.

## Requirements

- A runner VISE supports, such as **VODKA**, **LarpCity** or **CNF-Larp**.
- **[VISE](https://github.com/letilav0/VISE/releases/latest)**, with `vise-luau` installed beside the runner.
- Game build 1.0.2.1.
- `enable_luau_watch = true` in `vise.ini`.

## Install

1. Copy `robbery_partner.luau` into VISE's `scripts\` folder, next to your runner. That folder is `scripts_dir` in `vise.ini`, and the default is `scripts`.
2. Set `enable_luau_watch = true` in `vise.ini`.
3. Start the game. Saving the script hot-reloads it.

This folder is the mod project. The script is a single file and does not need `scripts\lib`.

## Loadout

Carry is 2 sidearms, 2 longarms, plus melee, explosives, and equipment.

When the player changes weapon, the script logs the selected hash, the current-weapon attach points in mask `0x60F`, the five known slot-key reads, and the partner's owned weapons in the same group. Slot keys `SLOTID_NONE` `0xA1212100`, `SLOTID_TOOL` `0xC4DE1C03`, `0x7A78C04D`, `0x1D2757A5`, and `0x2AE8F328` are read with `WEAPON::GET_PED_WEAPONTYPE_IN_SLOT`. Their wheel mapping is undocumented. If a slot read matches the selected weapon, that slot is logged. The partner is then given the same weapon, or the fallback, with `WEAPON::SET_CURRENT_PED_WEAPON` at attach point 0.

`SET_CURRENT_PED_WEAPON` last argument: the implementation treats `1` as a special case. `0` and `4` both take the other path. This mod passes `4`, matching the VISE SDK and trainer. The custom-weapon example passes `0`.

A weapon swap waits while either ped is threatened.

## Robbery task

`TASK::_STUFF_ROBBERY_ITEM_FOR_PED` (`0xA7EBF496566D6210`) is `h,i32,u32,i32,i32,h,h,u32,f32,b`. A static read of the `1.0.2.1` handler shows:

- The second argument is a mode. Values above 2 abort the call.
- The handle at argument 6 is resolved as an object. When that handle is set, the three integer arguments are unused by the object lookup.
- The handle at argument 7 is resolved as a ped. A zero handle resolves to none.
- A float below 0 skips the optional task field.

The exe has no second caller that shows which mode the robbery scripts pass. The mod uses mode `0` unless `vise.storage` key `loot_task_mode` is `0`, `1`, or `2`.

These stay uncalled:

- `TASK::_STUFF_ROBBERY_ITEM_FROM_OBJECT` `0xD582B233A47DC5D1`
- `SCRIPT::_SET_PED_ROBBERY_ITEM_TASK` `0x9666E63C9AF239FB`
- `SCRIPT::_GET_NEAREST_ROBBERY_SITE` `0x9CC1940246AC4957`
- `SCRIPT::_GET_ENTITY_ROBBERY_INFO` `0x42781B0042461BAD`

Props are found with `OBJECT::GET_CLOSEST_OBJECT_OF_TYPE` (`v3,f32,u64,b,b->h`).

## Props

Live-confirmed, and active from the first tick:

| Model | Hash |
| --- | --- |
| `prop_am_com_cash_pile_used_02a` | `0x7B6FEE9FCA26241B` |
| `prop_am_com_cash_pile_used_03a` | `0x12607DC663ABA62B` |
| `prop_am_com_cash_pile_used_04a` | `0xA58F01EEDEA115E1` |

Catalog-only until a live robbery of that kind shows the player using them: other cash piles, clips, envelopes, rolls, cassettes, tills, the till scanner, `prop_am_chip_n_pin_01a`, jeweller cases `01f` and `01k`, bagged drugs, `prop_am_weed_bag_01a`, `prop_am_coke_bag_01a`, and `prop_am_coke_bale_01a`.

During play the script logs each catalog model it finds near the player. A catalog hash joins the active set only after the player damages it, empties it, or a cash bundle of that hash leaves beside the player. Safes, lockboxes, alarms, and gun cases are logged and stay with the player.

Plaintext scans of the exe and the archives found no further loot model names. Other jeweller case letters, smashed-glass models, and pawn displays have to come from that live log.

## Checks

```powershell
python "D:\GTA 6\sources\VISE\scripts\vise-manage.py" validate "D:\GTA 6\src\robbery-partner\robbery_partner.luau" --strict --repo "D:\GTA 6\sources\VISE"
python "D:\GTA 6\sources\VISE\scripts\vise-manage.py" test "D:\GTA 6\src\robbery-partner" --repo "D:\GTA 6\sources\VISE"
```

Offline tests cover loot that is visible before the player starts, a cash start that sends the partner to a different bundle, and a threat that cancels loot and the weapon swap.

Live checks, only when wanted: a store robbery, a jewelry smash, a drug pickup, a weapon change, then a fight.

## License and credits

MIT. See [LICENSE](LICENSE) and [CREDITS.md](CREDITS.md). No game files or game code are included.
