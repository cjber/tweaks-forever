---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

ns.Feature({
	key = "combinedReagents",
	category = "Bags and vendors",
	section = "Bags",
	name = "Reagent bag in combined bag",
	tooltip = "With Combine Bags on, the reagent bag's slots sit at the bottom of the combined bag, tinted green "
		.. "under a thin rule, instead of in a small window beside it, and the backpack key opens and closes both. "
		.. "Opened on its own from the bag bar, it keeps its own window.",
	default = true,
	conflicts = {
		{ addon = "AdiBags" },
		{ addon = "ArkInventory" },
		{ addon = "Baganator" },
		{ addon = "Bagnon" },
		{ addon = "BetterBags" },
	},
})

-- The reagent bag's part of the combined bag's layout (CombinedBag.lua), which calls Reserve, then Placed.
---@class TFReagents
local Model = {}
ns.Reagents = Model

local Bag = ns.CombinedBag
local ITEM, STEP, ORIGIN_Y, GAP, MIN_SCALE = Bag.ITEM, Bag.STEP, Bag.ORIGIN_Y, Bag.GAP, Bag.MIN_SCALE

-- Rows the reagent bag takes at the bottom of the combined bag.
---@param slots integer
---@param columns integer
---@return integer
local function Rows(slots, columns)
	return math.ceil(slots / columns)
end

-- A reagent slot's column counted from the right and height above the money frame: slot 1 at the top left, read
-- left to right like the gear sections, the last row resting on the money frame where Blizzard's grid starts.
---@param slot integer
---@param slots integer
---@param columns integer
---@return integer, number
local function Place(slot, slots, columns)
	local index = slot - 1
	local row = math.floor(index / columns)
	return columns - 1 - index % columns, ORIGIN_Y + (Rows(slots, columns) - 1 - row) * STEP
end

-- Taint: the reagent bag keeps Blizzard's own window and item buttons, opened and closed only by Blizzard's code, so
-- a click on a reagent runs the same untouched path as in its own window. This file never writes a Blizzard table
-- field or calls a Blizzard function that opens, closes or fills a bag; it moves, reparents, fades and hides frames,
-- which are engine calls, not Lua state, from the bag's layout (CombinedBag.lua) and an EventRegistry callback.
---@type ContainerFrameCombinedBags, ContainerFrameTemplate
local bag, reagents
---@type Texture
local rule
-- [item button] = the combined bag's slot art, tinted green so empty reagent slots read as the reagent bag's.
local backgrounds = {}
-- The reagent window's border, background, portrait, title and buttons, faded while it sits in the combined bag.
local chrome
-- Where the reagent window came from, to put it back as it was.
local home, strata, level, mouse
-- The window's point and scale, and each of its buttons' points, as Blizzard last set them.
local window, points = nil, {}
local folded = false

local function Wanted()
	return ns.Active("combinedReagents")
		and not InputUtil.IsGamepadUIEnabled()
		and bag:IsShown()
		and reagents:IsShown()
		and ContainerFrame_IsReagentBag(reagents:GetBagID())
end

local function Chrome()
	if not chrome then
		chrome = {}
		for _, child in ipairs({ reagents:GetChildren() }) do
			-- Item buttons carry the container item mixin; everything else is the window around them.
			local item = child --[[@as TFBagChild]]
			if not item.GetSlotAndBagID then
				chrome[#chrome + 1] = { object = child, alpha = child:GetAlpha(), mouse = child:IsMouseEnabled() }
			end
		end
		for _, region in ipairs({ reagents:GetRegions() }) do
			chrome[#chrome + 1] = { object = region, alpha = region:GetAlpha() }
		end
	end
	return chrome
end

---@param button ContainerFrameItemButtonTemplate
---@return Texture
local function Background(button)
	if not backgrounds[button] then
		-- The template that used to supply this art (ItemSlotBackgroundCombinedBagsTemplate) is Mainline only, so
		-- the Forever client cannot inherit it: the slot background is the client's own empty bag slot atlas.
		local texture = button:CreateTexture(nil, "BACKGROUND", nil, -6)
		-- art-ok: a square bag slot background on a square slot
		texture:SetAtlas("bags-item-slot64")
		texture:SetAllPoints()
		texture:SetVertexColor(0.6, 0.9, 0.6)
		backgrounds[button] = texture
	end
	return backgrounds[button]
end

-- Both are open and visible, so moving the window from one parent to the other runs no OnShow or OnHide.
local function Fold()
	if folded then
		return
	end
	folded = true
	home, strata, level, mouse =
		reagents:GetParent(), reagents:GetFrameStrata(), reagents:GetFrameLevel(), reagents:IsMouseEnabled()
	-- Inside the combined bag it draws above it and hides with it.
	reagents:SetParent(bag)
	reagents:EnableMouse(false)
	for _, part in ipairs(Chrome()) do
		part.object:SetAlpha(0)
		if part.mouse then
			part.object:EnableMouse(false)
		end
	end
end

-- A point Blizzard set, as { point, relativeTo, relativePoint, x, y }, or nil if it is one this file set: those are
-- all relative to the combined bag's money frame.
---@param region Region
---@return table?
local function Blizzards(region)
	local point, relative, relativePoint, x, y = region:GetPoint()
	if point and relative ~= bag.MoneyFrame then
		return { point, relative, relativePoint, x, y }
	end
end

local function Unfold()
	if not folded then
		return
	end
	folded = false
	reagents:SetParent(home)
	reagents:SetFrameStrata(strata)
	reagents:SetFrameLevel(level)
	reagents:EnableMouse(mouse)
	for _, part in ipairs(chrome) do
		part.object:SetAlpha(part.alpha)
		if part.mouse then
			part.object:EnableMouse(true)
		end
	end
	rule:Hide()
	for _, background in pairs(backgrounds) do
		background:Hide()
	end
	-- Still open, as when the setting is turned off: back to its own grid and beside the bag, where Blizzard put them.
	for button, point in pairs(points) do
		button:ClearAllPoints()
		button:SetPoint(unpack(point, 1, 5))
	end
	if window then
		reagents:SetScale(window.scale)
		reagents:ClearAllPoints()
		reagents:SetPoint(unpack(window, 1, 5))
	end
end

-- Whether the reagent bag goes in, and how far its rows and the gap above them lift the rest: not when the taller
-- bag would run off the screen even at the smallest scale, as its top rows could not be reached. `base` is the
-- height Blizzard gave the bag.
---@param base number
---@param columns integer
---@return number
function Model.Reserve(base, columns)
	if Wanted() then
		local lift = Rows(ns.BagSize(reagents), columns) * STEP + GAP
		if (base + lift) * MIN_SCALE + CONTAINER_OFFSET_Y <= GetScreenHeight() then
			Fold()
			return lift
		end
	end
	Unfold()
	return 0
end

-- The reagent rows along the bottom of the bag, under the `lift` Reserve returned, and the window they belong to
-- over them, as the bag's own. Blizzard stands the window beside the bags at their scale each time it anchors them.
---@param lift number
---@param columns integer
function Model.Placed(lift, columns)
	if not folded then
		return
	end
	local slots, money = ns.BagSize(reagents), bag.MoneyFrame
	for _, button in ns.BagItems(reagents) do
		points[button] = Blizzards(button) or points[button]
		local column, y = Place(button:GetID(), slots, columns)
		button:ClearAllPoints()
		button:SetPoint("BOTTOMRIGHT", money, "TOPRIGHT", -column * STEP, y)
		Background(button):Show()
	end
	local y = ORIGIN_Y + lift - GAP
	rule:ClearAllPoints()
	rule:SetPoint("BOTTOMLEFT", money, "TOPRIGHT", -(columns - 1) * STEP - ITEM, y)
	rule:SetPoint("BOTTOMRIGHT", money, "TOPRIGHT", 0, y)
	rule:Show()
	local point = Blizzards(reagents)
	if point then
		point.scale = reagents:GetScale()
		window = point
	end
	reagents:SetScale(1)
	reagents:ClearAllPoints()
	reagents:SetPoint("BOTTOMRIGHT", money, "TOPRIGHT")
end

local function Close()
	if not folded then
		return
	end
	-- Hidden along with the combined bag, it would still count as open, and merchants and the bag bar go by that.
	-- It is already out of sight, so hiding it runs no OnHide.
	if reagents:IsShown() and not bag:IsShown() then
		reagents:Hide()
	end
	if not reagents:IsShown() then
		Unfold()
		Bag.Relayout()
	end
end

local function InitBackpackBinding()
	-- With bags combined the Toggle Backpack key opens only the backpack; Blizzard's own Open All Bags binding opens
	-- the reagent bag with it. An override binding runs that secure binding, so nothing here opens a bag, and the
	-- player's saved key bindings stay as they are.
	local binder = CreateFrame("Frame")
	local function Bind()
		if InCombatLockdown() then
			binder:RegisterEvent("PLAYER_REGEN_ENABLED")
			return
		end
		binder:UnregisterEvent("PLAYER_REGEN_ENABLED")
		ClearOverrideBindings(binder)
		if
			ns.Active("combinedReagents")
			and (not ns.isRetail or not InputUtil.IsGamepadUIEnabled())
			and ContainerFrameSettingsManager:IsUsingCombinedBags()
		then
			for _, key in ipairs({ GetBindingKey("TOGGLEBACKPACK") }) do
				SetOverrideBinding(binder, false, key, "OPENALLBAGS")
			end
		end
	end
	binder:SetScript("OnEvent", Bind)
	binder:RegisterEvent("USE_COMBINED_BAGS_CHANGED")
	hooksecurefunc("SaveBindings", Bind)
	Bind()

	return binder, Bind
end

ns.Init(function()
	bag, reagents = ContainerFrameCombinedBags, ContainerFrame6
	-- A faint gold rule between the reagent rows and the rest of the bag.
	rule = bag:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(1, 0.82, 0, 0.3)
	rule:SetHeight(1)
	rule:Hide()
	local binder, Bind = InitBackpackBinding()

	-- Opened while the combined bag is open, Blizzard lays it out and anchors the bags, and the bag's layout
	-- (CombinedBag.lua) folds it in.
	EventRegistry:RegisterCallback("ContainerFrame.CloseBag", function(_, frame)
		if frame ~= reagents or not folded then
			return
		end
		if reagents:IsShown() then
			-- The combined bag was closed. ToggleAllBags then closes the reagent bag by counting it open, so this
			-- waits until that key press or click has finished.
			C_Timer.After(0, Close)
		else
			Close()
		end
	end, binder)
	ns.OnSettingChanged("combinedReagents", function()
		Bind()
		Bag.Relayout()
	end)
end)
