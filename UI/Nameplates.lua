---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

local KEY = "largerNameplates"

ns.Feature({
	key = KEY,
	category = "Interface",
	section = "Tooltips and nameplates",
	name = "Larger, clearer nameplates",
	tooltip = "Nameplates get a taller health bar in the retail frame, with the full name centred above it and the "
		.. "level, coloured by difficulty, after the name. Your target is outlined and the bars of the others are "
		.. "slightly darker. "
		.. "Casts show in a slimmer bar with the spell's icon and name inside it. Health numbers follow the game's "
		.. "Nameplates options. Switching this on or off takes effect after the next reload.",
	default = true,
	conflicts = {
		{ addon = "Plater" },
		{ addon = "Kui_Nameplates" },
		{ addon = "TidyPlates_ThreatPlates" },
		{ addon = "Platynator" },
		{ addon = "ElvUI" },
	},
})

-- Restyles Blizzard's own nameplate unit frames after Blizzard lays them out, from script hooks and events, with engine
-- setters (anchors, sizes, fonts, colours, alpha) and Blizzard's read-only getters. Nothing is written into Blizzard's
-- tables, so its nameplate code, which handles secret health and cast values, never runs tainted.
-- Forbidden nameplates (friendly units in instances) are never handed to addon code and keep Blizzard's look.
-- Blizzard reserves each plate's height from its own style's sizes; this layout is no taller than Forever's
-- default Thin style, 1 unit shorter, so plates stack as before. Sizes are at Medium and scale with the setting.
local HEALTH, CAST, GAP, NAME_GAP, HEALTH_TEXT = 16, 12, 2, 4, 11

-- Unit frames already hooked. They are pooled, so each is hooked once and reused for many units. Script hooks only:
-- hooksecurefunc on a unit frame's methods writes into Blizzard's frame, and its own calls then run tainted.
---@type table<NamePlateUnitFrame, true>
local styled = setmetatable({}, { __mode = "k" })

---@type table<NamePlateUnitFrame, Texture>
local focusBorders = setmetatable({}, { __mode = "k" })

---@type table<NamePlateUnitFrame, FontString>
local creatureLevels = setmetatable({}, { __mode = "k" })

-- Retail's PlayerLevelDiffFrame only covers players. Classic bars already have a LevelFrame.
---@param frame NamePlateUnitFrame
local function CreatureLevel(frame)
	local unit = frame.unit
	if not unit or ns.Readable(frame.LevelFrame:IsShown()) ~= false or ns.Readable(UnitIsPlayer(unit)) ~= false then
		return
	end
	local level = ns.Readable(UnitLevel(unit))
	local player = ns.Readable(UnitLevel("player"))
	if not level or level <= 0 or not player or player <= 0 then
		return
	end
	local label = creatureLevels[frame]
	if not label then
		label = frame:CreateFontString(nil, "OVERLAY", "SystemFont_NamePlate")
		label:SetPoint("BOTTOMLEFT", frame.name, "BOTTOMRIGHT", 4, 0)
		creatureLevels[frame] = label
	end
	local color = GetRelativeDifficultyColor(player, level)
	label:SetTextHeight(NamePlateSetupOptions.healthBarFontHeight)
	label:SetVertexColor(color.r, color.g, color.b)
	label:SetText(tostring(level))
	label:Show()
end

-- Retail's selection outline, which Blizzard switches off for the Classic style, white round the target and gold round
-- the focus, and its deselected overlay, which darkens the bar of every plate that is neither. Asks the game rather
-- than reading the frame's cached isTarget. In dungeons and raids UnitIsUnit answers with a secret boolean that addon
-- code cannot test, so each outline takes its own boolean. The overlay only follows the target there because addon
-- code cannot OR the two secret booleans.
---@param frame NamePlateUnitFrame
local function Highlight(frame)
	if ns.isRetail then
		return
	end -- Retail already draws target and focus outlines.
	local unit = frame.unit
	local bar = frame.HealthBarsContainer.healthBar
	local border = bar.selectedBorder
	local overlay = bar.deselectedOverlay
	local focusBorder = focusBorders[frame]
	if not unit then
		border:Hide()
		overlay:Hide()
		if focusBorder then
			focusBorder:SetAlpha(0)
		end
		return
	end
	local target, focus = UnitIsUnit(unit, "target"), UnitIsUnit(unit, "focus")
	border:SetVertexColor(1, 1, 1)
	border:Show()
	overlay:Show()
	if not canaccessvalue(target) or not canaccessvalue(focus) then
		if not focusBorder then
			-- The selected border is on OVERLAY at sublevel 0. White draws over gold when both are visible.
			focusBorder = bar:CreateTexture(nil, "OVERLAY", nil, -1)
			local atlas = NamePlateConstants.SELECTED_BORDER_ATLAS
			focusBorder:SetAtlas(atlas, TextureKitConstants.IgnoreAtlasSize) -- art-ok: matches the native border
			focusBorder:SetAllPoints(border)
			focusBorder:SetVertexColor(NORMAL_FONT_COLOR:GetRGB()) -- multi-value: r, g, b
			focusBorders[frame] = focusBorder
		end
		border:SetAlphaFromBoolean(target, 1, 0)
		focusBorder:SetAlphaFromBoolean(focus, 1, 0)
		overlay:SetAlphaFromBoolean(target, 0, 1)
		return
	end
	if focusBorder then
		focusBorder:SetAlpha(0)
	end
	if focus and not target then
		border:SetVertexColor(NORMAL_FONT_COLOR:GetRGB()) -- multi-value: r, g, b
	end
	border:SetAlpha((target or focus) and 1 or 0)
	overlay:SetAlpha((target or focus) and 0 or 1)
end

-- Retail's own bar art, as its default style lays it out: the cooldown-manager fill inside its bronze-rimmed trough,
-- in place of the Classic style's border.
---@param bar NamePlateHealthBar
local function HealthArt(bar)
	bar.barTexture:SetAtlas("UI-HUD-CoolDownManager-Bar") -- art-ok: a status bar's fill, stretched by design
	local trough = bar.bgTexture
	trough:ClearAllPoints()
	trough:SetAtlas("UI-HUD-CoolDownManager-Bar-BG") -- art-ok: a status bar's trough, stretched by design
	trough:SetDrawLayer("BACKGROUND")
	trough:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 3)
	trough:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 6, -6)
	local border = bar.selectedBorder
	border:ClearAllPoints()
	border:SetPoint("TOPLEFT", trough, "TOPLEFT", -1, 1)
	border:SetPoint("BOTTOMRIGHT", trough, "BOTTOMRIGHT", -3, 3)
end

---@param frame NamePlateUnitFrame
---@param scale number
local function CastBar(frame, scale)
	local container = frame.CastBarsContainer
	local cast = container.castBar
	container:SetHeight(CAST * scale)
	cast:ClearAllPoints()
	cast:SetPoint("TOPLEFT", container, "TOPLEFT")
	cast:SetPoint("TOPRIGHT", container, "TOPRIGHT")
	cast:SetHeight(CAST * scale)
	cast.Spark:SetHeight(CAST * scale)
	cast.Icon:ClearAllPoints()
	cast.Icon:SetPoint("LEFT", cast, "LEFT")
	cast.Icon:SetSize(CAST * scale, CAST * scale)
	-- Blizzard anchors the spell name to the icon's right, and the cast's target name after it; both stay inside.
	cast.Text:ClearAllPoints()
	cast.Text:SetPoint("LEFT", cast.Icon, "RIGHT", 3, 0)
end

---@param frame NamePlateUnitFrame
local function Layout(frame)
	if ns.isRetail then
		if not ns.Usable(frame) then
			return
		end
		-- Pooled plates may now belong to a player, a private unit or a name-only unit.
		local label = creatureLevels[frame]
		if label then
			label:Hide()
		end
	end
	local onlyName, widgets = frame:IsShowOnlyName(), frame.widgetsOnlyMode
	if ns.isRetail and not ns.ReadableArgs(onlyName, widgets, frame.unit) then
		return
	end
	if onlyName or widgets then
		return
	end
	local scale = NamePlateSetupOptions.verticalScale
	CastBar(frame, scale)

	local health = frame.HealthBarsContainer
	health:ClearAllPoints()
	health:SetPoint("BOTTOMLEFT", frame.CastBarsContainer, "TOPLEFT", 0, GAP * scale)
	health:SetPoint("BOTTOMRIGHT", frame.CastBarsContainer, "TOPRIGHT", 0, GAP * scale)
	health:SetHeight(HEALTH * scale)

	-- Blizzard's plain nameplate font: it notes an outline is harder to read outside the bar. Anchored at one point
	-- so the name is never cut short, however long.
	local name = frame.name
	name:SetFontObject("SystemFont_NamePlate")
	name:SetTextHeight(NamePlateSetupOptions.healthBarFontHeight)
	name:ClearAllPoints()
	name:SetJustifyH("CENTER")
	name:SetPoint("BOTTOM", health, "TOP", 0, NAME_GAP * scale)

	-- Blizzard's level box after the name, which colours the level by difficulty and shows a skull for ??, without
	-- its box.
	local level = frame.PlayerLevelDiffFrame
	level:ClearAllPoints()
	-- Bottom to bottom, not LEFT to RIGHT: UpdateAnchors reads this point's relativePoint and, on "RIGHT", anchors the
	-- name back to the level box, an anchor cycle that errors before this hook runs again.
	level:SetPoint("BOTTOMLEFT", name, "BOTTOMRIGHT", -4, 0)
	level:SetHeight(name:GetLineHeight())
	level.playerLevelDiffIcon:SetAlpha(0)
	if level.selectedBorder then
		level.selectedBorder:SetAlpha(0)
	end
	if ns.isRetail then
		CreatureLevel(frame)
	else
		-- Forever's Classic level would repeat the level after the name.
		frame.LevelFrame:SetAlpha(0)
	end

	-- Health percent and value, when the game's Nameplates options show them, inside the bar's right end.
	local bar = health.healthBar
	HealthArt(bar)
	for _, text in ipairs({ bar.Text, bar.RightText, bar.LeftText }) do
		text:ClearAllPoints()
		text:SetFontObject("SystemFont_NamePlate_Outlined")
		text:SetTextHeight(HEALTH_TEXT * scale)
	end
	bar.LeftText:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
	bar.RightText:SetPoint("RIGHT", bar.LeftText, "LEFT", -3, 0)
	bar.Text:SetPoint("RIGHT", bar.RightText, "LEFT", 2, 0)

	Highlight(frame)
end

-- After the frame's own handler: it redraws the outline for a new target or focus, and lays the plate out again
-- when the unit's faction changes (a player's plate can switch to name only).
---@param frame NamePlateUnitFrame
---@param event string
local function OnFrameEvent(frame, event)
	if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
		Highlight(frame)
	elseif event == "UNIT_FACTION" or (ns.isRetail and event == "UNIT_LEVEL") then
		Layout(frame)
	end
end

---@param frame NamePlateUnitFrame
local function Style(frame)
	if not styled[frame] then
		styled[frame] = true
		frame:HookScript("OnEvent", OnFrameEvent)
	end
	Layout(frame)
end

---@param frame NamePlateUnitFrame
local function Relayout(frame)
	if styled[frame] then
		Layout(frame)
	end
end

---@param plate NamePlateFrame?
---@return NamePlateUnitFrame?
local function UnitFrame(plate)
	if not plate or (ns.isRetail and not ns.Usable(plate)) then
		return
	end
	local frame = plate.UnitFrame
	if frame and (not ns.isRetail or ns.Usable(frame)) then
		return frame
	end
end

---@param fn fun(frame: NamePlateUnitFrame)
local function ForEachPlate(fn)
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local frame = UnitFrame(plate)
		if frame then
			fn(frame)
		end
	end
end

ns.Init(function()
	if not ns.Active(KEY) then
		return
	end
	-- After the driver's handler, which gives the plate its unit and lays it out, or lays every plate out again.
	NamePlateDriverFrame:HookScript("OnEvent", function(_, event, token)
		if event == "NAME_PLATE_UNIT_ADDED" then
			if ns.isRetail and not ns.Readable(token) then
				return
			end
			local frame = UnitFrame(C_NamePlate.GetNamePlateForUnit(token))
			if frame then
				Style(frame)
			end
		elseif event == "DISPLAY_SIZE_CHANGED" then
			ForEachPlate(Relayout)
		end
	end)
	-- Nameplate CVars reach the plates through callbacks run from another frame's handler, in no set order with
	-- this addon's, so lay them out once those have run.
	ns.On("CVAR_UPDATE", function()
		C_Timer.After(0, function()
			ForEachPlate(Relayout)
		end)
	end)
	ForEachPlate(Style)
end)
