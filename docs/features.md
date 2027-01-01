# Tweaks Forever features in full

The README keeps one line per feature; this is the detail. Every feature can be turned off under **Options → AddOns → Tweaks Forever**.

## Automation

All off until you turn them on, except faster auto loot.

- Accept and turn in quests. Hold Shift to talk normally. A quest with a choice of rewards, one that flags you for PvP and a hand-in that costs gold are left to you.
- Skip gossip when an NPC offers only one thing (vendor, trainer), and go straight to the flight map at a flight master, whatever else they offer, unless they have a quest for you. Hold Shift to see it.
- Accept summons, once out of combat and not where you can't teleport from. Hold Shift to answer yourself.
- Accept resurrections from your group, but not from someone in combat, so a battle resurrection is still yours to time. It waits out the game's delay after dying again soon, and Shift leaves it to you.
- Their popups close only once the game has taken your answer.
- Release your spirit in battlegrounds unless you can resurrect yourself or hold Shift.
- Decline duels, optionally except from friends, Battle.net friends and guild.
- Accept party invites from friends, Battle.net friends and guild, not while queued for a battleground; decline invites from anyone else.
- Invite from whispers (off by default). Someone who whispers you the keyword you pick, as their whole message, is invited to your group, as long as you can invite: you are ungrouped, the group leader or a raid assistant. The keyword is **inv**, **invite** or **group**. Nothing is sent until such a whisper arrives.
- Skip loot confirmations (off by default). The game's warning when you roll Need or Disenchant on loot, and when you loot a Bind on Pickup item, is confirmed for you. Only the warnings your own clicks raise; nothing rolls or loots by itself.
- Faster auto loot: everything at once instead of waiting for the loot window.

## Vendors

- Hold Shift while a merchant opens to skip the automatic repair and junk selling for that visit. Chat says what the repair would have cost.
- Repair automatically at any merchant who repairs, from guild funds when the guild allows it. The cost is shown in chat. If you are short, it repairs once what you sell to that merchant, such as your junk, covers the cost.
- Sell grey junk automatically through the game when its bulk sale is available, plus up to 12 manually marked non-grey stacks per visit.
- Grey items show the game's junk coin in your bags all the time, not only at a merchant.
- Mark any bag item as junk with **Alt+Right-click** (off by default). Marked items get the game's junk coin and a tooltip line, and they are sold with your greys, by the merchant's Sell All Junk button too. Marks are account-wide.

## Gear

- **Ctrl+Right-click** a bag item to put it in a named group, such as Healing, DPS or Levelling, or to start a new one. The same menu equips a whole group, or an Equipment Manager set the item is in, in one click.
- Each group has its own colour, which you can change from the same menu. Grouped items get a strip in that colour along the bottom of their bag slot, split when an item is in several groups, and their tooltip names the groups in colour. A coloured border in place of the quality border, coloured dots or no mark are options. Groups are kept per character.
- With **Combine Bags** on, grouped gear sits together at the top of the bag, under a heading for each group in its colour. Separate bags keep items where they are.
- Equipping a fishing pole remembers the weapons it replaced as a **Before fishing** group, so they stand out in your bags. Ctrl+Right-click one to open the group menu, and **Equip Before fishing** there puts them back on.
- No modifier keys needed: pick **Mark junk** or **Group gear** from a bag's portrait menu and the cursor changes, like the merchant's repair mode. Click bag items to mark them or open their gear menu; right-click, close your bags or enter combat to stop.

## Maps

- Reveal unexplored areas on zone maps, in the world map and the small zone map (Shift+M), tinted blue so explored ground still stands out (off by default).
- Point at a zone on the world map to see its level range after the name, coloured like quest levels: grey and green below you, yellow at your level, orange and red above. Forever's map data has no ranges of its own, so the original zones show the original game's, and Zephras Isle and Riverglades show the span of their subzones' exploration levels. Cities, battlegrounds, and Forever zones whose subzones carry no level show none.
- Your position and the cursor's, as map coordinates, along the bottom of the world map.
- Inside a dungeon or raid, opening the world map on the zone you are in shows the client's own painted parchment map, with its area names and boss rooms, a button that opens a list of the floors and wings and a **Back to map** button that steps aside to the stock map; a **Dungeon map** button on the map's corner brings it back. Your floor choice is kept for the session. An instance with no painted sheet in the client keeps the stock map. It needs no other addon.

## Interface

- Move and scale Blizzard windows in **Edit Mode** (not while the gamepad UI is on). The Edit Mode panel gets a **Windows** tab next to **HUD**. Tick a window there to preview it where the game opens it, then drag, snap and scale it like the rest of the UI. Covers the character sheet, spellbook, map, quest windows, merchant, bank, mailbox, trainer, auction house, professions and more. Each Edit Mode layout keeps its own arrangement, and Reset puts a window back where Blizzard had it.
- Quiet the errors a spammed macro repeats: no red text or spoken "not ready yet", out of range, not enough mana, rage or energy, no target or wrong facing. Full bags and other errors still show.
- Rare alerts (off by default). A warning at the top of the screen and a map marker chime from the game's own sounds when a rare creature's nameplate, or its marker on the map where the game shows one, appears near you. Never in combat, once per rare for ten minutes, and never for a creature whose name the game keeps hidden. Bind **Set a waypoint to the last rare found** under Key Bindings > AddOns > Tweaks Forever (a gamepad button works too), to set the game's waypoint to it, or a Shortest Path Forever journey when that addon is loaded. The waypoint goes on the rare's map marker, followed while the marker is up; a rare with no marker is pinned where you stood when its nameplate appeared, which is close by. Nothing is pinned inside an instance.
- Pull warning. In a group, a warning at the top of the screen when your threat on your target passes the tank's, just before the mob turns on you: once each time, until you drop back below the tank, change target or leave combat. Nothing when the game keeps the threat hidden. Nameplates coloured by threat are the game's own option, under Nameplates in its settings.
- XP per hour on the XP bar's tooltip: your rate over the last 15 minutes (after the first five), the time to level at that pace, and about how many kills or quests that is, from the XP your recent kills and hand-ins gave.
- Quest XP on XP bar (off by default). The bar is shaded from your current XP with the XP of the quests in your log: the quests ready to hand in in solid gold, the rest of the log fainter after them, both stopping at the end of the bar. Pointing at the bar adds the completed and whole-log totals to its tooltip, with the level the second would reach.
- Range strip (off by default). Turn it on at /tweaks > Interface > Bars and alerts. The strip names which of your attacks reach your target, from melee out to your longest reach. It follows the width, position and scale of the lowest visible swing timer; when the timers are hidden it keeps that size and sits near the lower center of the screen, above the game's cooldown rows. It reads your class's own attacks, such as Charge, Fire Blast and Judgement, and shows a Dead zone where a minimum range leaves a gap, such as a hunter's Auto Shot or a warrior's Charge. Each segment leads with its attack's own icon, your weapon for Melee and the spell for the rest, and the band's name sits under the strip in its colour; **Show icons**, **Show band label** and **Show segment names** turn each off, and with all three off only the coloured bars show. It shows with any attackable target, out of combat too, so you can see before a pull whether Charge reaches. Too far comes from the game's 28 yard follow check; when several bands are possible, the strip lights each one faintly and names none. If every segment is possible, the strip stays unlit. [HUD Forever](https://github.com/cjber/hud-forever) puts swing bars and this strip in one combat HUD; with it installed, Tweaks' strip steps aside.
- Portrait only player frame (off by default). Turn it on at /tweaks > Interface > Bars and alerts. Your player frame keeps its portrait, name, level and right-click menu, and drops the health, power and alternate power bars with their numbers, incoming heals and the empty outlines they sit in. The combat and resting glows stop at the portrait's rim. While a vehicle takes over the frame its own bars show, and yours hide again when you leave it. Target, party and pet frames are untouched. It replaces the Portrait Only addon: the first time Tweaks loads beside it the option is turned on for you, and it is greyed out while that addon is still installed.
- Prevent unit frame overlap (off by default). Turn it on at /tweaks > Interface > Bars and alerts. When the target, focus, party or boss frames overlap each other or the player and pet frames, they move apart with the gap you set, from 0 to 40 pixels. The player and pet frames stay where the game puts them. Nothing moves in combat or while Edit Mode is open; the frames catch up when it ends. Turning it off puts each frame back where the game had it, unless you have moved it since. It replaces Unit Layout Forever: the first time Tweaks loads beside it, its settings carry over, and the option is greyed out while that addon is still installed.
- Two keys to bind under Key Bindings > AddOns > Tweaks Forever: **Use the nearest quest item** uses the quest item of your nearest quest, and **Target a creature for the nearest quest** targets a creature it still needs (from QuestieDB), a different one each press. They are set just before each press; in combat they keep what they last had.
- Maximum camera zoom (off by default). The camera pulls back further than the game's own Max Camera Distance setting allows. The value you had before is put back when you switch it off.
- Show quest item sparkles (off by default). Uses the same five graphics settings as [Forever Loot Sparkles](https://github.com/svengabr/ForeverLootSparkles) for the game's own sparkles on lootable quest objects. Normal and raid outlines stay off while enabled, even after changing graphics presets. Your previous settings are saved across reloads and restored when switched off. Removing sparkles needs a full game restart, because the client retains the effect through `/reload`.
- Hide crafting bar (off by default). The cast bar the Professions window draws over the recipe while you craft is hidden. The game turns the player cast bar off while the window has its own, so crafts there show no bar at all.
- No screen glow (off by default). Turns off the full screen glow effect, putting your earlier value back when you switch it off.
- Train all button (off by default). A Train all button sits beside the class trainer's Train button. One click buys every spell the trainer is offering that your gold covers; it is disabled, and its tooltip says why, when nothing is available or you cannot pay for it all. It buys nothing on its own, and profession trainers are left alone.
- Pet trainer hint. At a pet trainer, a short note above the button bar names the abilities you know that your current pet hasn't learned, and says when the trainer's filter hides the ranks you already know. A **Teach with Beast Training** button beside it casts Beast Training, so the pet can learn them. The note shows nothing without a pet, for another class, or when the pet knows everything, and the secure button waits until combat ends.
- Aim and cast at the cursor (off by default). Turn it on at /tweaks > Interface > Spells and training, then press **Set key** and bind **Aim and cast spell** under Key Bindings > AddOns > Tweaks Forever. Hold the key to aim with the camera, which centres the cursor, and release it to cast your chosen ground-targeted spell (Blizzard, Flamestrike, Rain of Fire, Hurricane, Volley or Flare) at the cursor, at your highest learned rank. Each character picks its own spell under **Spell**. While you aim your view is kept in camera view 5, replacing anything saved there. Goodie items are not covered. It replaces Ground AoE Forever: the first time Tweaks loads beside it, the option is turned on and each character's spell and key move across as it logs in.
- Show nearby recipes (off by default). Turn it on at /tweaks > Interface > Spells and training. Within 100 yards of a mapped trainer, vendor or creature that teaches, sells or drops a recipe your professions can still learn, a card lists up to five at a time; scroll for more, and click to set a waypoint. It hides in combat and while the settings panel is open. Needs Questie, or its QuestieDB addon on its own. It replaces Recipe Scout Forever: the first time Tweaks loads beside it, the option is turned on if it was on there, with the recipes it had seen you learn.
- Known ranks in Beast Training. Forever's Beast Training offers ranks your pet already knows as if they were still to learn. A rank your pet knows, or one it has replaced with a higher rank, is dimmed and says it is already known instead of showing a training point cost. Other trainers are untouched.
- At the Dungeon list. While the Group Finder's Browse tab is open, a window beside it lists the listings from your search whose leader is already at the dungeon, or in the zone its entrance is in. The game gives each player's area by name, so a leader whose area it does not show is left out. Hover a listing to see each member and their area, select a solo player to invite them, or whisper any listing's leader. Turn off **Include outdoor zone** to keep only players inside the dungeon. The list follows every search and refresh and closes with the Group Finder; `/tweaks dungeon` opens it on its own. On by default. It replaces the At the Dungeon Forever addon: its two settings carry over the first time Tweaks loads with its saved settings, and the option is greyed out while that addon is still installed.
- `/rl` reloads the interface.
- What's new after an update. The first time you log in after Tweaks Forever updates, one line in chat says what changed. On by default.
- Hide macro names (off by default). Macros on your action bars show just their icon, without the name across the bottom.
- With **Combine Bags** on, the reagent bag's slots sit at the bottom of the combined bag, tinted green under a thin rule, instead of in a small window beside it, and the backpack key opens and closes both. Clicking the reagent bag on the bag bar still opens it in its own window.
- Quests on minimap givers. Needs [QuestieDB](https://github.com/Questie/QuestieDB): the QuestieDB addon on its own is enough, Questie itself isn't needed. Pointing at a quest giver on the minimap lists the quests they have for you, such as "[15] Dry Times", coloured by level, and the next few levels' in grey with the level they open at. A giver you owe a quest to lists it with a gold ? once it is ready to hand in.
- Quest progress on tooltips. Needs [QuestieDB](https://github.com/Questie/QuestieDB), on its own or with Questie. Pointing at a creature you need for a quest in your log, to kill or for an item it drops, adds the quest's title and your progress under its tooltip, as the retail game does: " - Mangy Wolf slain: 3/10", in white until that objective is done and grey after. A quest item you need, and an object you use or loot for one, shows its quest and progress the same way, and an item that starts a quest you haven't done says "Starts a quest:" and names it. QuestieDB says which creatures, items and objects count, by their IDs; your progress is the quest log's own. On by default, and greyed out without QuestieDB.
- Nearest quests first. The quest tracker sorts itself by distance as you move and shows how far away each quest is; the one whose area you're standing in reads "here" with a soft gold highlight.
- Explain campsite benefits. Hovering a camp feature (a Camp Tent, Mana Well, Anvil and the rest) shows what sitting nearby gives you, such as "Stamina increased for 1 Hr", and whether you have it now, with the time left. A benefit you have carries your buff's own numbers ("Stamina increased by 8"); the game sets them when you gain it, so one you don't have shows none. Hovering a campfire lists every benefit a camp can give: the ones you have in green with their time left, the rest in grey. Your Campfire Nearby buff adds the benefits you have and which way the campfire is, once you have lit it or sat by it; your Camp Benefits buff adds the ones you haven't gained yet.
- Announce camp benefits. Each camp benefit you gain is named at the top of the screen, in the game's yellow, with what it gives you: "Camp benefit gained: Fish Bowl (all stats increased by 8%)". Once per benefit, not for the ones you had when you logged in, and one gained mid-fight shows once the fight is over.
- Future spells in spellbook. Each tab ends with the spells you haven't learned yet under a Future Spells heading, greyed out as the retail spellbook shows them: the ones your trainer can teach you now glow and say "See your trainer", the rest name their level, and the tooltip gives the cost. Only each spell's next rank shows. Every class trainer's list is built in, so it works from your first login, and visiting your trainer brings its levels and prices up to date. The Pet tab does the same for the current pet's family: its abilities, and the ones every pet can learn, with each rank's pet level and training point cost, all built in and brought up to date by a visit to a pet trainer.
- Unspent talent reminder. A soft glow over the talents button while you have unspent talent points, or your pet has unspent training points, until they are spent. Nothing in combat. On by default.
- Modern tooltips: a thin grey border with rounded corners in place of the beige one, over a neutral charcoal that keeps the text crisp over any scenery. Tooltip style switches to the retail game's navy, or keeps the game's own border. A player's name is in their class colour, with the guild in brackets, race and class on one line and the faction in its colour. A unit's health bar sits inside its tooltip in the retail game's own bar and frame, in class or reaction colour, with health as numbers for players and a percentage for others, and a comparison tooltip's Equipped label moves inside it in grey. On by default.
- Tooltip at the cursor (off by default). The game's own tooltips follow the mouse cursor instead of the game's fixed corner. Tooltips a window places itself, such as a bag item's, stay where it puts them.
- Larger, clearer nameplates. A taller health bar in the retail game's own frame, with the full name centred above it and the level, coloured by difficulty, after the name. Your target is outlined in white and your focus in gold, and the other plates' bars are slightly darker. Casts show in a slim bar with the spell's icon and name inside, grey with a shield when they can't be interrupted. Health numbers inside the bar follow the game's own Nameplates options. Friendly plates in dungeons are the game's own and can't be restyled. On by default; turning it off takes effect after a reload.

## Chat

All off until you turn them on, each with its own switch; the timestamps row is a link to the game's own setting, not a switch of ours.

- Short channel names. A numbered channel shows just its name, so **[2. Trade - City]** reads **[Trade]**, **[1. General - Elwynn Forest]** reads **[General]** and **[4. LookingForGroup]** reads **[LFG]**. Guild, officer, party, raid, instance and raid warning lines use **[G]**, **[O]**, **[P]**, **[PL]**, **[R]**, **[RL]**, **[RW]**, **[I]** and **[IL]**. Clicking a channel name still works.
- Class colours and levels. Player names take their class colour, and the level follows the name in grey when the game knows it exactly: your group, guild, friends, /who, your target or the player under your mouse. Turning it off puts your previous class colour choices back.
- Item icons in chat. The item's own icon appears before each item link, so a trade or a loot link is recognised at a glance. Quest, spell and other links are left alone.
- Fold repeated messages. When the same player posts the same text in the same chat within two minutes, the earlier line is removed and the new line ends with a grey count, such as **x3**. Only an exact match of the sender and the whole text, never a fuzzy guess.
- Mention marker. A line from another player that names your character as a whole word gets a small chat icon at its start and your name in the game's normal colour. No sound plays and no line is added.
- Clickable web links. **http://** and **https://** addresses become light blue links. Clicking one opens a small box with the address selected, ready to copy, because the game cannot open a browser itself.
- Chat history after a reload. Tweaks saves up to 200 lines per docked chat window for this character and skips lines the game keeps private. A standard window has room for up to 127 saved messages above the **Before your /reload** divider. New messages take priority. On Retail, Streamer Mode can hide whole saved lines that contain messages or Battle.net names you choose to mask.
- Chat timestamps. The Chat page has a row that opens the game's own **Chat Timestamps** setting, under Social, where you pick the format or turn it off. Tweaks Forever does not change timestamps itself.
- Whisper tabs. Every person who whispers you gets their own tab in the chat window, using the game's own **New Whispers** setting. Turning this off puts your previous setting back, and a mode that already opens whisper tabs is left alone.
- Unread whispers on tabs. A whisper tab you are not reading shows how many whispers have arrived since you last opened it, after the player's name, such as **Thrall (3)**. The game's own glow marks a new whisper as before.
- Last grouped with. A whisper window starts with a grey line saying when you last grouped with that player and where, from what this character has seen, such as **Grouped with you 3 days ago in Deadmines**. Nothing is added when you have never grouped with them.
- Player card on hover. Hovering a player's name in chat shows their level, race and class when the game knows them, their guild and zone when your guild roster, friends list or last /who gives them, when you last grouped with them, and how many whispers you have exchanged. Only fields the game or your own history states are shown, and nothing is sent to anyone.
- Link items from your bags. Type **[** and a few letters in any chat box to list the items in your bags whose name contains those letters, up to eight, sorted by name, each with its own icon and quality colour. **Up** and **Down** or **Tab** and **Shift-Tab** choose one, **Enter** puts in the item's real link and sends the line, and a click puts it in so you can keep typing. **Escape** closes the list without changing your text. The list is built when your bags change, not on each keystroke, and only the game's own item data is used.

## Fishing

- Double right-click the world with a fishing pole equipped to cast Fishing. Not in combat or while mounted.
- If the pole has no lure, that double-click puts on the best lure in your bags that your fishing skill allows. Double right-click again to cast.
- A warning when you log in, equip a pole or cast without a lure.
- Louder splashes (off by default): full sound effects, no music or ambience while a pole is equipped. Your volumes come back when you unequip it or log out.

## For addon authors

See [docs/api.md](api.md) for `TweaksForever.API`, its minor history and its not-ready reasons.

## Quest log

**Show quest levels** uses the game's own level display for map quest tooltips and the tracker. **In quest dialogs too** adds the level in front of each quest in the quest greeting list (an NPC or board offering only quests) and in front of the title on the quest's detail and reward pages, where the game knows it. The gossip window's quest list is left as it is. Giver tooltips use QuestieDB for quest levels and difficulty colours; future quests show their required level. Unknown quests never receive a guessed level.

**Highlight new Forever quests** marks quests added since Classic Era with a soft gold background in the log and quest text.

**Mark best-selling reward** puts a gold coin on the reward choice that sells to a merchant for the most, counting stacks. A tie, or nothing worth selling, marks none, and it never picks for you.

**Abandon multiple quests** adds an Abandon quests button to the quest log. Its list runs from the lowest quest level to the highest and shows each quest's heading in the quest log, such as its zone or your class, below the title. Select individual quests or Select all, then click Abandon selected. A window names the chosen quests; click Confirm abandon there. Progress and associated quest items are lost. Hidden and non-abandonable quests are excluded; combat prevents abandoning.

**Native quest map icons** replaces Questie’s quest-marker artwork with stock pickup, turn-in and objective symbols at readable map/minimap sizes. It keeps Questie’s full marker coverage and tooltips, and leaves its saved settings untouched. Off restores its appearance. QuestieDB is read automatically when installed; the database alone does not draw these markers.

## Works alongside

A feature steps aside while one of these is loaded. For Leatrix Plus, Leatrix Maps, Mapster, OpenMap, Questie, Legacy Forever, Polestar, Naowh Forever, Scrap, Titan Panel, RareScanner and SilverDragon, it steps aside only while that addon's matching option is on.

| Feature | Addons |
|---|---|
| Chat options | Natter Forever by cjber; Prat, except for chat timestamps, the player card and bag item links; WIM for whisper tabs, unread whispers and last grouped with; Chattynator for short channel names and chat history |
| Range strip | HUD Forever |
| Quests | Leatrix Plus, Questie, AutoTurnIn, Polestar, Naowh Forever |
| Nearest quests first | Questie, while its tracker is on |
| Quest progress on tooltips | Questie, while its tooltips are on; Polestar, once its quest database has loaded |
| Other automations, repairs, quiet errors | Leatrix Plus, Polestar; Naowh Forever for gossip, repairs and quiet errors; Scrap for its repair and guild-funds repair; Titan Panel for its repair and guild-funds repair |
| Invite from whispers | Leatrix Plus |
| Skip loot confirmations | Leatrix Plus, Naowh Forever |
| Maximum camera zoom | Leatrix Plus |
| No screen glow | Leatrix Plus |
| Quest item sparkles | Forever Loot Sparkles |
| Train all button | Leatrix Plus |
| `/rl` | Leatrix Plus, which always adds its own `/rl` |
| Faster auto loot | Leatrix Plus, SpeedyAutoLoot, AutoLootPlus, Polestar, Naowh Forever |
| Junk marks and junk coin | AdiBags, ArkInventory, Baganator, Bagnon, BetterBags |
| Junk selling | Peddler, Scrap, Dejunk, Vendor; Titan Panel for its grey selling |
| Unexplored areas | Legacy Forever, Leatrix Maps, Mapster, Polestar, Naowh Forever; OpenMap unless its unexplored areas are hidden |
| Zone level ranges | Leatrix Maps, Polestar, OpenMap, Naowh Forever |
| Rare alerts | RareScanner, SilverDragon, Nova Rares, Polestar while its rare alerts are on |
| Pull warning | HUD Forever, Omen, ThreatClassic2 |
| XP per hour | XToLevel, Dominos for its XP bar, Titan Panel while its XP-per-hour plugin is on, Polestar while its XP tracker is on, Naowh Forever while its XP ticker is on |
| Quest XP on XP bar | Dominos for its XP bar |
| Coordinates on the world map | Leatrix Maps, Mapster, Polestar and OpenMap while their coordinates are on; Coordinates |
| Move windows | BlizzMove, MoveAnything |
| Hide macro names | Dominos, Bartender4, ElvUI, Leatrix Plus |
| Highlight new Forever quests | ForeverQuestTint, ForeverQuestTracker |
| Best-selling quest reward | Polestar, while its reward highlight is on |
| Quest levels in quest dialogs | Polestar, while its quest levels are on |
| Reagent bag in the combined bag | AdiBags, ArkInventory, Baganator, Bagnon, BetterBags |
| Sort gear into named groups | AdiBags, ArkInventory, Baganator, Bagnon, BetterBags |
| Modern tooltips | Aurora, ElvUI, TinyTooltip, TipTac, Leatrix Plus |
| Tooltip at the cursor | Leatrix Plus |
| Nameplates | Plater, Kui Nameplates, Threat Plates, Platynator, ElvUI |
| Fishing | FishingBuddy, FishingAce |
