---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L

ns.Feature({
	foreverOnly = true,
	key = "foreverQuests",
	category = "Quests and maps",
	section = "Quests",
	name = "Highlight new Forever quests",
	tooltip = "A soft gold background marks quests added in WoW: Forever in the quest log and quest text.",
	default = true,
	conflicts = { { addon = "ForeverQuestTint" }, { addon = "ForeverQuestTracker" } },
})
ns.Feature({
	key = "bulkAbandon",
	category = "Quests and maps",
	section = "Quests",
	name = "Abandon multiple quests",
	retailTooltip = "Choose quests in the log and confirm the selection. "
		.. "The batch stops if the game asks you to confirm removing items.",
	tooltip = "Adds an Abandon quests button to the quest log. Choose quests, then confirm once for the whole selection.",
	default = true,
})

---@class TFQuestLog
local Model = {}
ns.QuestLog = Model

---@class TFQuestLogEntry
---@field questID integer
---@field title string
---@field level number
---@field heading string The quest log's own heading: a zone, or a class, profession or other group

---@param a TFQuestLogEntry
---@param b TFQuestLogEntry
---@return boolean
local function LowestLevelFirst(a, b)
	if a.level ~= b.level then
		return a.level < b.level
	elseif a.heading ~= b.heading then
		return a.heading < b.heading
	elseif a.title ~= b.title then
		return a.title < b.title
	end
	return a.questID < b.questID
end

---@return TFQuestLogEntry[]
function Model.Entries()
	local entries = {} ---@type TFQuestLogEntry[]
	local heading = "" -- the log lists each heading before its quests
	for index = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(index)
		if info and info.isHeader then
			heading = info.title or ""
		elseif info and not info.isHidden and info.questID > 0 then
			entries[#entries + 1] = {
				questID = info.questID,
				title = info.title,
				level = C_QuestLog.GetQuestDifficultyLevel(info.questID) or 0,
				heading = heading,
			}
		end
	end
	table.sort(entries, LowestLevelFirst)
	return entries
end

---@param id integer
---@return boolean
function Model.CanAbandon(id)
	if
		ns.isRetail
		and (
			ns.QuestsSecured()
			or ns.Readable(C_CampaignInfo.IsCampaignQuest(id)) ~= false
			or ns.Readable(C_QuestLog.IsAccountQuest(id)) ~= false
		)
	then
		return false
	end
	return (C_QuestLog.GetLogIndexForQuestID(id) or 0) > 0
		and not C_QuestLog.IsQuestDisabledForSession(id)
		and C_QuestLog.CanAbandonQuest(id)
end

-- Snapshot IDs, never log indices: removing a quest changes every later index.
---@param entries TFQuestLogEntry[]
---@param selected table<integer, boolean>
---@return integer[] ids
---@return string[] titles The same quests, as the confirmation names them
function Model.Selection(entries, selected)
	local ids, titles = {}, {}
	for _, info in ipairs(entries) do
		if selected[info.questID] and Model.CanAbandon(info.questID) then
			ids[#ids + 1] = info.questID
			titles[#titles + 1] = ns.QuestTitle(info.questID, info.title)
		end
	end
	return ids, titles
end

---@param ids integer[]
function Model.Abandon(ids)
	if InCombatLockdown() then
		return
	end
	-- Both native confirmation dialogs act on the client's single pending quest.
	if ns.isRetail and (StaticPopup_Visible("ABANDON_QUEST") or StaticPopup_Visible("ABANDON_QUEST_WITH_ITEMS")) then
		return
	end
	local previous = C_QuestLog.GetSelectedQuest()
	for _, id in ipairs(ids) do
		if Model.CanAbandon(id) then
			C_QuestLog.SetSelectedQuest(id)
			C_QuestLog.SetAbandonQuest()
			if ns.isRetail then
				if ns.Readable(C_QuestLog.GetAbandonQuest()) ~= id then
					break
				end
				local items = C_QuestLog.GetAbandonQuestItems()
				if not ns.ReadableArgs(items) then
					break
				end
				if items and #items > 0 then
					-- Leave the item list and final decision to the game's own dialog.
					QuestMapQuestOptions_AbandonQuest(id)
					break
				end
			end
			C_QuestLog.AbandonQuest()
		end
	end
	if previous and (C_QuestLog.GetLogIndexForQuestID(previous) or 0) > 0 then
		C_QuestLog.SetSelectedQuest(previous)
	end
end

ns.Init(function()
	---@type table<Frame, Texture>
	local tints = {}
	---@param frame Frame?
	---@param id integer?
	local function Tint(frame, id)
		if not frame then
			return
		end
		local show = not ns.isRetail and ns.Active("foreverQuests") and id and ns.ForeverQuests[id]
		local texture = tints[frame]
		if show and not texture then
			texture = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
			texture:SetAllPoints()
			texture:SetColorTexture(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b, 0.08)
			tints[frame] = texture
		end
		if texture then
			texture:SetShown(not not show)
		end
	end
	local function RefreshTint()
		for _, texture in pairs(tints) do
			texture:Hide()
		end
		if QuestScrollFrame and QuestScrollFrame.titleFramePool then
			for button in QuestScrollFrame.titleFramePool:EnumerateActive() do
				Tint(button, button.questID)
			end
		end
		Tint(QuestMapFrame.DetailsFrame.ScrollFrame.Contents, QuestMapFrame.DetailsFrame.questID)
		Tint(QuestLogPopupDetailFrame, QuestLogPopupDetailFrame.questID)
		Tint(QuestFrameDetailPanel, QuestFrame:IsShown() and GetQuestID() or nil)
	end
	if not ns.isRetail then
		hooksecurefunc("QuestLogQuests_Update", RefreshTint)
		hooksecurefunc("QuestMapFrame_ShowQuestDetails", RefreshTint)
		QuestLogPopupDetailFrame:HookScript("OnShow", RefreshTint)
		QuestFrameDetailPanel:HookScript("OnShow", RefreshTint)
		ns.On("QUEST_DETAIL", function()
			C_Timer.After(0, RefreshTint)
		end)
		ns.OnSettingChanged("foreverQuests", RefreshTint)
	end

	local panel = CreateFrame("Frame", nil, UIParent, "BasicFrameTemplateWithInset")
	-- The template's CloseButton runs UIPanelCloseButton_OnClick, which closes it through HideUIPanel: that
	-- broadcast writes the gamepad frame bookkeeping under this addon's taint and blocks the client's next secure
	-- gamepad call. This panel is our own, so its button hides it directly, running the OnHide reset below like Cancel.
	panel.CloseButton:SetScript("OnClick", function()
		panel:Hide()
	end)
	panel:SetSize(380, 520)
	panel:SetPoint("CENTER")
	panel:SetFrameStrata("DIALOG")
	panel:Hide()
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOP", 0, -7)
	title:SetText(L["Abandon quests"])
	local selected, page = {}, 1
	local confirming = false
	local entries = {} ---@type TFQuestLogEntry[] as the last Refresh read them
	local rows = {} ---@type CheckButton[]
	local headings = {} ---@type FontString[]
	local PAGE_SIZE = 10
	local ROW_HEIGHT = 32 -- two lines of the small font, which is 15 high in Chinese
	local Refresh
	---@param text string
	---@param x number
	---@param y number
	---@param width number
	---@param click function
	local function Button(text, x, y, width, click)
		local button = CreateFrame("Button", nil, panel, "SharedButtonSmallTemplate")
		button:SetSize(width, 24)
		button:SetPoint("TOPLEFT", x, y)
		button:SetText(text)
		ns.FitButton(button, width)
		button:SetScript("OnClick", click)
		return button
	end
	local selectAll = Button(L["Select all"], 16, -34, 110, function()
		for _, info in ipairs(entries) do
			selected[info.questID] = Model.CanAbandon(info.questID)
		end
		confirming = false
		Refresh()
	end)
	local clear = Button(L["Clear selection"], 132, -34, 130, function()
		selected, confirming = {}, false
		Refresh()
	end)
	-- Beside Select all, however wide its label made it.
	clear:ClearAllPoints()
	clear:SetPoint("LEFT", selectAll, "RIGHT", 6, 0)
	local note = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", 18, -428)
	note:SetSize(344, 42)
	note:SetJustifyH("LEFT")
	local chosen = {} ---@type integer[] the selected quests that can be abandoned, as the last Refresh read them
	local abandon = Button(L["Abandon selected"], 16, -480, 210, function()
		-- Only the quests it opens with: one that can be abandoned again later must not join an open confirmation.
		selected, confirming = {}, true
		for _, id in ipairs(chosen) do
			selected[id] = true
		end
		Refresh()
	end)
	Button(L["Cancel"], 242, -480, 120, function()
		panel:Hide()
	end)
	local previous = Button(L["Previous"], 16, -394, 110, function()
		page = math.max(1, page - 1)
		Refresh()
	end)
	local nextPage = Button(L["Next"], 252, -394, 110, function()
		page = page + 1
		Refresh()
	end)
	local pages = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	pages:SetPoint("TOP", 0, -400)
	for index = 1, PAGE_SIZE do
		local row = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
		row:SetSize(26, 26)
		row:SetHitRectInsets(0, -312, -3, -3)
		row:SetPoint("TOPLEFT", 16, -64 - (index - 1) * ROW_HEIGHT)
		local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		label:SetPoint("BOTTOMLEFT", row, "RIGHT", 2, 0)
		label:SetWidth(310)
		label:SetJustifyH("LEFT")
		label:SetWordWrap(false)
		row:SetFontString(label)
		local heading = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		heading:SetPoint("TOPLEFT", row, "RIGHT", 2, 0)
		heading:SetWidth(310)
		heading:SetJustifyH("LEFT")
		heading:SetWordWrap(false)
		headings[index] = heading
		row:SetScript("OnClick", function()
			local info = entries[(page - 1) * PAGE_SIZE + index]
			if info then
				selected[info.questID] = row:GetChecked()
			end
			confirming = false
			Refresh()
		end)
		rows[index] = row
	end
	-- The confirmation is a dialog of its own over the checklist. A quest log update behind it leaves it open, naming
	-- and counting only the quests that Confirm abandon would still remove.
	local confirm = CreateFrame("Frame", nil, panel, "BasicFrameTemplateWithInset")
	confirm:SetFrameStrata("FULLSCREEN_DIALOG")
	-- Above Abandon selected and growing upward, so a double-click there never lands on Confirm abandon.
	confirm:SetPoint("BOTTOM", 0, 50)
	confirm:SetWidth(380)
	confirm:EnableMouse(true)
	confirm:Hide()
	local heading = confirm:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	heading:SetPoint("TOP", 0, -7)
	heading:SetText(L["Abandon quests"])
	local list = confirm:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	list:SetPoint("TOPLEFT", 18, -36)
	list:SetWidth(344)
	list:SetJustifyH("LEFT")
	local function Dismiss()
		confirming = false
		Refresh()
	end
	confirm.CloseButton:SetScript("OnClick", Dismiss)
	local accept = CreateFrame("Button", nil, confirm, "SharedButtonSmallTemplate")
	accept:SetSize(210, 24)
	accept:SetPoint("BOTTOMLEFT", 16, 14)
	accept:SetScript("OnClick", function()
		selected, confirming = {}, false
		Model.Abandon(chosen)
		Refresh()
	end)
	local decline = CreateFrame("Button", nil, confirm, "SharedButtonSmallTemplate")
	decline:SetSize(120, 24)
	decline:SetPoint("BOTTOMRIGHT", -16, 14)
	decline:SetText(L["Cancel"])
	ns.FitButton(decline, 120)
	decline:SetScript("OnClick", Dismiss)
	---@param titles string[]
	local function RefreshConfirm(titles)
		confirming = confirming and #chosen > 0 and not InCombatLockdown()
		if not confirming then
			confirm:Hide()
			return
		end
		list:SetText(
			L["Abandon these quests? Their progress and associated quest items will be lost."]
				.. "\n\n"
				.. table.concat(titles, "\n")
		)
		accept:SetText(L["Confirm abandon (%d)"]:format(#chosen))
		ns.FitButton(accept, 210)
		confirm:SetHeight(list:GetStringHeight() + 90)
		confirm:Show()
	end
	Refresh = function()
		entries = Model.Entries()
		local count = math.max(1, math.ceil(#entries / PAGE_SIZE))
		page = math.min(page, count)
		pages:SetText(PAGE_NUMBER_WITH_MAX:format(page, count))
		previous:SetEnabled(page > 1)
		nextPage:SetEnabled(page < count)
		for index, row in ipairs(rows) do
			local info = entries[(page - 1) * PAGE_SIZE + index]
			row:SetShown(info ~= nil)
			if info then
				row:SetText(ns.QuestTitle(info.questID, info.title))
				headings[index]:SetText(info.heading)
				row:SetChecked(not not selected[info.questID])
				row:SetEnabled(not InCombatLockdown() and Model.CanAbandon(info.questID))
				Tint(row, info.questID)
			end
		end
		local titles
		chosen, titles = Model.Selection(entries, selected)
		abandon:SetEnabled(#chosen > 0 and not InCombatLockdown())
		abandon:SetText(L["Abandon selected (%d)"]:format(#chosen))
		ns.FitButton(abandon, 210)
		note:SetText(L["Choose quests to abandon. Nothing is removed until you confirm."])
		RefreshConfirm(titles)
	end
	panel:SetScript("OnHide", function()
		selected, confirming, page = {}, false, 1
		confirm:Hide()
	end)
	panel:SetScript("OnShow", Refresh)
	-- The quest log puts its search box above the list, in a header band it keeps clear. Reserve a matching footer
	-- band below the list: the list stops short of the panel's bottom, its frame art reaches back over the band,
	-- and the button sits in it, so it never covers a quest's objectives. Parented to the list itself, which the
	-- world map hides while a quest's details are shown: the button goes with it, rather than sitting over the
	-- details page.
	local FOOTER = 34 -- the footer band: the button's 22 high plus 4 below it and 8 clear of the list
	local open = CreateFrame("Button", nil, QuestScrollFrame, "SharedButtonSmallTemplate")
	open:SetFrameLevel(QuestScrollFrame:GetFrameLevel() + 1)
	open:SetSize(140, 22)
	open:SetPoint("BOTTOMLEFT", QuestScrollFrame, "BOTTOMLEFT", 6, -(FOOTER - 4))
	open:SetText(L["Abandon quests"])
	ns.FitButton(open, 140)
	open:SetScript("OnClick", function()
		panel:SetShown(not panel:IsShown())
	end)
	local function Setting()
		local active = ns.Active("bulkAbandon")
		QuestScrollFrame:SetPoint("BOTTOMRIGHT", 0, active and FOOTER or 0)
		local border = QuestScrollFrame.BorderFrame
		if border then
			-- The border belongs to the list, so it would stop above the reserved band: put its bottom back at the
			-- panel's edge, where the game draws it when the list fills the panel.
			border:SetPoint("BOTTOMRIGHT", QuestScrollFrame, "BOTTOMRIGHT", 3, -6 - (active and FOOTER or 0))
			-- Its bottom shadow fades the list's last row, not the footer: keep it at the list's edge.
			if border.Shadow then
				border.Shadow:SetPoint("BOTTOM", border, "BOTTOM", 0, 4 + (active and FOOTER or 0))
			end
		end
		open:SetShown(active)
		if not active then
			panel:Hide()
		end
	end
	ns.OnSettingChanged("bulkAbandon", Setting)
	for _, event in ipairs({ "QUEST_LOG_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
		ns.On(event, function()
			if panel:IsShown() then
				Refresh()
			end
		end)
	end
	Setting()
	if not ns.isRetail then
		RefreshTint()
	end
end)
