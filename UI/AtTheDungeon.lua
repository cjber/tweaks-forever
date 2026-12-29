---@type string, TFNamespace
local ADDON, ns = ...

if ns.broken then
	return
end

local L = ns.L
local Art = ns.Art

-- The At the Dungeon panel: a companion to the Group Finder's Browse tab. It lists the listings from the game's
-- current search whose leader is at the dungeon or in its zone (Features/AtTheDungeon.lua), and names each member's
-- area in the tooltip. It is our own frame, anchored beside the game's; the Group Finder's Lua is never touched, only
-- its frames' scripts are hooked.

local KEY = "atTheDungeon"
local WIDTH, HEIGHT = 380, 470
local ROW_HEIGHT, VISIBLE = 46, 7

---@class TFAtTheDungeonPanel
local Panel = {
	rows = {}, ---@type TFAtTheDungeonRow[]
	entries = {}, ---@type TFAtTheDungeonListing[]
	total = 0,
	searched = false,
	offset = 0,
	selectedID = nil, ---@type integer?
	frame = nil, ---@type TFAtTheDungeonFrame?
	summary = nil, ---@type FontString
	empty = nil, ---@type FontString
	invite = nil, ---@type Button
	whisper = nil, ---@type Button
}
ns.AtTheDungeonPanel = Panel

---@return TFAtTheDungeonListing?
local function Selected()
	for _, entry in ipairs(Panel.entries) do
		if entry.id == Panel.selectedID then
			return entry
		end
	end
end

local function CanInvite()
	if ns.isRetail then
		return ns.Readable(C_PartyInfo.CanInvite()) == true
	end
	if not IsInGroup() then
		return true
	end
	return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")
end

local function InviteSelected()
	if ns.isRetail and (InCombatLockdown() or ns.ChatRestricted() or not CanInvite()) then
		return
	end
	local entry = Selected()
	local leader = entry and (entry.leader or entry.name)
	if entry and leader and not entry.hasSelf and entry.numMembers == 1 then
		C_PartyInfo.InviteUnit(leader)
	end
end

local function WhisperSelected()
	if ns.isRetail and ns.ChatRestricted() then
		return
	end
	local entry = Selected()
	local leader = entry and (entry.leader or entry.name)
	if leader then
		ChatFrameUtil.SendTell(leader)
	end
end

---@param row TFAtTheDungeonRow
local function ShowTooltip(row)
	local entry = row.entry
	if not entry then
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local color = RAID_CLASS_COLORS[entry.classFile or ""] or NORMAL_FONT_COLOR
	GameTooltip:AddLine(entry.name or entry.leader or "?", color.r, color.g, color.b)
	GameTooltip:AddLine(entry.dungeon .. " - " .. entry.area, 0.8, 0.8, 0.8, true)
	if #entry.members > 1 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L["Members"])
		for _, member in ipairs(entry.members) do
			GameTooltip:AddLine((member.name or "?") .. " - " .. (member.area or L["Location unknown"]), 1, 1, 1)
		end
	end
	GameTooltip:Show()
end

---@return TFAtTheDungeonFrame
local function Create()
	if Panel.frame then
		return Panel.frame
	end
	local frame = CreateFrame("Frame", nil, UIParent, "PortraitFrameTemplate") --[[@as TFAtTheDungeonFrame]]
	Panel.frame = frame
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetToplevel(true)
	frame:SetFrameStrata("DIALOG")
	frame:SetTitle(L["At the Dungeon"])
	local icon = C_AddOns.GetAddOnMetadata(ADDON, "X-Forever-Icon")
	if icon then
		frame:SetPortraitToAsset(icon)
	end
	frame.CloseButton:SetScript("OnClick", function()
		Panel.Hide()
	end)
	ns.EscapeCloses(frame)

	local summary = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	summary:SetPoint("TOPLEFT", 74, -34)
	summary:SetPoint("TOPRIGHT", -18, -34)
	summary:SetHeight(16)
	summary:SetJustifyH("LEFT")
	summary:SetWordWrap(false)
	Panel.summary = summary

	local inset = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
	inset:SetPoint("TOPLEFT", 18, -68)
	inset:SetPoint("BOTTOMRIGHT", -18, 46)
	inset:EnableMouseWheel(true)
	inset:SetScript("OnMouseWheel", function(_, delta)
		Panel.Scroll(delta)
	end)

	local empty = inset:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	empty:SetPoint("TOPLEFT", 14, -14)
	empty:SetPoint("TOPRIGHT", -14, -14)
	empty:SetJustifyH("LEFT")
	empty:SetWordWrap(true)
	Panel.empty = empty

	for index = 1, VISIBLE do
		local row = CreateFrame("Button", nil, inset) --[[@as TFAtTheDungeonRow]]
		row:SetPoint("TOPLEFT", 8, -10 - (index - 1) * ROW_HEIGHT)
		row:SetPoint("TOPRIGHT", -8, -10 - (index - 1) * ROW_HEIGHT)
		row:SetHeight(ROW_HEIGHT - 2)
		row.selected = Art.Selection(row)
		Art.Highlight(row)
		row.classIcon = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		row.classIcon:SetPoint("TOPLEFT", 4, -4)
		row.classIcon:SetSize(18, 16)
		row.classIcon:SetJustifyH("LEFT")
		row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		row.name:SetPoint("TOPLEFT", row.classIcon, "TOPRIGHT", 2, 0)
		row.name:SetPoint("RIGHT", -4, 0)
		row.name:SetHeight(16)
		row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false)
		row.info = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		row.info:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -3)
		row.info:SetPoint("RIGHT", -4, 0)
		row.info:SetHeight(14)
		row.info:SetJustifyH("LEFT")
		row.info:SetWordWrap(false)
		row:SetScript("OnClick", function()
			if row.entry then
				Panel.selectedID = row.entry.id
				Panel.Paint()
			end
		end)
		row:SetScript("OnEnter", ShowTooltip)
		row:SetScript("OnLeave", GameTooltip_Hide)
		Panel.rows[index] = row
	end

	local invite = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	invite:SetSize(130, 24)
	invite:SetPoint("BOTTOMLEFT", 22, 14)
	invite:SetText(L["Invite"])
	invite:SetScript("OnClick", InviteSelected)
	Panel.invite = invite

	local whisper = CreateFrame("Button", nil, frame, "SharedButtonSmallTemplate")
	whisper:SetSize(130, 24)
	whisper:SetPoint("LEFT", invite, "RIGHT", 8, 0)
	whisper:SetText(L["Whisper"])
	whisper:SetScript("OnClick", WhisperSelected)
	Panel.whisper = whisper

	return frame
end

-- Redraws the summary, the visible rows and the buttons from the current entries and selection.
function Panel.Paint()
	if not Panel.frame then
		return
	end
	local count = #Panel.entries
	if not Panel.searched then
		Panel.summary:SetText(L["No Group Finder results yet."])
		Panel.empty:SetText(
			ns.isRetail and L["Search Premade Groups to see who is at the dungeon."]
				or L["Search the Group Finder on the Browse tab to see who is at the dungeon."]
		)
	elseif count == 0 then
		Panel.summary:SetText(L["No one in this search is at the dungeon."])
		Panel.empty:SetText(L["Everyone in this search is elsewhere, or the game does not show where they are."])
	else
		Panel.summary:SetText(L["%d of %d listings at the dungeon"]:format(count, Panel.total))
	end
	Panel.empty:SetShown(count == 0)
	for index = 1, VISIBLE do
		local row = Panel.rows[index]
		local entry = Panel.entries[Panel.offset + index]
		row.entry = entry
		row:SetShown(entry ~= nil)
		if entry then
			local color = RAID_CLASS_COLORS[entry.classFile or ""] or NORMAL_FONT_COLOR
			-- The Group Finder's own class icons, square.
			local classIcon = entry.classFile and Art.Markup("groupfinder-icon-class-" .. entry.classFile:lower(), 14)
			row.classIcon:SetText(classIcon or "")
			local text = entry.name or entry.leader or "?"
			if type(entry.level) == "number" and entry.level > 0 then
				text = text .. "  " .. GRAY_FONT_COLOR:WrapTextInColorCode(tostring(entry.level))
			end
			row.name:SetText(text)
			row.name:SetTextColor(color.r, color.g, color.b)
			local info = entry.dungeon .. ", " .. entry.area
			if entry.numMembers > 1 then
				info = info .. " " .. L["(%d players)"]:format(entry.numMembers)
			end
			row.info:SetText(info)
			row.selected:SetShown(entry.id == Panel.selectedID)
		end
	end
	local selected = Selected()
	Panel.invite:SetEnabled(selected ~= nil and selected.numMembers == 1 and not selected.hasSelf and CanInvite())
	Panel.whisper:SetEnabled(selected ~= nil and (selected.leader or selected.name) ~= nil)
end

---@param delta number
function Panel.Scroll(delta)
	local limit = math.max(0, #Panel.entries - VISIBLE)
	Panel.offset = math.max(0, math.min(limit, Panel.offset - delta))
	Panel.Paint()
end

function Panel.Refresh()
	if not Panel.frame or not Panel.frame:IsShown() then
		return
	end
	local scan = ns.AtTheDungeon.Scan()
	Panel.entries, Panel.total, Panel.searched = scan.entries, scan.total, scan.searched
	Panel.offset = math.max(0, math.min(Panel.offset, #Panel.entries - VISIBLE))
	if not Selected() then
		Panel.selectedID = nil
	end
	Panel.Paint()
end

-- Beside the Group Finder when it is open, on whichever side has room; centred when shown on its own.
local function Finder()
	if ns.isRetail then
		return LFGListFrame, LFGListFrame and LFGListFrame.SearchPanel
	end
	return LFGParentFrame, LFGBrowseFrame
end

local function Anchor()
	local frame = Panel.frame --[[@as TFAtTheDungeonFrame]]
	frame:ClearAllPoints()
	local parent = Finder()
	if parent and parent:IsShown() then
		local right = parent:GetRight()
		if right and right + WIDTH + 16 <= UIParent:GetWidth() then
			frame:SetPoint("TOPLEFT", parent, "TOPRIGHT", 8, 0)
		else
			frame:SetPoint("TOPRIGHT", parent, "TOPLEFT", -8, 0)
		end
	else
		frame:SetPoint("CENTER")
	end
end

-- Shows the panel, or returns false while the feature is off.
---@return boolean
function Panel.Show()
	if not ns.Active(KEY) then
		return false
	end
	local frame = Create()
	Anchor()
	Panel.offset = 0
	frame:Show()
	Panel.Refresh()
	return true
end

function Panel.Hide()
	if Panel.frame and Panel.frame:IsShown() then
		Panel.frame:Hide()
		GameTooltip:Hide()
	end
end

-- Follows the Browse tab: shown beside it while it shows, hidden when the Group Finder closes or another tab opens.
-- A panel opened on its own by /tweaks dungeon stays while the Group Finder is closed.
local function Follow()
	local parent, browse = Finder()
	if
		ns.Active(KEY)
		and parent
		and parent:IsShown()
		and (browse == nil or browse:IsShown())
		and (not ns.isRetail or parent:IsVisible())
	then
		Panel.Show()
	else
		Panel.Hide()
	end
end

local function SettingChanged()
	if not ns.Active(KEY) then
		Panel.Hide()
	elseif Finder() and Finder():IsShown() then
		Follow()
	else
		Panel.Refresh()
	end
end

-- Search events come in bursts, one per result; the panel reads them all once, on the next frame.
local pending = false
local function RequestRefresh()
	if pending or not Panel.frame or not Panel.frame:IsShown() then
		return
	end
	pending = true
	C_Timer.After(0, function()
		pending = false
		Panel.Refresh()
	end)
end

local hooked = false
local function HookGroupFinder()
	local parent, browse = Finder()
	if hooked or parent == nil then
		return
	end
	hooked = true
	parent:HookScript("OnShow", Follow)
	parent:HookScript("OnHide", Panel.Hide)
	if browse then
		browse:HookScript("OnShow", Follow)
		browse:HookScript("OnHide", function()
			if parent:IsShown() then
				Panel.Hide()
			end
		end)
	end
	if parent:IsShown() then
		Follow()
	end
end

if ns.isRetail then
	ns.On("ADDON_RESTRICTION_STATE_CHANGED", function(kind)
		if kind == Enum.AddOnRestrictionType.Chat then
			RequestRefresh()
		end
	end)
end

ns.On("ADDON_LOADED", function(name)
	if name == "Blizzard_GroupFinder_VanillaStyle" or name == "Blizzard_GroupFinder" then
		HookGroupFinder()
	end
end)
for _, event in ipairs({
	"LFG_LIST_SEARCH_RESULTS_RECEIVED",
	"LFG_LIST_SEARCH_RESULT_UPDATED",
	"LFG_LIST_SEARCH_FAILED",
	"LFG_LIST_UPDATE_SEARCH_RESULTS",
	"LFG_LIST_SHOW_SEARCH",
	"LFG_LIST_ACTIVE_ENTRY_UPDATE",
}) do
	ns.On(event, RequestRefresh)
end

ns.Init(function()
	HookGroupFinder()
	ns.OnSettingChanged(KEY, SettingChanged)
	ns.OnSettingChanged("atTheDungeonZone", SettingChanged)
end)
