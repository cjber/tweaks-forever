<p align="center"><img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/media/icon-400.png" width="96" alt=""></p>

<h1 align="center">Tweaks Forever</h1>

<p align="center">
Small changes to bags, quests, chat and the interface for WoW Retail and WoW: Forever.<br>
<a href="https://github.com/cjber/tweaks-forever/actions/workflows/ci.yml"><img src="https://github.com/cjber/tweaks-forever/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
<a href="https://github.com/cjber/tweaks-forever/releases/latest"><img src="https://img.shields.io/github/v/release/cjber/tweaks-forever" alt="Latest release"></a>
<a href="https://www.curseforge.com/wow/addons/tweaks-forever"><img src="https://img.shields.io/curseforge/dt/1708506?label=CurseForge%20downloads" alt="CurseForge downloads"></a>
<br><br><a href="https://github.com/sponsors/cjber"><img src="docs/github-sponsors-button.png" alt="Sponsor me on GitHub"></a> <a href="https://ko-fi.com/cjber"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Support me on Ko-fi"></a>
</p>

Use one download for WoW Retail and WoW: Forever. Open **Options > AddOns > Tweaks Forever** or type `/tweaks` to choose what you want.

On Retail, automatic repairs, junk sales and double right-click fishing start off. Guild repairs require enough guild funds and allowance for the whole bill. Automatic sales leave gear, bound items and crafting reagents in your bags. Hold Shift when you open a merchant to skip repairs and sales.

**Only in WoW: Forever** you can train class spells in bulk, see future ranks and pet trainer hints, mark known ranks in Beast Training, check camp benefits, highlight Forever quests, find nearby recipes and add Questie pins and progress tips. Forever also has the dungeon maps and entrance data, custom zone levels, unexplored map overlays, talent reminders, combat error filter, gossip skipping, lure tools and saved weapons for fishing.

[Compare features and see the client sources](docs/retail.md).

When another addon already does one of these jobs, that feature is greyed out and its tooltip names the addon, so the two never fight.

## Known limitations

- In combat and some instances the game hides creature names, buffs and threat from addons, so a rare alert, a campsite buff or the pull warning can stay quiet.
- Campsite buff effects show in English on a game language the addon has no text for yet.
- Moving windows in Edit Mode is switched off while the gamepad UI is on.

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/nameplates.png" width="760" alt="A preview of three Defias nameplates in the Deadmines, the targeted Defias Wizard casting Fireball">
</p>

<p align="center">Nameplates in the Deadmines: your target outlined in white, with its cast bar and your debuffs.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/recipescout.png" width="600" alt="The nearby recipes card naming a vendor's Longjaw Mud Snapper recipe">
</p>

<p align="center">The nearby recipes card: scroll for the next source, click to set a waypoint.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/chat.png" width="768" alt="A chat window with short headers, class colours and levels, an item icon, a folded repeat, a mention and a web link">
</p>

<p align="center">Chat options on: short headers, class colours, an item icon, a folded repeat and a web link.</p>

## Features

These examples cover WoW: Forever. See [the full guide](docs/features.md) and [Retail availability](docs/retail.md).

- **Quests.** Levels on maps, the tracker and dialogs, the best reward marked, **Abandon quests**, and the tracker sorted nearest first.
- **Automation.** Accepts and turns in quests, skips one-option gossip, takes summons and declines duels. Hold Shift to talk normally.
- **Repairs and junk.** Repair gear and sell junk automatically at merchants. Buyback has 12 slots. Further sales can push earlier items off the list.
- **Faster auto loot.** Takes everything at once.
- **Gear groups.** **Ctrl+Right-click** a bag item to group it, then equip the group in one click.
- **Maps.** Zone level ranges, coordinates, unexplored areas in blue, and the client's painted map inside dungeons and raids.
- **Windows and frames.** Move and scale 21 Blizzard windows in Edit Mode, and a portrait only player frame.
- **Nameplates and tooltips.** A taller plate with a cast bar and your target outlined, and tooltips with a thin border and the health bar inside.
- **Range strip.** Shows which attacks reach your target. [HUD Forever](https://github.com/cjber/hud-forever) shows it beside swing bars, and Tweaks' strip steps aside.
- **Show nearby recipes.** A small card names recipes you can learn from a source within 100 yards. It hides while the settings are open. Needs Questie or QuestieDB.
- **Questie extras.** Quest givers, progress and quest items in tooltips and on the minimap.
- **Levelling and alerts.** XP per hour, quest XP on the experience bar, rare alerts and a pull warning.
- **Spellbook and trainers.** Unlearned spells, a pet trainer hint, Train all and known ranks in Beast Training.
- **Aim and cast at the cursor.** Hold a key to aim a ground spell, release to cast.
- **At the Dungeon list.** Group Finder listings whose leader is at the dungeon.
- **Fishing, camps and chat.** Double right-click to cast, see camp benefits and choose chat options.

## Install

Download the zip from [Releases](https://github.com/cjber/tweaks-forever/releases) and extract it into your game's `Interface/AddOns/` folder, so you end up with `AddOns/TweaksForever/TweaksForever.toc`. On Forever, Questie features stay greyed out until Questie (or QuestieDB) is installed.

## Usage

- `/tweaks` opens the settings, also under **Options → AddOns → Tweaks Forever**.
- `/tweaks report` shows a report to copy into a bug report.
- `/tweaks issue` shows a filled-in GitHub issue link.

Faster auto loot starts on in both games. On Forever, repairs, junk sales and double right-click fishing also start on. Translated into German, French, Spanish, Korean, Brazilian Portuguese, Russian and Chinese (machine translated; corrections welcome through the [translation form](https://github.com/cjber/tweaks-forever/issues/new?template=translation.yml)).

## For addon authors

`TweaksForever.API` shares junk marks, zone ranges, the XP rate, the last rare and the best quest reward. On Forever it also shares trainer spells, trainers and dungeon entrances. [docs/api.md](docs/api.md) has the details.

## Works alongside

A feature steps aside while another addon already does its job, such as Leatrix Plus, Questie, Polestar, Plater or ElvUI, and its tooltip names that addon. [docs/features.md](docs/features.md#works-alongside) lists which covers which. It also works with [Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever) and [Adventure Guide Forever](https://www.curseforge.com/wow/addons/adventure-guide-forever).

<!-- forever-family:start -->

## The Forever addons

Each one works on its own, and they work together when you install more than one.

| Addon | What it does | Issues |
|---|---|---|
| [Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever) | Plans journeys on foot, by air, by sea and through portals, with directions in the tracker. | [Issues](https://github.com/cjber/shortest-path-forever/issues) |
| [Adventure Guide Forever](https://www.curseforge.com/wow/addons/adventure-guide-forever) | Suggests quests for your level and routes you from one to the next. | [Issues](https://github.com/cjber/adventure-guide-forever/issues) |
| [SkillUp Forever](https://www.curseforge.com/wow/addons/skillup-forever) | Shows skill-up chances, recipe costs and levelling routes in the Professions window. | [Issues](https://github.com/cjber/skillup-forever/issues) |
| [Legacy Forever](https://www.curseforge.com/wow/addons/legacy-forever) | Shows your unfinished Legacy challenges on the world map and tracks the ones you choose. | [Issues](https://github.com/cjber/legacy-forever/issues) |
| [Tweaks Forever](https://www.curseforge.com/wow/addons/tweaks-forever) | Adds quest automation, rare alerts and merchant options to the game's settings. | [Issues](https://github.com/cjber/tweaks-forever/issues) |
| [Field Guide Forever](https://www.curseforge.com/wow/addons/field-guide-forever) | Keeps a cosmetic journal of the creatures you kill, zone by zone. | [Issues](https://github.com/cjber/field-guide-forever/issues) |
| [Commissions Forever](https://www.curseforge.com/wow/addons/commissions-forever) | Lists your commission turn-ins, the materials in your bags and the next NPC to visit. | [Issues](https://github.com/cjber/commissions-forever/issues) |
| [Macro Assist Forever](https://www.curseforge.com/wow/addons/macro-assist-forever) | Adds a macro window with every macro in one list, a mono editor with live checks, and history. | [Issues](https://github.com/cjber/macro-assist-forever/issues) |

Bug reports, feature requests and pull requests are welcome on each addon's GitHub. Everyone whose report or idea ships is thanked by name on the Thanks page in game, in the store page and in the changelog, unless they ask not to be.

For help, ideas and each day's release notes, join [cjber's Workshop on Discord](https://discord.gg/FpHugGxRJY).

<!-- forever-family:end -->

## Development

```sh
python3 tools/gate.py   # the fast local gate
```

[AGENTS.md](AGENTS.md) covers the rest, including releasing and contributing, and [tools/README.md](tools/README.md) the `Data/` generators. Report security problems privately, as [SECURITY.md](https://github.com/cjber/.github/blob/main/SECURITY.md) describes.

## Support

The addon is free and stays GPL-3.0. You can [sponsor me on GitHub](https://github.com/sponsors/cjber) or [buy me a coffee on Ko-fi](https://ko-fi.com/cjber); nothing is locked behind it.

## Credits

Game data comes from [wago.tools](https://wago.tools), [CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0) and [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Zones_by_level_(original)). Some features were inspired by [Polestar](https://github.com/fitzforge/polestar), [RareScanner](https://www.curseforge.com/wow/addons/rarescanner), [AKForeverLFGRadar](https://www.curseforge.com/wow/addons/akforeverlfgradar), [Stand and AoE](https://www.curseforge.com/wow/addons/stand-and-aoe) and [Forever Loot Sparkles](https://github.com/svengabr/ForeverLootSparkles); no code was copied. Show nearby recipes reads the [SkillUp Forever](https://github.com/cjber/skillup-forever) catalogue and came from an anonymous [peon.gg request](https://peon.gg/requests/73).

<!-- forever-credits:start -->

Thanks to Mouchoir, Sojiro84, rainer81, SirGooie, NightIsolation, Tinter, jixxor, KiraAkashiya, Danescalis, TechnoHunter, t0mj4nk1ns, Taedas, Anonymous and everyone who reported a bug or asked for a feature.

<!-- forever-credits:end -->

## Licence

GPL-3.0-or-later. Every input and its licence: [THIRD_PARTY.md](THIRD_PARTY.md).

Made by Cillian Berragan · [cillian.dev](https://cillian.dev) · [GitHub](https://github.com/cjber)

Built with AI assistance.
