<p align="center"><img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/media/icon-400.png" width="96" alt=""></p>

<h1 align="center">Tweaks Forever</h1>

<p align="center">
Small quality-of-life tweaks for WoW: Forever that look like they came with the game.<br>
<a href="https://github.com/cjber/tweaks-forever/actions/workflows/ci.yml"><img src="https://github.com/cjber/tweaks-forever/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
<a href="https://github.com/cjber/tweaks-forever/releases/latest"><img src="https://img.shields.io/github/v/release/cjber/tweaks-forever" alt="Latest release"></a>
<a href="https://www.curseforge.com/wow/addons/tweaks-forever"><img src="https://img.shields.io/curseforge/dt/1708506?label=CurseForge%20downloads" alt="CurseForge downloads"></a>
<br><br><a href="https://github.com/sponsors/cjber"><img src="docs/github-sponsors-button.png" alt="Sponsor me on GitHub"></a> <a href="https://ko-fi.com/cjber"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Support me on Ko-fi"></a>
</p>

Tweaks Forever can accept and turn in quests, standing down while Polestar does. It can warn you on screen about rares near you, and it repairs and sells junk at merchants. Gear groups, maps, nameplates and more sit beside them in the game’s settings.

When another addon already does one of these jobs, that feature is greyed out and its tooltip names the addon, so the two never fight.

## Known limitations

- In combat and in some instances the game hides creature names and buffs from addons. A campsite buff you gain mid-fight is named after the fight, and a rare whose name is hidden gets no alert.
- The warning that you are about to pull your target off the tank stays quiet where the game hides threat from addons.
- Campsite buff effects show in English on a game language the addon has no text for yet, such as Italian.
- Moving windows in Edit Mode is switched off while the gamepad UI is on.

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/nameplates.png" width="760" alt="A preview of three Defias nameplates in the Deadmines, the targeted Defias Wizard casting Fireball">
</p>

<p align="center">A preview of the nameplates in the Deadmines: your target outlined in white, with its cast bar and your debuffs, the other plates darker behind it.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/dungeonmap.png" width="768" alt="The world map inside Blackfathom Deeps, showing the client's painted dungeon floor">
</p>

<p align="center">Inside a dungeon or raid the map opens on its painted sheet, with a button for each floor.</p>

## Features

Every feature has its own setting; [docs/features.md](docs/features.md) has the detail.

- **Quests.** Quest levels on map tooltips, the tracker and quest dialogs, a gold tint on quests added in Forever, a coin on the reward choice that sells for the most, **Abandon quests** with one confirmation, the tracker sorted nearest first with distances, and bindable keys for your nearest quest's item and target.
- **Automation.** Accepts and turns in quests, skips one-option gossip, opens the flight map, accepts summons and group resurrections, releases in battlegrounds, declines duels (friends and guild can be let through), and accepts party invites from friends or declines strangers'. Hold Shift to talk normally. Off until you turn it on, as are invites from a whispered keyword and skipping loot confirmations.
- **Faster auto loot.** Takes everything at once instead of waiting for the loot window.
- **Repairs and junk.** Repairs at any merchant, from guild funds when allowed, and sells grey junk through the game's own Sell All Junk, plus up to 12 marked stacks per visit. Everything stays in buyback. **Alt+Right-click** marks an item with the game's junk coin when *Mark items as junk* is on. Hold Shift as a merchant opens to skip both for that visit.
- **Gear groups.** **Ctrl+Right-click** a bag item to put it in a named, coloured group, then equip the whole group in one click. Items show a coloured strip, border or dots. A fishing pole keeps the weapons it replaced as a **Before fishing** group.
- **Map extras.** Unexplored areas in a blue tint on the world and zone maps (off until you turn it on), each zone's level range coloured like quest levels, and your and the cursor's coordinates.
- **Dungeon maps.** Inside a dungeon or raid the world map shows the client's own painted map, with its area names and boss rooms, a button for the floor and a Back to map button. The maps come with WoW: Forever; no extra addon is needed.
- **Movable windows.** A **Windows** tab in Edit Mode moves and scales 21 Blizzard windows, per layout (not with the gamepad UI).
- **Nameplates.** A taller bar in retail's own frame, name and level above, your target outlined, and cast bars with the spell's icon.
- **Range strip.** See which attacks reach your target, from melee to your longest reach, with a dead zone where a minimum range leaves a gap. The strip sits below visible swing timers. With the timers hidden, it sits near the lower center and moves above the game's cooldown rows if they overlap. Off by default. Turn it on at /tweaks > Interface > Bars and alerts. When the game cannot tell bands apart, the strip lights each one faintly and names none. [HUD Forever](https://github.com/cjber/hud-forever) puts swing bars and this strip in one combat HUD; with it installed, Tweaks' strip steps aside.
- **Portrait only player frame.** Your player frame keeps its portrait, name and level without the health and power bars, their numbers and empty outlines. A vehicle's own bars still show while you drive it. Off by default. Turn it on at /tweaks > Interface > Bars and alerts. It replaces Portrait Only, which turns it on for you.
- **Prevent unit frame overlap.** Moves your target, focus, party and boss frames apart when they overlap, with a gap you choose from 0 to 40 pixels. The player and pet frames stay where the game puts them. Off by default. It replaces Unit Layout Forever, whose settings carry over.
- **Tooltips.** A thin rounded border over charcoal, class-coloured names and a health bar inside. The style is charcoal, retail's navy, or the game's own border.
- **Questie extras.** Needs [Questie](https://www.curseforge.com/wow/addons/questie) or its QuestieDB addon. Quests listed when you point at a minimap giver, your progress in a creature's, quest item's or object's tooltip, items that start a quest marked, and Questie's markers in the game's own quest symbols.
- **Levelling.** The experience bar's tooltip adds your XP per hour, the time to level at that pace and about how many kills or quests that is. Turn on **Quest XP on the experience bar** (off by default) to shade the bar with the XP your quest log is worth, the ready hand-ins first, and the tooltip then adds the level they reach. Rare alerts (off by default) name nearby rares at the top of the screen; press a bound key to set a waypoint to the last one. In a group, a pull warning at the top of the screen says when your threat passes the tank's. A soft glow on the talents button reminds you while talent or pet training points are unspent.
- **Camps.** Camp tooltips say what sitting nearby gives you, and each benefit you gain is named on screen.
- **Spellbook and bags.** Each spellbook tab ends with the spells you have not learned yet, and the Pet tab does the same for the abilities your pet's family can learn. With Combine Bags on, the reagent bag joins the combined bag.
- **Train all.** A button beside the class trainer's Train button buys every spell you can afford. Off until you turn it on.
- **Pet trainer hint.** At a pet trainer, names the abilities you know that your pet hasn't learned, with a button that opens Beast Training. It says when the trainer's filter hides the ranks you already know.
- **Aim and cast at the cursor.** Hold one key to aim a ground-targeted spell (Blizzard, Flamestrike, Rain of Fire, Hurricane, Volley or Flare) with the camera, then release it to cast there. Off by default; set the key with **Set key**. It uses camera view 5. It replaces Ground AoE Forever, whose spell and key carry over.
- **Show nearby recipes.** Within 100 yards of a trainer, vendor or creature that teaches, sells or drops a recipe you can still learn, a small card names it. Scroll for more and click to set a waypoint. Off by default; needs Questie or QuestieDB. It replaces Recipe Scout Forever.
- **Known ranks in Beast Training.** Ranks your pet already knows, or has replaced with a higher rank, are dimmed and marked as known instead of looking learnable.
- **At the Dungeon list.** Beside the Group Finder's Browse tab, the listings whose leader is already at the dungeon or in its zone, with Invite and Whisper buttons. Turn off **Include the dungeon's zone** to keep only players inside. It replaces At the Dungeon Forever, whose settings carry over.
- **Fishing.** Double right-click to cast, apply the best lure you have, and a warning when you have none.
- **Chat.** Optional chat fixes, all off until you turn them on: short channel names, class colours with levels when the game knows them, item icons in links, repeated lines folded into a grey count, a marker when someone mentions you, clickable web links that open a copy box, whisper tabs with an unread count and a line saying when you last grouped with the player, a card on hover with what the game knows about them, a bag item picker when you type [ and a few letters (Enter puts the link in and sends the line; a click puts it in so you can keep typing), and the last 200 lines after a reload. Nothing is sent to other players beyond the line you send. The Chat page also opens the game's own Chat Timestamps setting.
- **Quest item sparkles.** The game's own sparkles on lootable quest objects, as in [Forever Loot Sparkles](https://github.com/svengabr/ForeverLootSparkles). Off by default. Outlines are off while it's on and come back after; removing sparkles needs a game restart.
- **Small things.** Quiet repeated macro errors and one line in chat after an update are on. Hide macro names, maximum camera zoom, no screen glow and hiding the Professions window's crafting bar are off until you turn them on.

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/chat.png" width="768" alt="A chat window with short headers, class colours and levels, an item icon, a folded repeat, a mention and a web link">
</p>

<p align="center">Chat options on: short headers, class colours and levels, an item icon, a folded repeat, a mention, a web link and the lines that survived a reload.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/tooltips.png" width="394" alt="An enemy's and a shaman's tooltip with health bars">
</p>

<p align="center">Unit tooltips with the health bar inside, in the retail game's own bar and frame.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/editmode.png" width="100%" alt="Edit Mode's Windows tab and the Character window's Scale slider">
</p>

<p align="center">Move and scale Blizzard windows from a tab in Edit Mode.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/rangestrip.png" width="100%" alt="The range strip in each band, below the swing timers">
</p>

<p align="center">The range strip under the swing timers: melee, dead zone, auto shot and too far.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/rangestrip-classes.png" width="100%" alt="The range strip for each class, below its Main Hand swing timer">
</p>

<p align="center">Every class gets its own strip, from melee out to its longest reach.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/portraitonly.png" width="528" alt="The player frame with Portrait only on, beside the stock frame">
</p>

<p align="center">Portrait only on the left: portrait, name and level, with no bars. The stock frame is on the right.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/atthedungeon.png" width="768" alt="The Group Finder's Browse tab with the At the Dungeon list beside it, showing Deadmines listings whose leaders are in Westfall">
</p>

<p align="center">The At the Dungeon list beside a Deadmines search: 30 of 47 listings have their leader at the dungeon or in Westfall.</p>

<p align="center">
<img src="https://raw.githubusercontent.com/cjber/tweaks-forever/main/docs/screenshots/recipescout.png" width="600" alt="The nearby recipes card naming a vendor's Longjaw Mud Snapper recipe">
</p>

<p align="center">A preview of the nearby recipes card: Tharynn Bouden sells a recipe you can learn, scroll for the next source and click to set a waypoint.</p>

## Install

Download the zip from [Releases](https://github.com/cjber/tweaks-forever/releases) and extract it into the WoW: Forever client's `Interface/AddOns/` folder (`_forever_` on the live client, `_classic_beta_` on the beta), so you end up with `AddOns/TweaksForever/TweaksForever.toc`. Questie features are greyed out until Questie (or QuestieDB) is installed.

## Usage

- `/tweaks` or `/tweaksforever` opens the settings, also under **Options → AddOns → Tweaks Forever** or from the addon compartment on the minimap.
- `/tweaks report` shows a report to copy into a bug report: versions, what you changed, what stands down for another addon, and any errors Tweaks caught.
- `/tweaks issue` shows a filled-in GitHub issue link, selected for copying, to report a bug or request a feature.
- `/tweaks dungeon` shows who is at the dungeon from your last Group Finder search.
- `/rl` reloads the interface.

Repairs, selling junk and faster auto loot start on; everything else that acts for you starts off.

Translated into German, French, Spanish, Korean, Brazilian Portuguese, Russian and Chinese (machine translated; corrections welcome through the [translation form](https://github.com/cjber/tweaks-forever/issues/new?template=translation.yml)).

## For addon authors

`TweaksForever.API` (`version = 3`, minor 2) gives the class trainer spells you can learn, your class's trainers and where they stand, each dungeon's own entrance, junk marks, zone ranges, the XP rate, the last rare, unexplored areas and the best quest reward, and tells other addons when those change. [docs/api.md](docs/api.md) has the details.

## Works alongside

A feature steps aside while Natter Forever by cjber, HUD Forever, Leatrix Plus, Leatrix Maps, Mapster, OpenMap, Questie, Legacy Forever, Polestar, Naowh Forever, BlizzMove, Peddler, FishingBuddy, Forever Loot Sparkles, a nameplate or tooltip addon such as Plater or ElvUI, or a similar addon already does its job. [docs/features.md](docs/features.md#works-alongside) lists which addon covers which feature. It also works with [Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever) for journeys and waypoints. [Adventure Guide Forever](https://www.curseforge.com/wow/addons/adventure-guide-forever) uses Tweaks' class trainer locations for its spell reminders, and the Windows option moves its guide window.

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

Adventure Guide Forever uses Tweaks' class trainer locations for its spell reminders. Tweaks' unexplored tint steps
aside for Legacy Forever.

## Development

```sh
tools/typecheck.sh                              # LuaLS 3.19.1 + multi-value lint
luacheck . && stylua --check .                  # lint and format
for spec in tests/*_spec.lua; do luajit "$spec" || exit 1; done
python3 tools/screenshots.py                    # regenerate docs/screenshots from the game's own art
```

[tools/README.md](tools/README.md) covers the `Data/` generators and [AGENTS.md](AGENTS.md) the rest, including releasing and contributing. Report security problems privately, as [SECURITY.md](https://github.com/cjber/.github/blob/main/SECURITY.md) describes.

## Support

The addon is free and stays GPL-3.0. If it saves you time, you can [sponsor me on GitHub](https://github.com/sponsors/cjber), which takes no fees, or [buy me a coffee on Ko-fi](https://ko-fi.com/cjber); nothing is locked behind it and there is no paid version.

## Credits

Game data comes from [wago.tools](https://wago.tools), [CMaNGOS classic-db](https://github.com/cmangos/classic-db) (GPL-3.0) and [Warcraft Wiki](https://warcraft.wiki.gg/wiki/Zones_by_level_(original)). Quest sparkles use the same settings as [Forever Loot Sparkles](https://github.com/svengabr/ForeverLootSparkles) by Ashtar Senior. Some features were inspired by [Polestar](https://github.com/fitzforge/polestar) by Fitz, such as rare alerts, the rare waypoint by [RareScanner](https://www.curseforge.com/wow/addons/rarescanner), the At the Dungeon list by [AKForeverLFGRadar](https://www.curseforge.com/wow/addons/akforeverlfgradar) by Purrdee, and Aim and cast at the cursor by [Stand and AoE](https://www.curseforge.com/wow/addons/stand-and-aoe); no code was copied. Show nearby recipes reads the [SkillUp Forever](https://github.com/cjber/skillup-forever) catalogue and came from an anonymous [peon.gg request](https://peon.gg/requests/73). Fitz is welcome to use our code.

<!-- forever-credits:start -->

Thanks to Mouchoir, Sojiro84, SirGooie, NightIsolation, Tinter, jixxor, KiraAkashiya, Danescalis, TechnoHunter, t0mj4nk1ns, Taedas, Anonymous and everyone who reported a bug or asked for a feature.

<!-- forever-credits:end -->

## Licence

GPL-3.0-or-later. Every input and its licence: [THIRD_PARTY.md](THIRD_PARTY.md).

Made by Cillian Berragan · [cillian.dev](https://cillian.dev) · [GitHub](https://github.com/cjber) · [Twitter](https://twitter.com/cjberragan)

Built with AI assistance.
