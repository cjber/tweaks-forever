# Tweaks Forever on WoW Retail and WoW: Forever

One download serves WoW Retail 12.1.7 (120107) and WoW: Forever (16001). The tables cover every setting, including child options. **Shared** uses the same feature in both games. **Adapted** uses Retail data, controls or safeguards. **Forever only** leaves the task to Retail or depends on something specific to Forever.

The sources are Blizzard's Retail UI build 12.1.7.71586. File names refer to the Mainline or shared files under Interface/AddOns. API names refer to the corresponding files in Blizzard_APIDocumentationGenerated. The client checks for registered console variables come from CVarDocumentation.lua. The simulator uses a Forever snapshot for these variables. Their live Retail values and effects still need checking.

Blizzard's published source does not establish whether IsMouselooking, MouselookStart, MouselookStop and PlaySoundFile are callable in these contexts. The client checker reports these separately. The pinned Lua declarations give their signatures only. Test aiming, fishing and the rare alert sound in the game.

## Automation

| Setting | Retail | Reason and Blizzard source |
| --- | --- | --- |
| Accept and turn in quests | Adapted | Only normal NPC quests with no required money, items or currency when the secured quests rule is off. Campaigns, repeatable, shared, account, account-completed, adventure map, PvP, item and area offers stay manual. One reward is selected as in QuestFrame.lua. Multiple choices stay manual. See QuestInfoSystem, QuestLog and WarCampaign documentation and QuestFrame.lua. |
| Skip single-option gossip | Forever only | GossipFrameShared.lua already follows selectOptionWhenOnlyOption. GossipOptionUIInfo in GossipInfoDocumentation.lua provides no action type to distinguish travel from a consequential choice. |
| Accept summons | Adapted | Check the summon reason and skip offers that bypass the starting experience. Wait for combat to end. See SummonInfoDocumentation.lua and GameDialogDefs.lua. |
| Accept resurrections | Adapted | Require the same readable offerer and a known out-of-combat state after the corpse delay. See GameDialogDefs.lua and UnitDocumentation.lua. |
| Release in battlegrounds | Adapted | Recheck the death prompt, battleground, death and self-resurrection options. See Mainline/EventImplementation.lua and DeathInfoDocumentation.lua. |
| Decline duels | Adapted | Leave an unreadable challenge alone. See GameDialogDefs.lua and RestrictedActionsConstantsDocumentation.lua. |
| Except friends and guild | Adapted | Check the enabled friends system and the guild's club members. See FriendListDocumentation.lua and CommunitiesMemberList.lua. |
| Accept invites from friends | Adapted | Read the Retail invite GUID after allowMultipleRoles. Leave role, quest session and queue prompts alone. See PartyInfoDocumentation.lua and SocialQueue.lua. |
| Decline stranger invites | Adapted | Require a readable ordinary invite and check friends and guild first. See PartyInfoDocumentation.lua and ClubDocumentation.lua. |
| Faster auto loot | Adapted | Only act when the client reports auto loot. Request each slot once. See LootFrame.lua and LootDocumentation.lua. |
| Invite from whispers | Adapted | Require readable sender and text, no chat restriction or combat lockdown, and CanInvite. The client retains its invite confirmation. See PartyInfoDocumentation.lua and RestrictedActionsDocumentation.lua. |
| Invite keyword | Shared | Compare the whole readable whisper with the selected word. See ChatFrameFilters.lua. |
| Skip loot confirmations | Adapted | Only confirm requested rolls. Leave binding items to the player, including during auto loot. See GameDialogDefs.lua and LootDocumentation.lua. |
| Double right-click to fish | Adapted | Off by default. Check FishingToolSlot and the active fishing profession spell. Use a secure click out of combat. See Blizzard_ProfessionsCrafting.xml, Blizzard_ProfessionsBook.lua and SecureTemplates.lua. |
| Put on a lure first | Forever only | The main-hand weapon enchant path does not describe the profession tool slot in Blizzard_ProfessionsCrafting.xml. |
| Warn about a missing lure | Forever only | The main-hand enchant is not evidence about FishingToolSlot. See PaperDollInfoDocumentation.lua. |
| Louder fishing splashes | Adapted | Change volume during a readable fishing channel and restore it even on a private stop event. See UnitDocumentation.lua and Blizzard_ProfessionsBook.lua. |

## Bags and vendors

| Setting | Retail | Reason and Blizzard source |
| --- | --- | --- |
| Repair automatically | Adapted | Off by default. Require an open merchant, readable cost, enough money and no combat lockdown. Shift skips the visit. See MerchantFrame.lua. |
| Repair with guild funds | Adapted | Require repair permission and enough bank balance and withdrawal allowance for the whole bill. Never retry from the player's purse. See MerchantFrame.xml and MerchantFrame.lua. |
| Mark items as junk | Adapted | Explicit marks participate in a confirmed merchant sale. Respect excluded bags and recheck the actual stack. See ContainerFrame.lua and MerchantFrame.lua. |
| Sell junk automatically | Adapted | Off by default. Sell at most 12 stacks per visit without submitting a bulk sale. Keep wearables regardless of appearance collection, cosmetics, transmog sets, equipment sets, bound, account and warbound items, quest items, refundable or locked stacks, loot containers, reagents and quality crafts. Require readable item data. See Container, Item and TradeSkillUI documentation. |
| Junk coin on grey items | Shared | ContainerFrame.lua shows a merchant junk icon. The addon keeps a coin visible away from merchants. |
| Sort gear into named groups | Adapted | Use the current weapon slots, including ranged weapons in hand. See PaperDollFrame.lua and PaperDollInfoDocumentation.lua. |
| Keep swapped weapons | Forever only | FishingToolSlot is a profession slot in Blizzard_ProfessionsCrafting.xml. Equipping it does not require a weapon restoration group. |
| Mark grouped gear with | Shared | Overlay a label or colour on the bag button. See ContainerFrame.lua and EquipmentManagerDocumentation.lua. |
| Keep gear groups together | Adapted | Group readable item IDs only in the mouse-driven combined bag. See ContainerFrame.lua. |
| Reagent bag in combined bag | Adapted | ContainerFrame_IsGenericHeldBag in ContainerFrame.lua excludes reagents outside gamepad mode. Keep the gamepad layout and backpack binding. |

## Quests and maps

| Setting | Retail | Reason and Blizzard source |
| --- | --- | --- |
| Show quest levels | Adapted | Use the quest's difficulty level from QuestLogDocumentation.lua. |
| In quest dialogs too | Adapted | Resolve the greeting's quest ID and use its difficulty level. See QuestFrame.lua and QuestLogDocumentation.lua. |
| Nearest quests first | Adapted | Ask the client to sort watches and preserve its campaign groups and manual watches. Only display readable distances. Skip secured quests. See Blizzard_QuestObjectiveTracker.lua and QuestLogDocumentation.lua. |
| Quest item and target keys | Adapted | Read the log's special item. Cycle through visible, attackable, living quest units with readable names. Secure actions retain their last assignment in combat. See QuestLogDocumentation.lua, NamePlateDocumentation.lua and SecureTemplates.lua. |
| Abandon multiple quests | Adapted | Confirm the selection, skip secured, account and campaign quests and recheck each ID. Stop at the native item removal prompt. See QuestMapFrame.lua and QuestLogDocumentation.lua. |
| Mark best-selling reward | Shared | Compare full stack prices on reward choices. QuestInfo.lua supplies buttons and quantities. The marker makes no selection. |
| Highlight new Forever quests | Forever only | These IDs identify additions to the Forever log. Retail draws its own quest categories in QuestMapFrame.lua. |
| Native quest map icons | Forever only | Retail draws native quest areas and pins in QuestBlobDataProvider.lua and Blizzard_WorldMap.lua. |
| Quests on minimap givers | Forever only | Retail provides quest giver markers and tooltips. See TooltipDataRules.lua and QuestLogDocumentation.lua. The Questie lookup uses Forever IDs. |
| Quest progress on tooltips | Forever only | Retail supplies objective data to its tooltips. See TooltipDataRules.lua and QuestLogDocumentation.lua. |
| Explain campsite benefits | Forever only | The Forever campsite aura catalogue has no corresponding Retail records in the unit aura interface. See UnitAuraDocumentation.lua. |
| Announce camp benefits | Forever only | Announcements require the same Forever aura IDs and effects. See UnitAuraSharedDocumentation.lua. |
| Show nearby recipes | Forever only | The trainer, scroll and location catalogue describes Forever professions. Retail's recipe and skill lines are in TradeSkillUIDocumentation.lua and Blizzard_ProfessionsBook.lua. |
| Reveal unexplored areas | Forever only | MapExplorationDocumentation.lua supplies explored textures. The unrevealed textures in the addon belong to Forever maps. |
| Zone level ranges on the map | Forever only | AreaLabelDataProvider.lua already reads C_Map.GetMapLevels. The public API uses that result on Retail. |
| Coordinates on the world map | Adapted | Only format readable map positions. See MapDocumentation.lua and Blizzard_WorldMap.lua. |
| Dungeon interior maps | Forever only | Blizzard_WorldMap.lua and DungeonEntranceDataProvider.lua use Retail floors and entrances. The addon loads no Forever art or entrance table. |
| Show quest item sparkles | Adapted | Only offer the setting when all required outline controls exist. Graphics.lua defines normal and raid outline controls. CVarDocumentation.lua supplies the runtime check. |

## Interface

| Setting | Retail | Reason and Blizzard source |
| --- | --- | --- |
| Modern tooltips | Adapted | Keep the client's unit lines. Omit private health, colour or identity data. See UnitDocumentation.lua and TooltipDataRules.lua. |
| Tooltip style | Adapted | Offer charcoal and navy. The Forever border uses game-specific art. See GameTooltip.lua. |
| Tooltip at the cursor | Shared | Place the tooltip at its default anchor without inspecting the hovered unit. See GameTooltip.lua. |
| Larger, clearer nameplates | Adapted | Skip forbidden plates and private units. Leave the target and focus outline to Blizzard_NamePlateHealthBar.lua. See Blizzard_NamePlates.xml. |
| Move and scale windows | Adapted | Use EncounterJournal for the Adventure Guide and readable character keys for layouts. See Blizzard_EncounterJournal.lua and EditModeManagerDocumentation.lua. |
| Portrait only player frame | Adapted | Check the frame and vehicle state before changing visibility. See PlayerFrame.lua and PlayerFrame.xml. |
| Prevent unit frame overlap | Adapted | Only use accessible frames and readable geometry outside combat or Edit Mode. See PlayerFrame.xml, TargetFrame.xml and EditModeManagerDocumentation.lua. |
| Gap | Shared | The same screen-space spacing applies to frame rectangles. See PlayerFrame.xml and TargetFrame.xml. |
| XP per hour on XP bar | Adapted | Ignore private combat samples. See UnitDocumentation.lua and ExpBar.lua. |
| Quest XP on XP bar | Adapted | Show live quest reward totals. Omit the projection based on Forever XP levels. See QuestInfo.lua and ExpBar.lua. |
| Range strip | Adapted | Use harmful spells from the active spellbook and client range results. Omit Forever weapon ranks and interaction distances. See SpellBookDocumentation.lua and SpellDocumentation.lua. |
| Show icons | Shared | Read each spell's icon from the client. See SpellDocumentation.lua. |
| Show band label | Shared | Only label a definite range from IsSpellInRange. See SpellDocumentation.lua. |
| Show segment names | Shared | Display the spell's own localized name. See SpellDocumentation.lua. |
| Rare alerts | Adapted | Only use readable classification, GUID, name, marker and position outside combat. See UnitDocumentation.lua and VignetteDataProvider.lua. |
| Pull warning | Shared | The existing guard already skips private threat and names. See UnitDocumentation.lua and CompactUnitFrame.lua. |
| At the Dungeon list | Adapted | Read visible Premade Groups search results, leave unknown locations out and check permissions on click. See LFGList.lua and LFGListInfoDocumentation.lua. |
| Include outdoor zone | Adapted | Resolve the activity through the Encounter Journal and use a zone parent where available. See EncounterJournalDocumentation.lua and MapDocumentation.lua. |
| Aim and cast at the cursor | Adapted | Bind a secure release action and defer changes in combat. The cursor controls must exist. See SecureTemplates.lua, Bindings_Standard.xml and CVarDocumentation.lua. |
| Spell | Adapted | Require an explicit choice. SpellBookItemInfo identifies active spells but has no ground-target flag. The list includes all active spells, so choose a ground spell. See SpellBookDocumentation.lua. |
| Future spells in spellbook | Forever only | Blizzard_SpellBookItem.lua already handles future spells. The rank list and class trainer IDs belong to Forever. |
| Train all button | Forever only | The button purchases class ranks. Blizzard_TrainerUI.lua handles profession training separately. The addon never buys Retail training. |
| Pet trainer hint | Forever only | The Forever pet family training list has no equivalent in PetInfoDocumentation.lua or PetActionBar.lua. |
| Known ranks in Beast Training | Forever only | PetActionBar.lua and Blizzard_SpellBookItem.lua do not provide the Forever Beast Training rank window. |
| Unspent talent reminder | Forever only | MainMenuBarMicroButtons.lua already checks unspent talent points. |
| Quiet repeated combat errors | Forever only | Mainline/UIErrorsFrame.lua already filters repeated combat errors. |
| Hide crafting bar | Shared | Blizzard_ProfessionsCrafting.xml defines the overlay cast bar anchor. |
| Maximum camera zoom | Adapted | Register only if the client exposes cameraDistanceMaxZoomFactor. See CVarDocumentation.lua. The effective zoom limit needs a live check. |
| No screen glow | Adapted | Register only if the client exposes ffxGlow. See CVarDocumentation.lua. |
| Hide macro names | Shared | Adjust the action button name region in ActionButton.lua. |
| Type /rl to reload the UI | Shared | The alias calls the game's reload action. See Game.lua. |
| What's new after an update | Adapted | Use a separate Retail headline. Keep the Forever Gazette history on the camelot load list. See AddOnsDocumentation.lua for version metadata. |

## Chat

Retail checks each message and sender filter argument before handing it to a feature. Restricted chat stays with the game. See ChatFrameFilters.lua, RestrictedActionsDocumentation.lua and RestrictedActionsConstantsDocumentation.lua.

| Setting | Retail | Reason and Blizzard source |
| --- | --- | --- |
| Short channel names | Adapted | Match readable line IDs and transform readable text only. See ChatFrameUtil.lua. |
| Class colours and levels | Adapted | Read unit levels and guild club records through the guard. See UnitDocumentation.lua, ClubDocumentation.lua and ChatFrameUtil.lua. |
| Chat timestamps | Shared | Open the existing timestamp setting in Social.lua. |
| Fold repeated messages | Adapted | Match only readable message IDs before removing an earlier line. See FloatingChatFrame.lua. |
| Item icons in chat | Adapted | Add icons to readable item links in chat and loot messages. See ChatFrameFilters.lua, ChatFrameOverrides.lua and ItemDocumentation.lua. |
| Mention marker | Adapted | Only match a public message against a readable player name. See ChatFrameFilters.lua and UnitDocumentation.lua. |
| Clickable web links | Adapted | Only turn readable message text into copy links. See ChatFrameFilters.lua and ChatFrameUtil.lua. |
| Chat history after a reload | Adapted | Skip lines with private text, senders, colours or metadata. Apply the window's current Streamer Mode settings on replay and when they change. Hide the whole line if a message or Battle.net name could be masked. For lines with no known chat type, any such mask applies. See ChatFrameUtil.lua and NameMaskingUtil.lua. |
| Whisper tabs | Shared | Use the client's whisperMode preference and restore it on disable. See Social.lua and FloatingChatFrame.lua. |
| Unread whispers on tabs | Adapted | Count only readable whispers for that partner. Clear the count on selection or reuse and refresh the label when chat restrictions end. See FloatingChatFrame.lua and RestrictedActionsDocumentation.lua. |
| Last grouped with | Adapted | Check the group member, name and location before recording them. See UnitDocumentation.lua and FloatingChatFrame.lua. |
| Player card on hover | Adapted | Require a readable link and matching sender before using identity and roster data. See ChatFrameUtil.lua and ClubDocumentation.lua. |
| Link items from your bags | Adapted | Check chat restrictions, text and cursor position before suggesting or inserting links. See ChatFrameEditBox.lua and ContainerDocumentation.lua. |
