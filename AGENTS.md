# AGENTS.md

Tweaks Forever adds settings to WoW Retail (Interface 120107) and WoW: Forever (16001) from one TOC and one CurseForge project. It needs ForeverCore (declared in `## OptionalDeps` so it can load and explain a missing core; the
release pinned in `tools/forever-core.txt` ships in the zip). ForeverCore owns the shared tracker column, error journal,
report window and settings chrome. `Core/Require.lua` stops the addon with one on-screen line when the loaded core lacks
a member this addon calls (`APIKit.Hub`, `APIKit.NotReady`), never by version. Players install the zip the BigWigs
packager builds on a `v*` tag.

Use [AllowLoadGameType standard] for Retail and [AllowLoadGameType camelot] for Forever. Both match mainline.
Only Core/Retail.lua sets ns.isRetail. The pinned core has no flavor field. Keep class and pet trainer tools,
spell ranks, Beast Training, camps, Forever quest highlights, Questie extras, nearby recipes, dungeon art and
entrances, zone ranges, unexplored overlays, talent reminders, quiet combat errors, gossip skipping, lures
and weapon swaps on Forever only. See docs/retail.md for each decision.

## Commands

```sh
python3 tools/doctor.py             # first on a new machine: every tool pin, with a fix for each problem
python3 tools/gate.py               # the fast local gate: format, lint, typecheck, specs, generated data, changelog, rules
python3 tools/gate.py --changed     # only the steps the diff against origin/main reaches
```

`gate.py` loads ForeverCore from `$FOREVER_CORE`, else `../forever-core`: set it in a worktree. CI runs the same checks
plus the simulator (`tools/forever_sim`), the package build, actionlint, zizmor and gitleaks. After a data change,
the matching `tools/gen_*.py` regenerates a `Data/*` file; after a text change, `python3 -m tools.phrases --write`.
A change's player-facing notes go in `changes/<issue>.md`; only the release commit edits `CHANGELOG.md`
(`python3 tools/changelog.py release X.Y.Z`). Release: `.agents/skills/release/SKILL.md`.

## Layout

- `Core/Core.lua` has `ns.Feature`/`ns.On`/`ns.Init`; every feature file registers through it, naming its settings
  page and heading (`UI/Settings.lua` lists them in order). A new file goes in `TweaksForever.toc` or never runs (Lua 5.1, no `require`).
- `Bags/`, `Quests/`, `Map/`, `Features/`, `Chat/`: feature modules by the part of the game they change. `UI/`:
  settings, tooltips, nameplates, `UI/Art.lua`. `Integrations/QuestieSource.lua` is the one place QuestieDB is opened.
- `Data/`: lookup tables for what neither QuestieDB nor AtlasLoot holds; a generated one names its generator and
  sources in its header. `Locales/enUS.lua` is keyed by the English text.
- Also ships `LibAHTab`. `tools/forever_tools/` and `tools/forever_sim/` are vendored: never edit them here.

## Rules

- On a map, draw only through `Map/MapDraw.lua`: frames of our own, made with no parent and then set on the canvas.
  Never `AddDataProvider`, `AcquirePin`, `AddOverlayFrame` or a `MapCanvasPinMixin`: the gamepad interface walks the
  map's providers from secure code (#168). `tests/map_canvas_spec.lua` enforces it.
- Tracker sections follow WFA-5. Test event ordering and reuse.
- Player-visible text goes through `L["whole sentence"]`, or a Blizzard GlobalString that says exactly the same;
  `ns.Feature`/`ns.ClickMode` text stays plain English.
- A feature another loaded addon already provides is greyed out with that addon named, never run alongside it. Faster auto loot starts on in both games. Repairs and junk sales start on only in Forever.
  Retail guild repairs must cover the full cost. Read private values through ns.Readable or ns.ReadableArgs.
- Never touch Blizzard's Lua state (WFA-38): no `hooksecurefunc(object, ...)`, replaced method or field written on a
  Blizzard table; to restyle a Blizzard element, draw our own frame on top and set theirs to alpha 0.
- Never stretch art: draw icons and atlases at native aspect through `UI/Art.lua` (`Art.Fit`, `Art.Markup`);
  `tools/lint_art.py` refuses a raw `SetAtlas`/`SetTexture` elsewhere unless its line says `-- art-ok: reason`.
- New host globals go in `.luacheckrc`, with real types in `types/Forever.lua` where upstream lacks them. Never add a
  LuaLS globals allowlist.
- Specs are an offline harness with stubbed client APIs. Frames, menus, tooltips and the tracker are checked by hand in
  game; the PR lists what was checked.

## Core flows

The flows players rely on; WFA-41 says how a change to one ships.

- Opening a merchant repairs your gear and sells your marked junk, and Shift held skips both: `tests/sim/merchant_scenario.lua`
- Talking to a quest giver accepts the quest and hands in a finished one, leaving a choice of rewards to you: `tests/sim/automation_scenario.lua`
- Ctrl+Right-click a bag item to put it in a gear group, then equip the whole group: `tests/sim/gear_groups_scenario.lua`
- The reward that sells for the most gets a gold coin on a quest's reward choice: `tests/sim/noisy_merchant_scenario.lua`
- The Tweaks settings pages open and scroll with the gamepad interface on: `tests/sim/gamepad_settings_scenario.lua`
- At a pet trainer, the abilities your pet has not learned are named with a Beast Training button: `tests/sim/pet_trainer_scenario.lua`
- Beside the Group Finder's Browse tab, the listings whose leader is at the dungeon, with Invite and Whisper: `tests/sim/at_the_dungeon_scenario.lua`
- Hold the Aim and cast key to aim a ground spell with the camera, and release it to cast at the cursor: `tests/sim/ground_aoe_scenario.lua`

For Retail use FOREVER_SIM_FLAVOR=retail and run the merchant, automation and reward walks in
tests/sim/retail_*_scenario.lua. The gear group, gamepad settings, dungeon list and aim walks exercise both
clients. Pet training is Forever only. Check Retail calls against the same simulator build with
python3 tools/check_retail_client.py. CI fetches both builds.

## Waivers

Owner-approved exceptions to `wow-forever-addon`:

- WFA-2: Reveal unexplored areas and Hide macro names are off by default (spoiler; changes players' own bars).
- WFA-4: tooltips default to the charcoal Modern style, a headline feature pictured on the store page.
- WFA-13: `Quests/QuestDistance.lua`'s 1 s ticker stays: the only catch for Questie tracker toggles, which set no flag.
  `Features/RecipeScout.lua`'s 1 s ticker places the recipe card by the player's position, which fires no event; it
  exists only while Show nearby recipes is on.
- WFA-28, data neither QuestieDB nor AtlasLoot holds, each sourced in its file: class trainer spells and trainer NPC
  ids (`Data/ClassSpells.lua`, CMaNGOS classic-db plus the client's DB2; a trainer visit's own list wins), pet family
  abilities, dungeon entrances, world map overlays, camp benefit texts and quests added in Forever (the client's
  tables on wago.tools), zone level ranges (warcraft.wiki.gg for the original zones, the client's
  `AreaTable.ExplorationLevel` for new ones), the six ground-targeted spell ids in `Features/GroundAoe.lua` (the
  client's Spell tables on wago.tools), and recipe trainer lists, skill and level requirements and named scroll drops
  (`Data/RecipeScout*.lua`, from the SkillUp Forever catalogue and the client's tables). `C_Map.GetMapLevels` and a
  live aura win over the bundled row.

- Before cleanup, dead-code or refactoring work, read the live roots and settled shapes in `.sloppatrol/instructions.md`.

## Standards

- `wow-forever-addon`: https://github.com/cjber/forever-core/tree/main/.agents/skills/wow-forever-addon (the WFA-*
  requirements every WoW: Forever addon meets: UI look, assets, README and store page, CI and releases)
- `wow-retail-ui-style`: https://github.com/cjber/forever-core/tree/main/.agents/skills/wow-retail-ui-style
- `repo-standards`: the RS-* requirements every cjber and agent-labs-dev repo meets; its `audit.py` checks this repo.
