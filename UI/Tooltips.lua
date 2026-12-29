---@type string, TFNamespace
local addonName, ns = ...

if ns.broken then
	return
end

local KEY, STYLE = "retailTooltips", "tooltipStyle"

ns.Feature({
	key = KEY,
	category = "Interface",
	section = "Tooltips and nameplates",
	name = "Modern tooltips",
	retailTooltip = "Give tooltips a thin border and show health inside when the game shares it.",
	tooltip = "Tooltips get a thin grey border with rounded corners in place of the beige one. A player's name "
		.. "is in their class colour with their race and class on one line, and a unit's health bar sits inside "
		.. "its tooltip, with the health as numbers for players and as a percentage for others.",
	default = true,
	conflicts = {
		{ addon = "Aurora" },
		{ addon = "ElvUI" },
		{ addon = "TinyTooltip" },
		{ addon = "TipTac" },
		{
			addon = "Leatrix_Plus",
			when = function()
				return LeaPlusDB and LeaPlusDB.TipModEnable == "On"
			end,
		},
	},
})

ns.Feature({
	key = STYLE,
	category = "Interface",
	section = "Tooltips and nameplates",
	name = "Tooltip style",
	retailTooltip = "Choose charcoal or translucent navy tooltips.",
	tooltip = "Modern is a neutral charcoal that keeps the text crisp over any scenery. Retail is the retail "
		.. "game's navy, a little see-through. Forever keeps the game's own beige border.",
	default = "modern",
	options = {
		{ "modern", "Modern" },
		{ "retail", "Retail" },
		not ns.isRetail and { "forever", "Forever" } or nil,
	},
	parent = KEY,
})

-- WoW: Forever resolves the Tooltip-NineSlice atlases to its own beige art. The whole tooltip is drawn instead from
-- media/TooltipBorder<Style>.tga (tools/tooltip_border.py): the line and the background inside it, cut into all nine
-- pieces, Center included, with 7-unit corners and a 2-unit middle the edges and Center stretch. Blizzard's own
-- Center starts 3 units in, exactly where the line ends; two textures placed separately and meeting edge to edge
-- open a gap on whichever side a sub-pixel falls the wrong way, so the background comes from the same file.
local FILES = {
	modern = "Interface\\AddOns\\" .. addonName .. "\\media\\TooltipBorderModern",
	retail = "Interface\\AddOns\\" .. addonName .. "\\media\\TooltipBorderRetail",
}
local PIECES = { -- [piece] = { left, right, top, bottom } in sixteenths of the file
	TopLeftCorner = { 0, 7, 0, 7 },
	TopRightCorner = { 9, 16, 0, 7 },
	BottomLeftCorner = { 0, 7, 9, 16 },
	BottomRightCorner = { 9, 16, 9, 16 },
	TopEdge = { 7, 9, 0, 7 },
	BottomEdge = { 7, 9, 9, 16 },
	LeftEdge = { 0, 7, 7, 9 },
	RightEdge = { 9, 16, 7, 9 },
	Center = { 7, 9, 7, 9 },
}
-- The NineSlice layouts drawn with that border.
local LAYOUTS = { TooltipDefaultLayout = true, TooltipDefaultDarkLayout = true }
local GUILD = { 0.6, 0.6, 0.6 }

---@class TFTooltips
local Model = {}
ns.Tooltips = Model

-- The health bar sits this far in from the tooltip's sides and bottom, is this tall, and sits this far below the
-- last line. The tooltip's own margin under its lines is 10, so PADDING is the extra room the bar and its gap need.
-- The track under the fill is the bar's colour at this shade.
local EDGE, BOTTOM, HEIGHT, GAP = 10, 11, 10, 10
local PADDING = BOTTOM + HEIGHT + GAP - 10
local TRACK_SHADE = 0.3
-- The width Blizzard gives a tooltip that carries a status bar (GameTooltip_ShowStatusBar), so a short name such
-- as "Deer" still leaves the bar and its text room.
local MIN_WIDTH = 140
local OBJECT = { 0, 0.6, 0.1 }
-- Room at the top of a comparison tooltip for its "Equipped" header.
local HEADER = 16

-- Taint: only engine calls on the NineSlice's own textures, from a hooksecurefunc hook after Blizzard styled it.
-- Every restyle puts Blizzard's atlases, Center's anchors and its colour back, so there is nothing to undo.
---@param file string
local function Paint(tooltip, file)
	local frame = tooltip.NineSlice
	for name, piece in pairs(PIECES) do
		local texture = frame[name]
		texture:SetTexture(file) -- art-ok: a nine-slice piece, its coordinates set below
		-- The atlases tile; the file stretches. Tiling first, as NineSliceUtil does, then the coordinates.
		texture:SetHorizTile(false)
		texture:SetVertTile(false)
		texture:SetTexCoord(piece[1] / 16, piece[2] / 16, piece[3] / 16, piece[4] / 16)
		-- The file's colours are final; this clears SetCenterColor's tint.
		texture:SetVertexColor(1, 1, 1)
	end
	-- Center fills the middle between the corners, where the file's middle is background only.
	local center = frame.Center
	center:ClearAllPoints()
	center:SetPoint("TOPLEFT", frame.TopLeftCorner, "BOTTOMRIGHT")
	center:SetPoint("BOTTOMRIGHT", frame.BottomRightCorner, "TOPLEFT")
end

local function Restyle(tooltip, style)
	-- Forever's own style is Blizzard's, which it has just drawn.
	local file = FILES[ns.db[STYLE]]
	if
		file
		and ns.Active(KEY)
		and LAYOUTS[style and style.layoutType or "TooltipDefaultLayout"]
		-- An embedded tooltip hides its border.
		and tooltip.NineSlice:IsShown()
	then
		Paint(tooltip, file)
	end
end

-- A tooltip takes its style as it hides, so a hidden one already wears the old style for its next show: redraw
-- those now, Forever's with Blizzard's own default layout and colour. A shown one takes the new style as it hides.
local function Repaint(tooltips)
	for _, tooltip in ipairs(tooltips) do
		if not tooltip:IsShown() and tooltip.NineSlice:IsShown() then
			if FILES[ns.db[STYLE]] then
				Restyle(tooltip)
			else
				NineSliceUtil.ApplyLayout(tooltip.NineSlice, NineSliceUtil.GetLayout("TooltipDefaultLayout"))
				local r, g, b = TOOLTIP_DEFAULT_BACKGROUND_COLOR:GetRGB()
				tooltip.NineSlice:SetCenterColor(r, g, b, 1)
			end
		end
	end
end

-- The game's cooldown bar, UI-HUD-CoolDownManager-Bar: 124 by 10 units native, and the cooldown manager keeps it
-- 10 tall while varying only its width, so the art stretches along the bar alone. It fills the bar (StatusBar
-- textures take an atlas name) and, at TRACK_SHADE, is the track under it.
local BAR = "UI-HUD-CoolDownManager-Bar"

local function HealthBarArt(bar)
	local track = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
	-- art-ok: the cooldown bar's own 10 units tall, stretched along the bar alone by design
	track:SetAtlas(BAR)
	track:SetAllPoints()
	-- The Arial Narrow outline Blizzard puts on its own bars' numbers (the profession rank bar, retail's damage meter).
	local text = bar:CreateFontString(nil, "OVERLAY", "Number12FontOutline")
	text:SetPoint("CENTER")
	return { track, text }, track, text
end

local function HealthBarStyle(tooltip, bar, art, Update, Fit)
	local function Style()
		local retail = ns.Active(KEY)
		bar:ClearAllPoints()
		if retail then
			bar:SetPoint("BOTTOMLEFT", EDGE, BOTTOM)
			bar:SetPoint("BOTTOMRIGHT", -EDGE, BOTTOM)
			bar:SetHeight(HEIGHT)
			bar:SetStatusBarTexture(BAR)
		else
			-- GameTooltip.xml's own placement and art.
			bar:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", 2, -1)
			bar:SetPoint("TOPRIGHT", tooltip, "BOTTOMRIGHT", -2, -1)
			bar:SetHeight(HEIGHT)
			bar:SetStatusBarTexture(BAR)
			bar:SetStatusBarColor(0, 1, 0)
		end
		for _, region in ipairs(art) do
			region:SetShown(retail)
		end
		Update()
		Fit()
	end

	return Style
end

-- The unit health bar Blizzard hangs under GameTooltip, moved inside it. Blizzard still watches the unit and sets the
-- bar's value, which can be secret; this file never reads it. It only anchors, sizes, textures and colours the bar
-- (engine calls) and adds a track and text of its own.
local function HealthBar()
	local tooltip = GameTooltip
	local bar = tooltip.StatusBar
	local art, track, text = HealthBarArt(bar)
	-- The unit shown, as the token the tooltip was given, whether it is a player, and the bar's colour.
	local unit, player
	local r, g, b = OBJECT[1], OBJECT[2], OBJECT[3]

	local function Update()
		if not ns.Active(KEY) then
			return
		end
		bar:SetStatusBarColor(r, g, b)
		track:SetVertexColor(r * TRACK_SHADE, g * TRACK_SHADE, b * TRACK_SHADE)
		-- UnitHealth may always return a secret, UnitHealthMax does for units that aren't player-controlled, and
		-- UnitHealthPercent does whenever its inputs are. Each goes straight to an API documented to take secrets
		-- (BreakUpLargeNumbers, SetFormattedText): no arithmetic or comparison on any of them. The percentage is
		-- scaled to 0-100 by Blizzard's curve inside UnitHealthPercent.
		if not unit or not ns.Readable(UnitExists(unit)) or (ns.isRetail and player == nil) then
			text:Hide()
			return
		end
		if player then
			local current, maximum = UnitHealth(unit), UnitHealthMax(unit)
			if ns.isRetail and not ns.ReadableArgs(current, maximum) then
				text:Hide()
				return
			end
			text:SetFormattedText("%s / %s", BreakUpLargeNumbers(current), BreakUpLargeNumbers(maximum))
		else
			-- ScaleTo100 is numeric; the API's return union also covers colour curves.
			local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100) --[[@as number]]
			if ns.isRetail and not ns.Readable(percent) then
				text:Hide()
				return
			end
			text:SetFormattedText("%.0f%%", percent)
		end
		text:Show()
	end

	-- Whether this file set the tooltip's minimum width, so it only ever clears its own.
	local widened = false
	local function Widen(wide)
		if wide or widened then
			tooltip:SetMinimumWidth(wide and MIN_WIDTH or 0)
		end
		widened = wide
	end

	-- Room under the last line for the bar, made with the tooltip's padding, which GameTooltip clears as it shows,
	-- and a minimum width so the bar never shrinks to a short name.
	local function Fit()
		local wide = ns.Active(KEY) and bar:IsShown()
		if wide then
			local right, _, left, top = tooltip:GetPadding()
			tooltip:SetPadding(right, PADDING, left, top)
		end
		Widen(wide)
	end

	local Style = HealthBarStyle(tooltip, bar, art, Update, Fit)

	-- The token comes from the tooltip's caller, or is the mouseover for a world tooltip, never from the tooltip's
	-- GUID: UnitTokenFromGUID returns a secret token for an NPC under addon restrictions, and no unit API takes one
	-- from addon code. Players take their class colour, others the colour of their reaction, as the name above does.
	-- A health bar with no unit is a destructible object's, and so is one whose colour comes back with a secret
	-- channel: UnitClass is secret while the unit's identity is restricted, and GetClassColor takes that secret from
	-- addon code and answers a secret colour. The track's shade is arithmetic on it, and the bar is Blizzard's, which
	-- a secret colour would mark secret.
	local function Watch(token)
		token = ns.Readable(token)
		unit = token and ns.Readable(UnitExists(token)) and token or nil
		if unit then
			player = ns.Readable(UnitIsPlayer(unit))
		else
			player = nil
		end
		r, g, b = OBJECT[1], OBJECT[2], OBJECT[3]
		local color
		if player then
			-- UnitClass also returns the class ID, which GetClassColor would take as its tint colour.
			local _, classFile = UnitClass(unit)
			if not ns.isRetail or ns.Readable(classFile) then
				color = C_ClassColor.GetClassColor(classFile)
			end
		elseif unit then
			color = FACTION_BAR_COLORS[ns.Readable(UnitReaction(unit, "player")) or 0]
		end
		if color and ns.Readable(color.r) and ns.Readable(color.g) and ns.Readable(color.b) then
			r, g, b = color.r, color.g, color.b
		end
		Update()
		Fit()
	end

	ns.OnTooltip(Enum.TooltipDataType.Unit, { GetUnit = true, GetWorldCursor = true }, function(_, getter, token)
		Watch(getter == "GetUnit" and token or "mouseover")
	end)
	-- Blizzard colours the bar green on every change.
	bar:HookScript("OnValueChanged", Update)
	bar:HookScript("OnShow", Fit)
	bar:HookScript("OnHide", function()
		if ns.Active(KEY) and tooltip:IsShown() then
			local right, _, left, top = tooltip:GetPadding()
			tooltip:SetPadding(right, 0, left, top)
		end
		Widen(false)
	end)
	tooltip:HookScript("OnShow", Fit)
	return Style
end

-- The unit's level as its level line writes it, "??" for one far above you, read from the token the tooltip was
-- given (GetPlayerInfoByGUID has no level). Nil when there is no token or the level cannot be read.
---@param tooltip GameTooltip
---@return string?
local function LevelText(tooltip)
	local info = tooltip:GetProcessingTooltipInfo()
	local token = info
		and (
			info.getterName == "GetUnit" and info.getterArgs and info.getterArgs[1]
			or info.getterName == "GetWorldCursor" and "mouseover"
		)
	if type(token) ~= "string" or not UnitExists(token) then
		return nil
	end
	local level = UnitLevel(token)
	if not canaccessvalue(level) or type(level) ~= "number" then
		return nil
	end
	return level > 0 and tostring(level) or "??"
end

-- The level line names the race and holds the level as a word of its own, so a guild whose name holds a race
-- word ("Night Elf Lovers") is never taken for it. Without a level, the race alone has to do.
---@param text string
---@param race string
---@param level string?
---@return boolean
function Model.IsLevelLine(text, race, level)
	if not text:find(race, 1, true) then
		return false
	end
	return not level or (" " .. text .. " "):find(" " .. level .. " ", 1, true) ~= nil
end

-- A player's lines as the retail game writes them: the name in the class colour, the guild in brackets, race and
-- class on the level line, and the faction in its colour. Forever gives the class a line of its own; a line
-- pre-call drops it before it is added, which Blizzard's TooltipDataProcessor allows insecure callers, and the
-- post-call edits GameTooltip's own left-line font strings in place with SetText and SetTextColor.
--
-- Secret values: only a player's tooltip is touched. GetPlayerInfoByGUID takes a secret GUID from addon code and
-- returns nothing for a unit that isn't a player, but for a player whose identity is restricted its class and race
-- come back secret, and so do the tooltip's lines. Such a player's lines, a line whose text is secret, and an
-- NPC's lines are left exactly as Blizzard wrote them.
local function UnitLines()
	-- The player tooltip being built: its data, class and race, level, whether the level line has gone by, and
	-- whether the class line was dropped.
	local building, className, classFile, race, level, passed, dropped

	TooltipDataProcessor.AddTooltipPreCall(Enum.TooltipDataType.Unit, function(tooltip, data)
		if tooltip ~= GameTooltip or not ns.Usable(tooltip) or not ns.Active(KEY) then
			building = nil
			return
		end
		building = nil
		-- secret-ok: GetPlayerInfoByGUID takes a secret GUID; what it returns is read only once readable (below)
		className, classFile, race = GetPlayerInfoByGUID(data.guid)
		level = LevelText(tooltip)
		if ns.Readable(className) and ns.Readable(classFile) and ns.Readable(race) then
			building, passed, dropped = data, false, false
		end
	end)

	TooltipDataProcessor.AddLinePreCall(TooltipDataProcessor.AllTypes, function(tooltip, line)
		if not building or tooltip ~= GameTooltip or dropped or not ns.Usable(tooltip) then
			return
		end
		local info = tooltip:GetProcessingTooltipInfo()
		if not info or info.tooltipData ~= building then
			return
		end
		-- A secret line is neither the level line nor the class line.
		local text = ns.Readable(line.leftText)
		if type(text) ~= "string" then
			return
		end
		if not passed then
			passed = Model.IsLevelLine(text, race, level)
		elseif text == className and not line.rightText then
			dropped = true
			return true
		end
	end)

	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
		if not building or data ~= building or not ns.Usable(tooltip) then
			if data == building then
				building = nil
			end
			return
		end
		building = nil
		local color = C_ClassColor.GetClassColor(classFile)
		if color then
			_G.GameTooltipTextLeft1:SetTextColor(color.r, color.g, color.b)
		end
		local levelLine
		for i = 2, tooltip:NumLines() do
			local line = _G["GameTooltipTextLeft" .. i]
			local text = line:GetText()
			-- A line's text may be secret; nothing past it is read.
			if not canaccessvalue(text) or not text then
				break
			end
			if not levelLine and Model.IsLevelLine(text, race, level) then
				levelLine = i
				if dropped and not text:find(className, 1, true) then
					local _, stop = text:find(race, 1, true)
					line:SetText(text:sub(1, stop) .. " " .. className .. text:sub(stop + 1))
				end
			elseif levelLine and (text == FACTION_ALLIANCE or text == FACTION_HORDE) then
				local factionColor = PLAYER_FACTION_COLORS[text == FACTION_ALLIANCE and 1 or 0]
				line:SetTextColor(factionColor.r, factionColor.g, factionColor.b)
			end
		end
		-- One line between the name and the level line is the guild.
		if levelLine == 3 then
			local line = _G.GameTooltipTextLeft2
			local text = line:GetText()
			if canaccessvalue(text) and text and text:sub(1, 1) ~= "<" then
				line:SetText("<" .. text .. ">")
			end
			line:SetTextColor(GUILD[1], GUILD[2], GUILD[3])
		end
	end)
end

-- A comparison tooltip's "Equipped" header, moved from the tab above the tooltip to a grey line inside its top,
-- with room made by the tooltip's top padding. Blizzard shows the header before it adds the item's lines, sets its
-- text and width each time, and hides it when the tooltip clears; it never sets the label's colour or anchors.
local function CompareHeader(tooltip)
	local header = tooltip.CompareHeader
	local label = header.Label
	local tab
	for _, region in ipairs({ header:GetRegions() }) do
		if region:IsObjectType("Texture") then
			tab = region
		end
	end
	local below = header:GetFrameLevel() - tooltip:GetFrameLevel()

	local function Pad(top)
		local right, bottom, left = tooltip:GetPadding()
		tooltip:SetPadding(right, bottom, left, top)
	end

	local function Fit()
		if ns.Active(KEY) and header:IsShown() then
			-- The tooltip's background shares its frame level; the label has to draw above it.
			header:SetFrameLevel(tooltip:GetFrameLevel() + 1)
			Pad(HEADER)
		end
	end

	local function Style()
		local retail = ns.Active(KEY)
		label:ClearAllPoints()
		if retail then
			label:SetPoint("TOPLEFT", tooltip, "TOPLEFT", 10, -10)
			label:SetTextColor(GRAY_FONT_COLOR.r, GRAY_FONT_COLOR.g, GRAY_FONT_COLOR.b)
			Fit()
		else
			label:SetPoint("CENTER")
			label:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
			header:SetFrameLevel(tooltip:GetFrameLevel() + below)
			if header:IsShown() then
				Pad(0)
			end
		end
		tab:SetShown(not retail)
	end

	header:HookScript("OnShow", Fit)
	tooltip:HookScript("OnShow", Fit)
	header:HookScript("OnHide", function()
		if ns.Active(KEY) then
			Pad(0)
		end
	end)
	return Style
end

ns.Init(function()
	-- Blizzard restyles a tooltip every time it hides, so turning the setting off or on shows on the next one.
	hooksecurefunc("SharedTooltip_SetBackdropStyle", Restyle)
	local styles = { HealthBar() }
	-- These were styled on load, before the hook, and could be shown before they first hide.
	local tooltips = {
		GameTooltip,
		ItemRefTooltip,
		ShoppingTooltip1,
		ShoppingTooltip2,
		ItemRefShoppingTooltip1,
		ItemRefShoppingTooltip2,
	}
	for _, tooltip in ipairs(tooltips) do
		Restyle(tooltip)
		if tooltip.CompareHeader then
			styles[#styles + 1] = CompareHeader(tooltip)
		end
	end
	if not ns.isRetail then
		UnitLines()
	end
	local function Style()
		for _, style in ipairs(styles) do
			style()
		end
	end
	ns.OnSettingChanged(KEY, Style)
	ns.OnSettingChanged(STYLE, function()
		Repaint(tooltips)
	end)
	Style()
end)
