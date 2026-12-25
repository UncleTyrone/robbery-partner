![Robbery Partner](media/banner.jpg)

# Robbery Partner

A VISE Luau script for GTA VI `1.0.2.1`. Jason or Lucia help with a robbery after the player starts it, pick up loose cash, drugs, and carry bags, stow bags at the vehicle, and match the player's weapon wheel from the trunk.

Vault bomb help runs only when [vault-sticky-bombs](https://github.com/YeokiNoewChi/vault-sticky-bombs) is loaded.

## Behavior

The partner works on one job at a time. Seeing loot is not enough to start store or security work. Loose cash, loose drugs, and loose carry bags are picked up by proximity. The item the player is using stays with the player. Shooting, melee, combat, or a recent hit cancels the partner's current help and leaves defense to the game. A hostile nearby does not stop help. The partner's own AI handles that defense. Help pauses while the player or the partner is in a vehicle, or still entering one, and the HUD says `in a vehicle` until both are back on foot.

| Player action | Partner action |
| --- | --- |
| Loose cash, drugs, or a carry bag is within 8 m | Picks up a different one |
| Starts cash, a register, a case, jewelry, drugs, or a gun case | Does the other store work, including both cash and drugs |
| A van and its cash or drugs are in range | Opens a closed rear door, then takes the cash or drugs |
| Wipes CCTV, clears an alarm, or starts a safe | Does the other cameras, alarms, and safes, plus the store work |
| Stores a bag at the last vehicle | Stows each bag they are carrying |
| Changes the weapon wheel | Walks to the trunk and matches that wheel with weapons already available |
| Is at a vault with vault-sticky-bombs loaded | Helps with the vault work in range, and adds one sticky they already carry after the player spends one |

Store work is the lower tier. CCTV, alarms, and safes are one higher tier. A store start stays in the store tier. A camera, alarm, or safe start opens security and the store. Vault help stays off until the vault mod is detected. A vault door by itself does not enable it.

The partner does not grant weapons or sticky bombs.

## Requirements

- A runner VISE supports, such as VODKA, LarpCity, or CNF-Larp
- [VISE](https://github.com/letilav0/VISE/releases/latest), with `vise-luau` installed
- Game build 1.0.2.1
- `enable_luau_watch = true` in `vise.ini`
- `enable_overlay = true` in `vise.ini` for the HUD and settings window
- vault-sticky-bombs, loaded as `vault_sticky.luau`, for vault help only

## Install

1. Copy `robbery_partner.luau` into VISE's scripts folder. The folder is `scripts_dir` in `vise.ini`, and the default is `scripts`.
2. Set `enable_luau_watch = true`.
3. Set `enable_overlay = true` if the HUD or settings window is wanted.
4. Start the game.

The script is a single file. It does not need `scripts\lib`.

## Controls

| Key | Action |
| --- | --- |
| `F8` | Pause or resume robbery help |
| `F7` | Show or hide the HUD |

Press Insert, open Extensions & Custom Menus, and choose Robbery Partner. The same settings are in the Robbery Partner overlay window on the right side of the screen. They are stored in `vise.storage` and kept across a reload.

The script writes its own lines to `vise.log`. Each line starts with `Robbery Partner:`. A yield line names the check that stopped help. `in a vehicle` means help is paused for a vehicle, and the next status line replaces it after both are on foot.

## Settings

| Key | Default | Description |
| --- | --- | --- |
| `enabled` | `true` | Master switch for robbery help |
| `show_hud` | `true` | Overlay status card |
| `mirror_weapons` | `true` | Match the player's weapon wheel at the trunk |
| `loose_cash` | `true` | Pick up loose cash |
| `loose_drugs` | `true` | Pick up loose drugs |
| `loose_bags` | `true` | Pick up loose carry bags |
| `loot_help` | `true` | Store help, including registers, cases, jewelry, gun cases, and vans |
| `security_help` | `true` | CCTV, alarm, and safe help |
| `stow_help` | `true` | Stow bags after the player stores a bag |
| `vault_help` | `true` | Vault help, still requires vault-sticky-bombs |
| `search_range` | `18` | Catalog search range, in meters |
| `loose_range` | `8` | Loose pickup range, in meters |
| `vault_range` | `12` | Vault search range, in meters |
| `hostile_range` | `12` | Nearby hostile range used in the status log, in meters |
| `stow_range` | `4.5` | Distance to the vehicle for stow and trunk work, in meters |
| `job_timeout` | `12` | Maximum length of one partner job, in seconds |
| `loot_task_mode` | `0` | Robbery loot task mode, `0` to `2` |
| `hud_follow_right` | `true` | Keep the HUD on the top right |
| `hud_x` | right side | HUD left position after the HUD is moved |
| `hud_y` | `24` | HUD top position |

## Development

```powershell
.\tools\build.ps1
```

`tools\build.ps1` validates the script, runs the offline tests, and copies `robbery_partner.luau` to `..\..\builds\robbery-partner`.

## License

MIT. See [LICENSE](LICENSE) and [CREDITS.md](CREDITS.md).
