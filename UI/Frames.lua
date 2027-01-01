---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L

ns.Feature({
	key = "moveWindows",
	category = "Interface",
	section = "Tooltips and nameplates",
	name = "Move and scale windows",
	tooltip = "Use the Windows tab in Edit Mode to preview, move and scale game windows and Adventure Guide. "
		.. "Changes save immediately for the current layout. Reset returns a window to its default placement. "
		.. "Off while the gamepad UI is on.",
	default = true,
	conflicts = { { addon = "BlizzMove" }, { addon = "MoveAnything" } },
})

-- Leatrix Plus 1.60.04-forever has no window-moving option (its old FrmEnabled setting is absent).
-- Camelot uses Mainline plus explicit Camelot overrides, NOT the Classic spellbook/talent/auction UI.
-- LootFrame and Minimap already have Edit Mode systems. ProfessionsBook is a PlayerSpellsFrame tab.
local windows = {
	{ "CharacterFrame", CHARACTER },
	{ "PlayerSpellsFrame", L["Spellbook / Talents"], "Blizzard_PlayerSpells" },
	{ "WorldMapFrame", L["Map / Quest log"] },
	{ "QuestLogPopupDetailFrame", L["Quest details"] },
	{ "QuestFrame", L["Quest interaction"] },
	{ "GossipFrame", L["Gossip"] },
	{ "MerchantFrame", MERCHANT },
	{ "MailFrame", L["Mailbox"] },
	{ "BankFrame", BANK },
	{ "ClassTrainerFrame", L["Trainer"], "Blizzard_TrainerUI" },
	{ "AuctionHouseFrame", L["Auction house"], "Blizzard_AuctionHouseUI" },
	{ "FriendsFrame", L["Friends / Social"] },
	{ "CommunitiesFrame", GUILD },
	{ "DressUpFrame", L["Dressing room"] },
	{ "TaxiFrame", L["Flight paths"] },
	{ "FlightMapFrame", L["Flight map"], "Blizzard_FlightMap" },
	{ "TradeFrame", TRADE },
	{ "ProfessionsFrame", PROFESSIONS_BUTTON, "Blizzard_Professions" },
	{ "GameMenuFrame", L["Game menu"] },
	{ "SettingsPanel", SETTINGS },
	{ "AddonList", L["Addons"] },
	{ "EncounterJournal", L["Adventure Guide"], "Blizzard_EncounterJournal" },
}
if not ns.isRetail then
	windows[#windows] = { "AdventureGuideForeverWindow", L["Adventure Guide"], "AdventureGuideForever" }
end

-- Pure storage/geometry/queue helpers. No frame objects are written to SavedVariables.
---@class TFFrames
local Model = {}
ns.Frames = Model

---@param layout EditModeLayoutInfo?
---@param index integer
---@param character string
---@return string?
function Model.LayoutKey(layout, index, character)
	if not layout then
		return nil
	end
	if layout.layoutType == Enum.EditModeLayoutType.Preset then
		return "preset:" .. index
	end
	local owner = layout.layoutType == Enum.EditModeLayoutType.Character and character or "account"
	return owner .. ":" .. layout.layoutType .. ":" .. layout.layoutName
end

---@param db TFDatabase
---@param key string?
---@param create? boolean
---@return table<string, TFPosition>?
function Model.Layout(db, key, create)
	if not key then
		return nil
	end
	if create then
		db.windowLayouts = db.windowLayouts or {}
		db.windowLayouts[key] = db.windowLayouts[key] or {}
	end
	return db.windowLayouts and db.windowLayouts[key]
end

---@param db TFDatabase
---@param oldKey string?
---@param newKey string?
function Model.Rename(db, oldKey, newKey)
	if db.windowLayouts and oldKey and newKey and oldKey ~= newKey then
		db.windowLayouts[newKey] = db.windowLayouts[oldKey]
		db.windowLayouts[oldKey] = nil
	end
end

-- Layouts renamed between two readings of the list, as { [old key] = new key }: the same number of layouts, with a
-- different key at the same index. Adding or deleting one shifts the indices after it, and changes the count.
---@param before string[]
---@param after string[]
---@return table<string, string>
function Model.Renames(before, after)
	local renames = {}
	if #before == #after then
		for index, key in ipairs(after) do
			if before[index] ~= key then
				renames[before[index]] = key
			end
		end
	end
	return renames
end

---@param db TFDatabase
---@param keys string[]
---@param character string
function Model.Prune(db, keys, character)
	local live = {}
	for _, key in ipairs(keys) do
		live[key] = true
	end
	for key in pairs(db.windowLayouts or {}) do
		local owner = key:match("^([^:]+):")
		if (owner == "account" or owner == character or owner == "preset") and not live[key] then
			db.windowLayouts[key] = nil
		end
	end
end

---@param x number?
---@param y number?
---@param effectiveScale number
---@param parentScale number
---@param width number
---@param height number
---@param scale number
---@param left? number
---@param bottom? number
---@return TFPosition?
function Model.Serialize(x, y, effectiveScale, parentScale, width, height, scale, left, bottom)
	if not x or not y or width <= 0 or height <= 0 then
		return nil
	end
	return {
		x = (x * effectiveScale / parentScale - (left or 0)) / width,
		y = (y * effectiveScale / parentScale - (bottom or 0)) / height,
		scale = scale,
	}
end

---@param position TFPosition
---@param effectiveScale number
---@param parentScale number
---@param width number
---@param height number
---@return number, number
function Model.Restore(position, effectiveScale, parentScale, width, height)
	return position.x * width * parentScale / effectiveScale, position.y * height * parentScale / effectiveScale
end

---@param value number
---@param extent number
---@param spacing number
---@return number
function Model.Snap(value, extent, spacing)
	return (math.floor((value * extent - extent / 2) / spacing + 0.5) * spacing + extent / 2) / extent
end

---@param blocked fun(): boolean
---@return TFFrameQueue
function Model.NewQueue(blocked)
	---@class TFFrameQueue
	---@field pending table<string|TFWindowRecord, fun()>
	local queue = { pending = {} }
	---@param key string|TFWindowRecord
	---@param fn fun()
	function queue:Run(key, fn)
		if blocked() then
			self.pending[key] = fn
		else
			self.pending[key] = nil
			fn()
		end
	end
	function queue:Flush()
		if blocked() then
			return
		end
		local pending = self.pending
		self.pending = {}
		for key, fn in pairs(pending) do
			self:Run(key, fn)
		end
	end
	return queue
end

---@type TFWindowRecord[]
local records = {}
---@type string[]
local layoutKeys = {}
---@type EditModeManagerFrame
local manager
---@type TFTabFrame
local tabs
---@type Frame
local sheet
---@type table<Region|Frame, number>?
local faded
---@type TFScaleDialog
local dialog
---@type TFWindowRecord?
local selected
---@type string?
local layoutKey
local editing, installed, scheduled = false, false, false
local queue = Model.NewQueue(function()
	return InCombatLockdown()
end)

-- With the gamepad UI on, Blizzard's gamepad navigation tracks these windows as they open and close, pushing and
-- popping its input bindings, so the feature stands down: no hook does anything, the Windows tab stays shut and a
-- moved window goes back where the game puts it (#168: a blocked gamepad interact call reported after backing
-- out of the settings).
local function Active()
	return ns.Active("moveWindows") and not InputUtil.IsGamepadUIEnabled()
end

---@param record TFWindowRecord
---@return TFPosition?
local function Position(record)
	local layout = Model.Layout(ns.db, layoutKey)
	return layout and layout[record.name]
end

---@param frame Frame
---@return TFAnchor[]
local function Points(frame)
	local points = {}
	for index = 1, frame:GetNumPoints() do
		points[index] = { frame:GetPoint(index) } -- multi-value: the anchor's point, relative frame and offsets
	end
	return points
end

---@param a TFAnchor[]?
---@param b TFAnchor[]?
---@return boolean
local function SamePoints(a, b)
	if not a or not b or #a ~= #b then
		return false
	end
	for index, point in ipairs(a) do
		for field = 1, 5 do
			if point[field] ~= b[index][field] then
				return false
			end
		end
	end
	return true
end

---@param frame Frame
---@param position TFPosition
local function Place(frame, position)
	local x, y = Model.Restore(
		position,
		frame:GetEffectiveScale(),
		UIParent:GetEffectiveScale(),
		UIParent:GetWidth(),
		UIParent:GetHeight()
	)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
end

---@param frame Frame
---@param scale number
---@return TFPosition?
local function Serialize(frame, scale)
	local x, y = frame:GetCenter()
	return Model.Serialize(
		x,
		y,
		frame:GetEffectiveScale(),
		UIParent:GetEffectiveScale(),
		UIParent:GetWidth(),
		UIParent:GetHeight(),
		scale,
		UIParent:GetLeft(),
		UIParent:GetBottom()
	)
end

---@param record TFWindowRecord
local function Apply(record)
	local frame = record.frame
	if not frame then
		return
	end
	queue:Run(record, function()
		-- Blizzard's own placement, kept for reset: whatever differs from where this last left the window.
		-- Read here rather than from SetPoint/SetScale hooks, which would put addon functions on Blizzard's
		-- panels and taint the panel manager's secure ShowUIPanel (bank, Settings).
		local points = Points(frame)
		if not record.applied or not SamePoints(points, record.placed) then
			record.points = points
		end
		if not record.applied or frame:GetScale() ~= record.placedScale then
			record.scale = frame:GetScale()
		end
		-- Read the current layout and toggle on execution, never a stale combat-time position.
		local position = Active() and Position(record)
		if
			record.name == "WorldMapFrame" and (frame --[[@as WorldMapFrame]]):IsMaximized()
		then
			position = nil
		end
		record.applying = true
		if position then
			frame:SetScale(record.scale * position.scale)
			Place(frame, position)
			record.applied, record.placed, record.placedScale = true, Points(frame), frame:GetScale()
		elseif record.applied then
			frame:SetScale(record.scale)
			frame:ClearAllPoints()
			for _, point in ipairs(record.points) do
				frame:SetPoint(point[1], point[2], point[3], point[4], point[5])
			end
			record.applied, record.placed, record.placedScale = false, nil, nil
		end
		record.applying = false
	end)
end

---@param record TFWindowRecord
local function RefreshPreview(record)
	local preview = record.preview
	if not preview or record.dragging then
		return
	end
	local frame, position = record.frame, Position(record)
	local width, height = 360, 440 -- Placeholder only, until the window has loaded and been sized.
	local scale = 1
	if frame then
		-- The game menu and Retail's professions are 1 unit high or wide until they first open; the client returns that
		-- as 1.00003 or so.
		local frameWidth, frameHeight = frame:GetSize()
		width, height = frameWidth >= 2 and frameWidth or width, frameHeight >= 2 and frameHeight or height
		scale = record.scale * frame:GetParent():GetEffectiveScale() / UIParent:GetEffectiveScale()
		if record.name == "CharacterFrame" and ns.isRetail then
			width = 540 -- its Character tab, which it opens on; the hidden window keeps a narrower tab's width
		elseif record.name == "CharacterFrame" then
			-- Camelot applies these dimensions only on opening; its inherited XML size is smaller.
			width = (frame --[[@as CharacterFrame]]):IsRightPaneCollapsed() and CHARACTER_FRAME_COLLAPSED_WIDTH
				or CHARACTER_FRAME_WIDTH
			height = CHARACTER_FRAME_HEIGHT
		elseif record.name == "ProfessionsFrame" and frameWidth < 2 then
			width = 942 -- ProfessionsCraftingPageMixin:GetDesiredPageWidth
		elseif record.name == "WorldMapFrame" then
			-- Opened minimized, as the quest log (L) does, with the log beside the map when it is shown.
			local map = frame --[[@as WorldMapFrame]]
			width = map.minimizedWidth + (map:ShouldShowQuestLogPanel() and map.questLogWidth or 0)
			height = map.minimizedHeight
		end
	end
	preview:SetSize(width, height)
	preview:SetScale(scale * (position and position.scale or 1))
	preview:ClearAllPoints()
	local panel = UIPanelWindows[record.name]
	if record.name == "AdventureGuideForeverWindow" and frame and frame:GetAttribute("UIPanelLayout-area") then
		panel = { area = frame:GetAttribute("UIPanelLayout-area") }
	end
	if panel and panel.centerFrameSkipAnchoring then
		panel = nil -- The game menu centres itself.
	end
	if position then
		Place(preview, position)
	elseif panel then
		-- Where the panel manager opens it on its own (UpdateUIPanelPositions), not wherever its XML left it.
		local y = (GetUIPanelLayoutAttribute("TOP_OFFSET") + (panel.yoffset or 0)) / preview:GetScale()
		if panel.area == "center" or panel.area == "centerOrLeft" then
			-- Alone on screen these centre, and ignore xoffset.
			preview:SetPoint("TOP", UIParent, "TOP", panel.centerXOffset or 0, y)
		else
			local x = GetUIPanelLayoutAttribute("LEFT_OFFSET") + (panel.xoffset or 0)
			preview:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / preview:GetScale(), y)
		end
	else
		local current = frame and Serialize(frame, 1)
		if current then
			Place(preview, current)
		else
			preview:SetPoint("CENTER", UIParent, "CENTER")
		end
	end
end

local function ClearSelection()
	if selected then
		selected.preview.Selection:ShowHighlighted()
		selected = nil
	end
	if dialog then
		dialog:Hide()
	end
end

local WINDOWS_TAB = 2
local SHEET_MIN_HEIGHT = 420

-- Everything the manager draws except the grid and snap lines, which stay useful on the Windows tab.
local function ManagerArt()
	local art = { manager:GetRegions() }
	for _, child in ipairs({ manager:GetChildren() }) do
		if child ~= manager.Grid and child ~= manager.MagnetismPreviewLinesContainer then
			art[#art + 1] = child
		end
	end
	return art
end

---@param id integer
local function ShowTab(id)
	PanelTemplates_SetTab(tabs, id)
	local onWindows = id == WINDOWS_TAB
	sheet:SetShown(onWindows)
	-- The Windows tab covers the manager and fades its own controls. Hiding them or re-running its Layout
	-- from here would taint Edit Mode's secure layout code; alpha is not Lua state, so it stays clean.
	if onWindows and not faded then
		faded = {}
		for _, region in ipairs(ManagerArt()) do
			faded[region] = region:GetAlpha()
			region:SetAlpha(0)
		end
	elseif not onWindows and faded then
		for region, alpha in pairs(faded) do
			region:SetAlpha(alpha)
		end
		faded = nil
	end
	tabs.Tabs[1]:ClearAllPoints()
	tabs.Tabs[1]:SetPoint("TOPLEFT", onWindows and sheet or manager, "BOTTOMLEFT", 11, 2)
end

local function FitSheet()
	sheet:SetHeight(math.max(SHEET_MIN_HEIGHT, manager:GetHeight()))
end

local function HideEditor()
	ClearSelection()
	if tabs then
		ShowTab(1) -- Gives the manager its controls back.
		tabs:Hide()
	end
	for _, record in ipairs(records) do
		if record.preview then
			record.preview:StopMovingOrSizing()
			record.dragging = nil
			record.preview:Hide()
		end
	end
end

local function SyncLayouts()
	if not manager or not manager.layoutInfo then
		return
	end
	local character = UnitGUID("player")
	if ns.isRetail then
		character = ns.Readable(character)
	end
	if not character then
		return
	end
	local keys = {}
	for index, layout in ipairs(manager:GetLayouts()) do
		keys[index] = Model.LayoutKey(layout, index, character)
	end
	local nextKey = not manager.overrideLayoutInfo and keys[manager.layoutInfo.activeLayout] or nil
	if layoutKey ~= nextKey then
		ClearSelection()
		for _, record in ipairs(records) do
			if record.dragging then
				record.preview:StopMovingOrSizing()
				record.dragging = nil
			end
		end
	end
	if Active() then
		for old, new in pairs(Model.Renames(layoutKeys, keys)) do
			Model.Rename(ns.db, old, new)
		end
		Model.Prune(ns.db, keys, character)
	end
	layoutKey, layoutKeys = nextKey, keys
end

local function RefreshAll()
	SyncLayouts()
	for _, record in ipairs(records) do
		Apply(record)
		if editing and Active() then
			RefreshPreview(record)
		end
	end
end

-- Defer until native placement/scale calculations have finished, including private delegate calls.
-- UIParentPanelManager's FramePositionDelegate is local and forbidden on this client.
local function Schedule()
	if scheduled then
		return
	end
	scheduled = true
	C_Timer.After(0, function()
		scheduled = false
		queue:Run("refresh", RefreshAll)
	end)
end

---@param record TFWindowRecord
local function Attach(record)
	local frame = _G[record.name]
	if record.frame or not frame or frame.system then
		return
	end
	record.frame, record.scale, record.points = frame, frame:GetScale(), Points(frame)
	-- Do not detach area/doublewide panels or write UIPanelWindows / UIPanelLayout-*; the native manager
	-- must retain occupancy and close rules.
	frame:HookScript("OnShow", function()
		if Active() then
			-- Before the frame draws: a deferred pass alone leaves one frame at Blizzard's own spot (#507). Apply
			-- queues this in combat, so nothing moves while the client forbids it.
			Apply(record)
			Schedule()
		end
	end)
	frame:HookScript("OnSizeChanged", function()
		if not record.applying and Active() then
			Schedule()
		end
	end)
end

---@param record TFWindowRecord
---@param scale number
---@param snap? boolean
local function SavePreview(record, scale, snap)
	if not Active() or not editing or not layoutKey or InCombatLockdown() then
		return
	end
	local position = Serialize(record.preview, scale)
	if not position then
		return
	end
	if snap and manager:IsSnapEnabled() and manager.Grid:IsShown() then
		local spacing = manager.Grid.gridSpacing
		position.x = Model.Snap(position.x, UIParent:GetWidth(), spacing)
		position.y = Model.Snap(position.y, UIParent:GetHeight(), spacing)
	end
	Model.Layout(ns.db, layoutKey, true)[record.name] = position
	Apply(record)
	RefreshPreview(record)
end

---@param parent Frame
---@param text string
---@param font string
---@param x number
---@param y number
---@return FontString
local function Label(parent, text, font, x, y)
	local label = parent:CreateFontString(nil, "OVERLAY", font)
	label:SetPoint("TOPLEFT", x, y)
	label:SetText(text)
	return label
end

---@return TFScaleDialog
local function MakePanel()
	local panel = CreateFrame("Frame", nil, UIParent) --[[@as TFScaleDialog]]
	panel:Hide()
	panel:SetSize(320, 164)
	panel:SetFrameStrata("DIALOG")
	panel:SetFrameLevel(210)
	panel:SetClampedToScreen(true)
	panel:EnableMouse(true)
	CreateFrame("Frame", nil, panel, "DialogBorderTranslucentTemplate")
	return panel
end

local function UpdateSlider()
	dialog.initializing = true
	local position = selected and Position(selected)
	local value = math.floor((position and position.scale or 1) * 100 + 0.5)
	dialog.Slider:Init(value, 50, 150, 100)
	dialog.Value:SetText(value .. "%")
	dialog.initializing = false
end

---@param record TFWindowRecord
local function Select(record)
	if not editing or not Active() or InCombatLockdown() or not layoutKey then
		return
	end
	-- Camelot's ClearSelectedSystem uses its native secure delegate outside combat.
	-- SelectSystem itself traverses protected systems, so never pass it an addon preview.
	manager:ClearSelectedSystem()
	selected = record
	record.preview.Selection:ShowSelected()
	dialog.Title:SetText(record.label)
	UpdateSlider()
	dialog:Show()
end

---@param record TFWindowRecord
local function MakePreview(record)
	local preview = CreateFrame("Frame", nil, UIParent) --[[@as TFWindowPreview]]
	preview:Hide()
	preview:SetMovable(true)
	preview:SetClampedToScreen(true)
	preview:SetDontSavePosition(true)
	preview:SetFrameStrata("MEDIUM")
	preview:SetFrameLevel(999)
	local selection = CreateFrame("Frame", nil, preview, "EditModeSystemSelectionTemplate")
	---@cast selection EditModeSystemSelectionTemplate
	preview.Selection = selection
	selection:SetAllPoints()
	selection:SetSystem({
		GetSystemName = function()
			return record.label
		end,
	})
	-- Replace input handlers only on our own overlay. Native SelectSystem traverses protected HUD frames.
	selection:SetScript("OnMouseDown", function()
		Select(record)
	end)
	selection:SetScript("OnDragStart", function()
		Select(record)
		if selected == record and not InCombatLockdown() then
			record.dragging = true
			preview:StartMoving()
		end
	end)
	selection:SetScript("OnDragStop", function()
		preview:StopMovingOrSizing()
		if record.dragging then
			record.dragging = nil
			local position = Position(record)
			SavePreview(record, position and position.scale or 1, true)
		end
	end)
	selection:ShowHighlighted()
	record.preview = preview
	RefreshPreview(record)
end

---@param record TFWindowRecord
---@param shown boolean
local function ShowPreview(record, shown)
	if not Active() or InCombatLockdown() then
		return
	end
	if shown and record.addon and not record.frame then
		C_AddOns.LoadAddOn(record.addon)
		if record.name == "AdventureGuideForeverWindow" then
			EventRegistry:TriggerEvent("AdventureGuideForever.EnsureWindow")
		end
		Attach(record)
	end
	if shown and not record.preview then
		MakePreview(record)
	end
	if record.preview then
		RefreshPreview(record)
		record.preview:SetShown(shown and editing)
	end
	if selected == record and not shown then
		ClearSelection()
	end
end

local function BuildEditor()
	-- Parented to UIParent, not the manager: a child would join the manager's ResizeLayoutFrame layout.
	tabs = CreateFrame("Frame", nil, UIParent) --[[@as TFTabFrame]]
	tabs:SetSize(1, 1)
	tabs:SetFrameStrata("DIALOG")
	tabs:SetFrameLevel(manager:GetFrameLevel())
	for id, text in ipairs({ L["HUD"], L["Windows"] }) do
		local tab = CreateFrame("Button", nil, tabs, "PanelTabButtonTemplate")
		tab:SetID(id)
		tab:SetText(text)
		tab:SetScript("OnClick", function()
			ShowTab(id)
			PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
		end)
	end
	PanelTemplates_SetNumTabs(tabs, #tabs.Tabs)

	sheet = CreateFrame("Frame", nil, UIParent)
	sheet:Hide()
	sheet:SetFrameStrata("DIALOG")
	sheet:SetFrameLevel(manager:GetFrameLevel() + 20)
	sheet:EnableMouse(true)
	sheet:SetPoint("TOPLEFT", manager)
	sheet:SetPoint("TOPRIGHT", manager)
	CreateFrame("Frame", nil, sheet, "DialogBorderTranslucentTemplate")
	local title = sheet:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
	title:SetPoint("TOP", 0, -15)
	title:SetText(manager.Title:GetText())
	Label(
		sheet,
		L["Show a window to move and scale it. Changes save at once for this layout."],
		"GameFontHighlight",
		25,
		-48
	)
	-- The same inset as Edit Mode's expanded options.
	local inset = CreateFrame("Frame", nil, sheet)
	inset:SetPoint("TOPLEFT", 25, -84)
	inset:SetPoint("BOTTOMRIGHT", -25, 24)
	NineSliceUtil.ApplyLayoutByName(inset, "UniqueCornersLayout", "OptionsFrame")
	Label(inset, L["Windows"], "GameFontNormalLarge", 10, -8)
	local scroll = CreateFrame("ScrollFrame", nil, inset, "ScrollFrameTemplate")
	-- The border art is drawn a few units inside the inset. At the sheet's least height eight whole rows fit.
	scroll:SetPoint("TOPLEFT", 14, -36)
	scroll:SetPoint("BOTTOMRIGHT", -34, 20)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(400, math.ceil(#records / 2) * 32)
	scroll:SetScrollChild(child)
	for index, record in ipairs(records) do
		local checkbox = CreateFrame("Frame", nil, child, "EditModeCheckButtonTemplate")
		---@cast checkbox EditModeCheckButtonTemplate
		checkbox:SetPoint("TOPLEFT", (index - 1) % 2 * 205, -math.floor((index - 1) / 2) * 32)
		checkbox:SetLabelText(record.label)
		checkbox.Label:SetWidth(156) -- keeps to its column; the template names a cut label in a tooltip
		checkbox:SetCallback(function(checked)
			ShowPreview(record, checked)
		end)
		record.checkbox = checkbox
	end
	manager:HookScript("OnSizeChanged", FitSheet)

	dialog = MakePanel()
	dialog:SetPoint("TOPLEFT", manager, "TOPRIGHT", 8, 0)
	dialog.Title = Label(dialog, "", "GameFontHighlightLarge", 18, -18)
	Label(dialog, L["Scale"], "GameFontHighlightMedium", 18, -55)
	dialog.Slider = (
		CreateFrame("Frame", nil, dialog, "MinimalSliderWithSteppersTemplate") --[[@as MinimalSliderWithSteppersTemplate]]
	)
	dialog.Slider:SetSize(180, 32)
	dialog.Slider:SetPoint("TOPLEFT", 80, -46)
	dialog.Value = Label(dialog, "", "GameFontHighlightSmall", 267, -55)
	dialog.Slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
		if selected and not dialog.initializing then
			dialog.Value:SetText(math.floor(value + 0.5) .. "%")
			SavePreview(selected, value / 100)
		end
	end, dialog)
	local reset = CreateFrame("Button", nil, dialog, "SharedButtonSmallTemplate")
	reset:SetSize(284, 24)
	reset:SetPoint("TOPLEFT", 18, -94)
	reset:SetText(HUD_EDIT_MODE_RESET_POSITION)
	reset:SetScript("OnClick", function()
		if not selected or not Active() or InCombatLockdown() then
			return
		end
		local layout = Model.Layout(ns.db, layoutKey)
		if layout then
			layout[selected.name] = nil
		end
		Apply(selected)
		RefreshPreview(selected)
		UpdateSlider()
	end)
	Label(dialog, L["Reset also restores the original scale."], "GameFontHighlightSmall", 18, -133)
	local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT")
	close:SetScript("OnClick", ClearSelection)
end

local function Enter()
	if not Active() or InCombatLockdown() or not manager:IsShown() then
		return
	end
	editing = true
	SyncLayouts()
	if not tabs then
		BuildEditor()
	end
	FitSheet()
	tabs:Show()
	ShowTab(1)
	for _, record in ipairs(records) do
		ShowPreview(record, record.checkbox:IsControlChecked())
	end
end

local function Install()
	if installed or not Active() or not EditModeManagerFrame then
		return
	end
	installed, manager = true, EditModeManagerFrame
	for _, window in ipairs(windows) do
		if window[3] ~= "AdventureGuideForever" or C_AddOns.DoesAddOnExist(window[3]) then
			local record = { name = window[1], label = window[2], addon = window[3], scale = 1, points = {} }
			records[#records + 1] = record
			Attach(record)
		end
	end
	SyncLayouts()
	-- The panel manager moves open windows as others open and close; put ours back after it.
	local function Moved()
		if Active() then
			Schedule()
		end
	end
	-- ShowUIPanel shows the window, then UpdateUIPanelPositions puts it where the game thinks it goes, all inside one
	-- call. Applying the shown windows on the way out of that call leaves the saved point in place before the window
	-- draws; Schedule() still runs for a placement the manager's private delegate makes later.
	local function PanelsMoved()
		if Active() then
			for _, record in ipairs(records) do
				local frame = record.frame
				if frame and frame:IsShown() then
					Apply(record)
				end
			end
		end
		Moved()
	end
	hooksecurefunc("ShowUIPanel", PanelsMoved)
	hooksecurefunc("HideUIPanel", PanelsMoved)
	hooksecurefunc("UpdateUIPanelPositions", PanelsMoved)
	EventRegistry:RegisterCallback("EditMode.Enter", Enter, Model)
	EventRegistry:RegisterCallback("EditMode.Exit", function()
		editing = false
		HideEditor()
		-- Leaving without saving puts the saved layout back.
		Moved()
	end, Model)
	manager:HookScript("OnHide", HideEditor)
	manager:HookScript("OnShow", function()
		if manager:IsEditModeActive() then
			Enter()
		end
	end)
	-- Selecting one of Blizzard's own systems, or opening a layout dialog, closes ours. Script hooks on its dialogs and
	-- events only: the manager's methods run through secure delegates, and hooksecurefunc on them taints Edit Mode.
	for _, blizzardDialog in ipairs({ EditModeSystemSettingsDialog, EditModeLayoutDialog, EditModeImportLayoutDialog }) do
		blizzardDialog:HookScript("OnShow", ClearSelection)
	end
	-- A renamed or deleted layout is saved, and SyncLayouts carries its windows over to the new name or drops them.
	ns.On("EDIT_MODE_LAYOUTS_UPDATED", Moved)
	EventRegistry:RegisterCallback("EditMode.SavedLayouts", function()
		if Active() then
			Schedule()
		end
	end, Model)
	RefreshAll()
	if manager:IsEditModeActive() then
		Enter()
	end
end

local wasActive = false
local function CheckState()
	local active = Active()
	if active then
		queue:Run("install", Install)
	end
	if active ~= wasActive then
		wasActive = active
		if not active then
			editing = false
			HideEditor()
		end
		queue:Run("state", function()
			if installed then
				if Active() then
					for _, record in ipairs(records) do
						Attach(record)
					end
				end
				RefreshAll()
				if Active() and manager:IsEditModeActive() then
					Enter()
				end
			end
		end)
	end
end

ns.Init(function()
	-- These are checks only until enabled and conflict-free; no Blizzard frames are hooked while off.
	hooksecurefunc(ns, "RefreshConflicts", CheckState)
	ns.OnSettingChanged("moveWindows", CheckState)
	-- Turning the gamepad UI on or off.
	ns.On("CVAR_UPDATE", function(cvar)
		if type(cvar) == "string" and cvar:lower():find("gamepad", 1, true) then
			CheckState()
		end
	end)
	ns.On("ADDON_LOADED", function()
		ns.RefreshConflicts()
		if Active() then
			queue:Run("addons", function()
				if Active() then
					Install()
					for _, record in ipairs(records) do
						Attach(record)
					end
					Schedule()
				end
			end)
		end
	end)
	local function GuideChanged()
		if Active() then
			queue:Run("guide", function()
				Install()
				for _, record in ipairs(records) do
					if record.name == "AdventureGuideForeverWindow" then
						Attach(record)
					end
				end
				Schedule()
			end)
		end
	end
	if not ns.isRetail then
		EventRegistry:RegisterCallback("AdventureGuideForever.WindowCreated", GuideChanged, Model)
		EventRegistry:RegisterCallback("AdventureGuideForever.WindowLayoutChanged", GuideChanged, Model)
	end
	ns.On("PLAYER_REGEN_DISABLED", HideEditor)
	ns.On("PLAYER_REGEN_ENABLED", function()
		queue:Flush()
		CheckState()
		if Active() and manager and manager:IsEditModeActive() then
			Enter()
		end
	end)
	ns.On("UI_SCALE_CHANGED", function()
		if Active() then
			Schedule()
		end
	end)
	ns.On("DISPLAY_SIZE_CHANGED", function()
		if Active() then
			Schedule()
		end
	end)
	CheckState()
end)
