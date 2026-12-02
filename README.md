# Skinning Rotation

A WoW Forever 1.60.1 addon for taking turns skinning and tracking the reference market value of confirmed Skinning loot.

**1.5.1 is a beta candidate.** Actual party/raid, loot-readiness and interface behavior still require in-game testing.

## Features
- Automatic rotation between synchronized, confirmed active skinners.
- Personal evening totals and separate dungeon/raid visits: skins, material value and unpriced quantities. Group rotation resets do not erase this history.
- Optional TSM DBMarket pricing (default) or Auctionator. Values are reference prices for confirmed materials, not wallet gold or realized profit.
- Readable group Skinning cast starts, successful casts, cast/channel bars and manual marks reveal non-addon skinners. Target, mouseover and nameplate aliases are matched to actual group members. Only observed successful casts increment the incomplete cast count; starts, interrupted casts and polling never invent completed skins or value. These players do not enter automatic rotation without addon reports.
- Ready-only local corpse reminders and optional skin icons on visible nameplates. Ordinary loot must be explicitly cleared; unknown/restricted readiness suppresses alerts.
- Resizable main window, minimap button, optional audio and combat hiding.

## Installation
Install from [CurseForge](https://www.curseforge.com/wow/addons/skinning-rotation).
For a manual package, place its `SkinningRotation` folder in `_forever_/Interface/AddOns/`. Preserve SavedVariables when updating. Restart the client for a first install; otherwise use `/reload`.
All automatic participants should use the same current version.

## Options window

Click **Options** in the main window. Settings are saved per character when you click **Save**. **Cancel**, the close button and Escape discard the unsaved draft. Switching tabs keeps the draft.

- **General:** corpse sound, reminders, visible-nameplate skin icons, combat hiding, minimap button and paused participation. Refresh the group or print diagnostics from here.
- **Pricing:** choose TSM or Auctionator and enter a TSM expression such as `dbmarket`. The field accepts up to 64 characters without pipes or control characters; usable addon price data is still required.
- **Rotation:** automatic group or manual two-player mode, a full partner name, and automatic Skinning detection or an explicit profession override.
- **Window:** main-window width/height and optional position reset. Default size is 460 x 340; reset does not delete counters or history.

The **Sessions** window includes a **New evening** button with confirmation; previous dungeon/raid visits remain saved. Existing slash commands remain available, including `/sr options` to reopen Options.

## Commands
| Command | Purpose |
| --- | --- |
| `/sr` | Show the main window |
| `/sr options` | Open graphical settings |
| `/sr sessions` | Show personal evening totals and saved instance visits |
| `/sr evening new` | Start a new evening; preserve previous instance visits |
| `/sr sync` | Refresh group/profession status |
| `/sr skinner NAME` / `/sr unskinner NAME` | Add/remove a local known-skinner mark |
| `/sr price tsm` / `/sr price auctionator` | Choose pricing source |
| `/sr tsm dbmarket` | Choose a TSM price expression |
| `/sr value` | Print material value and unpriced units |
| `/sr alerts on` / `/sr alerts off` | Corpse reminders |
| `/sr glow on` / `/sr glow off` | Nameplate skin icon |
| `/sr hidecombat on` / `/sr hidecombat off` | Hide reminders/icons in combat |
| `/sr sound on` / `/sr sound off` | Reminder sound |
| `/sr manual NAME` / `/sr other` | Two-player manual fallback / mark partner's skin |
| `/sr auto` | Return to automatic rotation |
| `/sr pause` / `/sr resume` | Participation |
| `/sr reset` | Confirm a rotation reset; can reset synchronized group counters |
| `/sr comm` / `/sr corpse` | Communication / readiness diagnostics |

The Sessions button opens the personal ledger. Same-instance loading screens/reloads preserve the visit; leaving and re-entering creates another visit. Up to 200 visits are retained. The evening starts explicitly with `/sr evening new`; the addon does not infer a new evening from midnight. History starts when this version is installed and is not reconstructed from older rotation counters.

## Limitations

Non-addon detection needs readable client evidence. Unknown group professions are not inferred from class, equipment or ordinary loot. Cast bars are checked twice per second for group members not already confirmed; an unavailable, out-of-range or restricted cast may still be missed. Skinning can be confirmed when a cast starts, but a completed-skin count still needs a readable success event. If someone skins nearby without appearing, use Options → General → Print diagnostics and include its Skinner discovery line in a bug report.
**Live group synchronization is unavailable during active chat messaging lockdown, including ongoing Alterac Valley/PvP matches.** The addon respects client restrictions. Local readable events can still be counted; remote totals and turn advice may be stale.

A non-addon player's full profession inventory, missed Skinning casts and loot cannot be inferred. Observed counts are partial; material value requires that player's own reports. Personal history is not a synchronized group instance report.

Corpse popups require a locally readable Skinnable tooltip and `CanLootUnit(guid)` explicitly returning `hasLoot=false`. A false `canLoot` alone is insufficient. Missing, secret or failed queries suppress reminders; remote sightings alone cannot trigger a local popup. This conservative policy may miss corpses in restricted instances. Visible nameplates must exist for their icons to appear.

Autoloot/event timing can prevent reliable material attribution. Unpriced units are shown explicitly. Pricing-addon data must be valid for your realm; TSM's official Forever feed coverage is not verified. Historical quantities are revalued with the selected current source.

The addon does not skin, loot, move or target for you.

## Development
Run the simulated regression suite with Python and an existing trusted Lua library:
- Lua 5.1: set `WOWAGENT_LUA51_DLL` to the shared-library path.
- Lua 5.4: set `WOWAGENT_LUA54_DLL` to the shared-library path.
- Run `python -m unittest discover -s tests -p test_skinning.py`.

Build a local installable archive with `python scripts/build.py`.
See [RELEASING.md](RELEASING.md) for tag-driven CurseForge packaging.

Corpse-marker/history ideas were inspired by [Skinner's Eye](https://www.curseforge.com/wow/addons/skinners-eye). This implementation does not copy its code, assets or drop tables.

## Support and license
Report bugs in this repository's [Issues](https://github.com/Roflivero/Skinning-Rotation/issues).
Include the addon version and relevant diagnostics, with any private information removed.
Copyright 2026 Roflivero. **All Rights Reserved.** See LICENSE.txt.

