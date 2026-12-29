---@meta

-- These integrations belong to other addons, so their tables are absent until those addons load.
---@type table<string, string>?
LeaPlusDB = nil
---@type table<string, string>?
LeaMapsDB = nil
-- RareScanner's settings: only its switch for scanning rares is read.
---@type {profile: {general: {scanRares: boolean?}?}?}?
RareScannerDB = nil
-- At the Dungeon Forever's settings, loaded only while that addon is installed, read once to carry them over.
---@type {showPanel: boolean?, includeZone: boolean?}?
AtTheDungeonForeverDB = nil
-- Recipe Scout Forever's settings and the recipes it saw learned (a per-character variable), loaded only while that addon is
-- installed, read once to carry them over.
---@type {enabled: boolean?}?
RecipeScoutForeverDB = nil
---@type table<integer, boolean>?
RecipeScoutKnown = nil
-- Unit Layout Forever's settings, loaded only while that addon is installed, read once to carry them over.
---@type {enabled: boolean?, gap: number?}?
UnitLayoutForeverDB = nil
-- Ground AoE Forever's settings, loaded only while that addon is installed, read once to carry them over.
---@type {characters: table<string, {spellID: integer?}>?}?
GroundAoeForeverDB = nil
-- The target and focus frames' target-of-target frames, and the Key Bindings section addon bindings sit under.
---@type Frame
TargetFrameToT = nil
---@type Frame
FocusFrameToT = nil
---@type string
ADDONS = nil
-- SilverDragon's settings: only its scan switch is read, where 0 is off.
---@type {profile: {scan: integer?}?}?
SilverDragon3DB = nil
-- Scrap's merged settings, after its defaults table.
---@type {sets: {repair: boolean?, guild: boolean?}?}?
Scrap = nil
-- Titan Panel's per-plugin setting getter.
---@type fun(plugin: string, key: string): any
TitanGetVar = nil
---@type {showAreas: boolean?}?
LegacyForeverDB = nil
-- OpenMap's account settings, one table per module; only its world map options are read.
---@type {worldmap: table<string, any>?}?
OpenMapDB = nil
-- OpenMap's namespace: only whether its world map module started is read.
---@type {modules: table<string, {enabled: boolean?}>?}?
OpenMap = nil
-- Naowh Forever's namespace: only its QoL settings store is read.
---@class TFNaowhSettings
---@field Get fun(key: string): any
---@field OnChange fun(fn: function)

---@type { QoLSettings: TFNaowhSettings? }?
NaowhForever = nil
-- Polestar's namespace: its settings by path, and its message bus (SETTING_CHANGED as a setting changes).
---@class PolestarNamespace
---@field Get fun(path: string): any
---@field On? fun(message: string, fn: function)

---@type PolestarNamespace?
Polestar = nil
---@type {API: {RegisterOnReady: fun(callback: fun())?}?, usedIcons: table<integer, string>?, db: {profile: {autoaccept: boolean?, autocomplete: boolean?, trackerEnabled: boolean?, enableTooltips: boolean?, nameplateEnabled: boolean?}?}?}?
Questie = nil

-- QuestieDB's public API (contract 6), only the parts QuestieSource.lua, QuestGivers.lua and QuestProgress.lua read. Entity reads return packed values.
---@class TFQuestieEntity
---@field GetAll fun(id: integer, keys: string[]): table?
---@field IdsByName fun(name: string): integer[]?
---@field BuildNameIndexAsync? fun(iterationsPerCycle?: integer)

---@class TFQuestieDB
---@field Npc TFQuestieEntity
---@field Quest TFQuestieEntity
---@field Item? TFQuestieEntity
---@field ObjectiveFirst? table<string, table<integer, true>> objective kinds a quest lists first, by hint name
---@field Support {Get: fun(name: string): table?}
---@field Enum? {raceMaskById: table<integer, integer>} a race's number -> its bit in a quest's requiredRaces

-- The way into QuestieDB from contract 6: its library, or nil when it refuses the contract. Absent in an older QuestieDB,
-- which only sets the LibQuestieDB global.
---@type (fun(contract: integer, addonName: string): TFQuestieDB?)?
GetLibQuestieDB = nil

---@type TFQuestieDB?
LibQuestieDB = nil

-- Atlas's map records by key, filled as Atlas and its map modules load; read only for "CL_" records of Atlas_ClassicWoW.
---@type table<string, table>?
AtlasMaps = nil

-- Shortest Path Forever's public API, narrowed to what Navigate.lua calls; each member is feature-detected.
---@class TFShortestPathAPI
---@field version? integer
---@field Navigate? fun(owner: string, map: integer, x: number, y: number, title?: string): boolean
---@type {API: TFShortestPathAPI?}?
ShortestPathForever = nil

-- Camelot's character panel dimensions and panel-manager accessor are absent from Retail FrameXML.
---@type number
CHARACTER_FRAME_COLLAPSED_WIDTH = 0
---@type number
CHARACTER_FRAME_WIDTH = 0
---@type number
CHARACTER_FRAME_HEIGHT = 0
---@param attribute 'TOP_OFFSET'|'LEFT_OFFSET'
---@return number
function GetUIPanelLayoutAttribute(attribute) end

-- Localised client strings are not included in Ketho's API annotations.
---@type string
ERR_NOT_IN_COMBAT = ""
---@type string
ERR_NOT_ENOUGH_MONEY = ""
---@type string
TRAINING_POINTS_ABBREV = ""
---@type string
ITEM_SPELL_KNOWN = ""
-- The label of the game's own Chat Timestamps setting (Settings > Social).
---@type string
TIMESTAMPS_LABEL = ""
-- The chat dock the game's own frames sit in (Blizzard_ChatFrameBase).
---@type Frame
GENERAL_CHAT_DOCK = nil
-- A chat frame's own fields, set in Lua by FloatingChatFrame.lua, which the generated class omits.
---@class ScrollingMessageFrame
---@field name? string the window's display name, set by FCF_SetWindowName
---@field isTemporary? boolean a temporary window the client opened for one partner
---@field chatType? string what the window receives, such as WHISPER
---@field chatTarget? string the partner or channel it is dedicated to
---@field editBox? EditBox the box the client made for this window (FloatingChatFrame.xml)

-- Retail ChatFrameUtil checks both Streamer Mode and the destination window's docking state.
---@param cvar string
---@param chatFrame ScrollingMessageFrame
---@return boolean
function ChatFrameUtil.IsMaskingEnabled(cvar, chatFrame) end

-- ForbiddenAspectConstantsDocumentation and SimpleFrameScriptObjectAPIDocumentation.
---@enum Enum.ForbiddenAspect
Enum.ForbiddenAspect = { ScriptBindings = 2, ScriptedInput = 64 }

---@class FrameScriptObject
---@field HasAnyForbiddenAspects fun(self: FrameScriptObject, aspects?: Enum.ForbiddenAspect): boolean

-- The relative time strings the friends list's own formatter uses (Blizzard_SharedXML/TimeUtil.lua).
---@type string
LASTONLINE_SECS = ""
---@type string
LASTONLINE_MINUTES = ""
---@type string
LASTONLINE_HOURS = ""
---@type string
LASTONLINE_DAYS = ""
-- The friends list's formatter, loaded with Blizzard_FriendsFrame, which the card uses when it is there.
---@class TFFriendsListUtil
---@field GetRelativeTimeText? fun(timestamp: number): string
---@type TFFriendsListUtil
FriendsListUtil = nil

-- The raid warning banner's alert method lives on its Lua mixin (Blizzard_RaidWarning/RaidWarning.lua), which the
-- generated frame class omits.
---@class RaidWarningFrame
---@field AddMessage fun(self: RaidWarningFrame, message: string, colorInfo: table)

-- UIErrorsFrame's hidden message types (Blizzard_UIErrorsFrame), written by its SetMessageTypeEnabled.
---@type table<integer, boolean>
BLACK_LISTED_MESSAGE_TYPES = {}
---@type string
SELL_ALL_JUNK_ITEMS_POPUP = ""
---@type string
FACTION_ALLIANCE = ""
---@type string
FACTION_HORDE = ""

-- Camelot's pane toggle is a mixin method; Retail's generated CharacterFrame omits it.
---@class CharacterFrame
---@field IsRightPaneCollapsed fun(self: CharacterFrame): boolean

-- PanelTemplates sets this in Lua, which the generated XML-only class does not capture.
---@class MerchantFrame
---@field selectedTab integer

-- A bag's children include both item buttons and ordinary window controls.
---@class TFBagChild : Frame
---@field GetSlotAndBagID? fun(self: TFBagChild): integer, integer

-- The client's autocomplete popup (Blizzard_AutoComplete), which owns the same keys while it shows.
---@class AutoCompleteBox : Frame
---@field parent? EditBox the edit box it is attached to, set by AutoComplete_Update

-- Forever's trainer frame, whose inset holds the skill list under its title.
---@class ClassTrainerFrame
---@field Inset Frame

-- Forever's pet trainer rows add an alternate cost line beside the rank text, absent from pinned Retail FrameXML.
---@class ClassTrainerSkillButtonTemplate
---@field alternateCost FontString

-- Retail QuestMapFrame.lua uses this member. The client supplies the value.
---@type Enum.GameRule?
---@diagnostic disable-next-line: inject-field -- Absent from the pinned enum.
Enum.GameRule.SecuredQuests = nil

-- Forever's TrainerDocumentation/TrainerConstantsDocumentation; absent from the pinned Retail API.
C_Trainer = {}
---@enum Enum.TrainerType
Enum.TrainerType = { General = 0, TalentsObsolete = 1, Tradeskills = 2, Pet = 3 }
---@return Enum.TrainerType
function C_Trainer.GetTrainerType() end

-- The swing timer API and frames, absent from the pinned Retail annotations. A nil range answer means no check
-- could be made, never out of range.
---@enum Enum.PlayerSwingType
Enum.PlayerSwingType = { MainHand = 0, OffHand = 1, Ranged = 2 }

C_SwingTimer = {}
---@param swingType Enum.PlayerSwingType
---@return boolean? inRange
function C_SwingTimer.IsTargetWithinSwingRange(swingType) end
---@param swingType Enum.PlayerSwingType
---@param enable boolean
function C_SwingTimer.EnableRangeCheck(swingType, enable) end

-- The Group Finder's window and its Browse tab, absent until Blizzard_GroupFinder_VanillaStyle loads.
---@type Frame?
LFGParentFrame = nil
---@type Frame?
LFGBrowseFrame = nil
---@type Frame
SwingTimerMainHandFrame = nil
---@type Frame
SwingTimerRangedFrame = nil

-- Forever keeps the original talent point count, absent from the pinned Retail API.
---@return integer
function GetNumUnspentTalents() end

-- Camelot's separate talents micro button, anchored to by our own glow.
---@type Button
TalentMicroButton = nil

-- Forever's trainer rows include texture, required level and subtext (rank), as its TrainerUI consumes them.
---@param index integer
---@return string? name
---@return string kind
---@return fileID icon
---@return number? level
---@return string? rank
---@diagnostic disable-next-line: duplicate-set-field -- Replace the pinned legacy four-return signature.
function GetTrainerServiceInfo(index) end

-- Spell and trainer tooltips carry the spell ID; the pinned TooltipData structure omits it.
---@class TooltipData
---@field id? integer

-- Only ShoppingTooltipTemplate supplies this child; ordinary tooltip frames have no comparison header.
---@class GameTooltip
---@field CompareHeader? ShoppingTooltipTemplate_CompareHeader

-- Blizzard_NamePlates' unit frame (BaseNamePlateUnitFrameTemplate) is absent from the generated FrameXML
-- annotations; only the parts Nameplates.lua restyles are declared.
---@class NamePlateHealthBar : StatusBar
---@field barTexture Texture
---@field bgTexture Texture
---@field selectedBorder Texture
---@field deselectedOverlay Texture
---@field Text FontString
---@field LeftText FontString
---@field RightText FontString

---@class NamePlateCastBar : StatusBar
---@field Icon Texture
---@field Spark Texture
---@field Text FontString

---@class NamePlateLevelFrame : Frame
---@field playerLevelDiffIcon Texture
---@field selectedBorder Texture?

---@class NamePlateUnitFrame : Button
---@field HealthBarsContainer Frame|{healthBar: NamePlateHealthBar}
---@field CastBarsContainer Frame|{castBar: NamePlateCastBar}
---@field RaidTargetFrame Frame
---@field PlayerLevelDiffFrame NamePlateLevelFrame
---@field LevelFrame Frame
---@field name FontString
---@field unit UnitToken?
---@field widgetsOnlyMode boolean?
---@field IsShowOnlyName fun(self: NamePlateUnitFrame): boolean

---@class NamePlateFrame : Frame
---@field UnitFrame NamePlateUnitFrame?

-- Our future-spell entries borrow the spellbook item template and keep their own state on it.
---@class SpellBookItemTemplate
---@field entry TFFutureSpell
---@field trainableFXController? {CancelEffect: fun(self)}
---@field ApplyBorderArt fun(self, atlas: string, anchors: AnchorMixin[]) Camelot's; newer than the pinned FrameXML

-- PagedContentFrame's split of its elements into views, set in Lua and read for where the last view ends.
---@class TFPagedElement
---@field gridRow? integer
---@field isHeader? boolean
---@field isSpacer? boolean

---@class SpellBookFrameTemplate_PagedSpellsFrame
---@field viewDataList? TFPagedElement[][]

---@class SpellBookSingleSkillLineCategoryMixin
---@field skillLineIndex? Enum.SpellBookSkillLineIndex

-- Retail spellbook strings, absent from Ketho's annotations.
---@type string
SPELLBOOK_TRAINABLE = ""
---@type string
SPELLBOOK_AVAILABLE_AT = ""
---@type string
GENERAL = ""
---@type string
PAGE_NUMBER_WITH_MAX = ""
---@type string
COSTS_LABEL = ""

-- ContainerFrameTemplate frames sit in this parentArray (ContainerFrame.xml); the upstream class omits it.
---@class ContainerFrameContainer
---@field ContainerFrames ContainerFrameTemplate[]

-- StaticPopup_Show sets these on the dialog it fills (StaticPopup.lua); the upstream class omits them.
---@class StaticPopupTemplate
---@field which string?
---@field data any

-- Blizzard strings the addon shows as they are, absent from Ketho's annotations.
---@type string
BANK = ""
---@type string
CHARACTER = ""
---@type string
GUILD = ""
---@type string
HUD_EDIT_MODE_RESET_POSITION = ""
---@type string
MERCHANT = ""
---@type string
PROFESSIONS_BUTTON = ""
---@type string
SETTINGS = ""
---@type string
TRADE = ""

-- QuestMapFrame.xml places its quest text inside this scroll child.
---@class QuestMapDetailsScrollFrame
---@field Contents Frame

---@class TFQuestiePin : Frame
---@field data? {Icon: integer}
---@field texture Texture
---@field isManualIcon? boolean
---@field miniMapIcon? boolean
---@field UpdateTexture fun(self: TFQuestiePin, texture: string?)

---@class TFQuestieMap
---@field questIdFrames table<integer, table<string, string>>
---@field GetScaleValue fun(): number
---@field utils {SetDrawOrder: fun(frame: TFQuestiePin), RescaleIcon: fun(frame: TFQuestiePin|string, scale?: number)}

---@type {ImportModule: fun(self: table, name: string): TFQuestieMap}?
QuestieLoader = nil

-- InputInterfaceStyleDocumentation.lua: which interface the game shows, mouse and keyboard or the gamepad one.
---@type {GetCurrentStyle: fun(): number}?
C_InputInterfaceStyle = nil

-- Blizzard_GamepadMapCursor: the gamepad's cursor on the world map, read for its place.
---@type Frame
SoftCursor = nil

-- The Forever addons' world map markers, for each other (Map/MapDraw.lua): each addon's function gives its shown
-- markers on a map, as map fractions.
---@type table<string, fun(map: WorldMapFrame): {x: number, y: number, kind: string}[]>
ForeverMapMarkers = nil
