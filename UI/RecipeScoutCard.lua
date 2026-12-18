---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- The card Recipe Scout shows: a tooltip below the top edge naming the nearest source and the recipes it offers, five
-- lines to a page. The mouse wheel turns the pages and a click sets a map waypoint at the source. It stays hidden while
-- the settings panel is open, since it would sit on top of the options being read.

local L = ns.L
local PAGE = 5

---@class TFRecipeScoutCard
local Card = {}
ns.RecipeScoutCard = Card

---@type GameTooltip
local card
local pages, page, active, activeMap

local function Draw()
	if SettingsPanel:IsShown() then
		card:Hide()
		return
	end
	local data = pages[page]
	active = data.point
	card:SetOwner(UIParent, "ANCHOR_NONE")
	card:ClearAllPoints()
	card:SetPoint("TOP", UIParent, "TOP", 0, -110)
	card:ClearLines()
	card:AddLine(active.source.name)
	card:AddLine(L["Recipes you can learn"])
	for _, line in ipairs(data.lines) do
		card:AddLine(line, 1, 1, 1)
	end
	if #pages > 1 then
		card:AddLine(string.format(L["Scroll for more (%d/%d)"], page, #pages))
	end
	if C_Map.CanSetUserWaypointOnMap(activeMap) then
		card:AddLine(L["Click to set a waypoint"])
	end
	card:Show()
end

local function Create()
	card = CreateFrame("GameTooltip", "TweaksForeverRecipeScoutCard", UIParent, "GameTooltipTemplate") --[[@as GameTooltip]] -- luacheck: ignore 631
	card:EnableMouse(true)
	card:EnableMouseWheel(true)
	card:SetScript("OnMouseWheel", function(_, delta)
		page = math.max(1, math.min(#pages, page - delta))
		Draw()
	end)
	card:SetScript("OnMouseUp", function(_, button)
		if button == "LeftButton" and active and C_Map.CanSetUserWaypointOnMap(activeMap) then
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(activeMap, active.x, active.y))
			C_SuperTrack.SetSuperTrackedUserWaypoint(true)
		end
	end)
	SettingsPanel:HookScript("OnShow", function()
		card:Hide()
	end)
	SettingsPanel:HookScript("OnHide", function()
		if pages and pages[page] then
			Draw()
		end
	end)
end

-- Show the nearby sources, nearest first, or hide the card when there are none. A page stays put when the same
-- source's same lines are still shown.
---@param map integer?
---@param found table[]
function Card.Show(map, found)
	if not found[1] then
		if card then
			card:Hide()
		end
		active, pages = nil, nil
		return
	end
	if not card then
		Create()
	end
	local previous = pages and pages[page]
	pages, page, activeMap = {}, 1, map
	for _, entry in ipairs(found) do
		local source = entry.point.source
		local lines = {}
		for kind, spells in pairs(source.offers) do
			for spell in pairs(spells) do
				local name = C_Spell.GetSpellName(spell)
				if name then
					lines[#lines + 1] = ns.RecipeScout.KindLabel(kind) .. " - " .. name
				end
			end
		end
		table.sort(lines)
		for offset = 1, #lines, PAGE do
			local slice = { point = entry.point, lines = {}, offset = offset }
			for index = offset, math.min(offset + PAGE - 1, #lines) do
				slice.lines[#slice.lines + 1] = lines[index]
			end
			pages[#pages + 1] = slice
			if
				previous
				and card:IsShown()
				and previous.point.source.id == entry.point.source.id
				and previous.offset == offset
			then
				page = #pages
			end
		end
	end
	if #pages > 0 then
		Draw()
	else
		active, pages = nil, nil
		card:Hide()
	end
end
