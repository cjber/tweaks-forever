---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L

ns.Feature({
	key = "questDistance",
	category = "Quests and maps",
	section = "Quests",
	name = "Nearest quests first",
	tooltip = "Sorts the quest tracker nearest first and shows how far away each quest is. The quest whose "
		.. "area you're standing in is marked 'here' with a soft highlight.",
	default = true,
	conflicts = {
		{
			addon = "Questie",
			when = function()
				local profile = Questie and Questie.db and Questie.db.profile
				return profile and profile.trackerEnabled
			end,
		},
	},
})

-- Yards you move before your position is checked against quest areas again, and before the list is re-sorted.
local RECHECK, RESORT = 5, 25
-- Space left of the distance column, and between it and the item buttons.
local GAP = 4

---@param yards number
---@return string
local function Format(yards)
	if yards < 1000 then
		return L["%d yd"]:format(yards)
	end
	return L["%.1fk yd"]:format(yards / 1000)
end

-- The watched quests nearest first: those with a distance by it, the rest (on another continent) after them in the
-- order they had. Ties keep their order. Returns nil when the order is already right.
---@param ids integer[] the watched quests in the tracker's order
---@param distances table<integer, number> squared distance by quest, for those on this continent
---@return integer[]?
local function Nearest(ids, distances)
	local order = {}
	for index, id in ipairs(ids) do
		order[index] = { id = id, index = index, distance = distances[id] }
	end
	table.sort(order, function(a, b)
		if (a.distance ~= nil) ~= (b.distance ~= nil) then
			return a.distance ~= nil
		end
		if a.distance and a.distance ~= b.distance then
			return a.distance < b.distance
		end
		return a.index < b.index
	end)
	local changed = false
	for index, entry in ipairs(order) do
		order[index] = entry.id
		changed = changed or entry.id ~= ids[index]
	end
	return changed and order or nil
end

-- The watched quests in the tracker's order, the squared distance of each one on this continent, and a number that
-- changes when a quest is watched or dropped or a quest's distance arrives or goes. The client fills distances in
-- over the first moments after login, so a sort made before then has to be made again without waiting for you to move.
---@return integer[] ids
---@return table<integer, number> distances
---@return number known
local function Watches()
	local ids, distances, known = {}, {}, 0
	for i = 1, C_QuestLog.GetNumQuestWatches() do
		local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
		if id then
			ids[#ids + 1] = id
			local distanceSq, onContinent = C_QuestLog.GetDistanceSqToQuest(id)
			if ns.isRetail then
				distanceSq, onContinent = ns.Readable(distanceSq), ns.Readable(onContinent)
			end
			distances[id] = onContinent and distanceSq or nil
			known = known + (distances[id] and 2 * id or id)
		end
	end
	return ids, distances, known
end

-- The client's SortQuestWatches leaves manual watches where they are, and every watch here is manual, so the order is
-- set by hand: AddQuestWatch puts a quest first (as a manual watch, all Forever's AddQuestWatch makes), so the quests
-- with a distance are watched again farthest first and the super-tracked quest stays super-tracked. The rest keep
-- their places after them.
---@param ids integer[]
---@param distances table<integer, number>
local function SortNearest(ids, distances)
	local order = Nearest(ids, distances)
	if not order then
		return
	end
	-- Preserve Retail's automatic vs. manual watches and its campaign grouping.
	if ns.isRetail then
		if not ns.QuestsSecured() then
			C_QuestLog.SortQuestWatches()
		end
		return
	end
	local super = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID()
	for index = #order, 1, -1 do
		local id = order[index]
		if distances[id] then
			C_QuestLog.RemoveQuestWatch(id)
			C_QuestLog.AddQuestWatch(id)
		end
	end
	if super and super ~= 0 and C_SuperTrack.GetSuperTrackedQuestID() ~= super then
		C_SuperTrack.SetSuperTrackedQuestID(super)
	end
end

local function CreateAreaProbe()
	-- The distance API measures to a quest's map marker, not its area, so "here" asks an invisible quest-area frame
	-- which area is under your map position, the same test the world map uses for its area tooltips.
	local probe = CreateFrame("QuestPOIFrame", nil, UIParent)
	probe:SetAllPoints()
	probe:SetFillAlpha(0)
	probe:SetBorderAlpha(0)
	local inside, probeMap = {}, nil

	local function CheckAreas()
		wipe(inside)
		local mapID = C_Map.GetBestMapForUnit("player")
		if ns.isRetail then
			mapID = ns.Readable(mapID)
		end
		local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
		if ns.isRetail then
			position = ns.Readable(position)
		end
		if not mapID or not position then
			return
		end
		if mapID ~= probeMap then
			probe:SetMapID(mapID)
			probeMap = mapID
		end
		local x, y = position:GetXY()
		if ns.isRetail and not (ns.Readable(x) and ns.Readable(y)) then
			return
		end
		for i = 1, C_QuestLog.GetNumQuestWatches() do
			local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
			if questID then
				probe:DrawNone()
				probe:DrawBlob(questID, true)
				inside[questID] = probe:UpdateMouseOverTooltip(x, y) == questID or nil
			end
		end
		probe:DrawNone()
	end

	return CheckAreas, inside
end

---@param inside TFMarks
---@param Each fun(fn: fun(block: TFQuestBlock))
local function CreateDecorations(inside, Each)
	-- Our own regions only, so the tracker's secure item buttons stay clean.
	local decor = {}

	---@param block TFQuestBlock
	---@return TFQuestDecor
	local function Decor(block)
		local d = decor[block]
		if not d then
			local label = block:CreateFontString(nil, "OVERLAY", "ObjectiveTrackerLineFont")
			label:SetJustifyH("RIGHT")
			local glow = block:CreateTexture(nil, "BACKGROUND")
			glow:SetColorTexture(1, 1, 1)
			local start = CreateColor(1, 0.82, 0, 0.22) --[[@as colorRGBA]]
			local finish = CreateColor(1, 0.82, 0, 0) --[[@as colorRGBA]]
			glow:SetGradient("HORIZONTAL", start, finish)
			glow:SetPoint("TOPLEFT", -28, 3)
			glow:SetPoint("BOTTOMRIGHT", 0, -1)
			d = { label = label, glow = glow }
			decor[block] = d
		end
		return d
	end

	-- Ends the title at `right`, as Blizzard does beside an item button. The title keeps the height and line count
	-- Blizzard laid the block out for, so one that no longer fits is cut short with "..." and nothing on the tracker
	-- moves: its room for more blocks is worked out from those heights. A set height alone does not clip: the client
	-- draws a wrapped line over the objective below it. Engine calls only; Blizzard resets all three on its next layout.
	---@param block TFQuestBlock
	---@param right number
	local function Fit(block, right)
		local title = block.HeaderText
		local height, lines = title:GetHeight(), title:GetNumLines()
		title:SetPoint("RIGHT", right, 0)
		title:SetHeight(height)
		title:SetMaxLines(lines)
	end

	---@param block TFQuestBlock
	local function Hide(block)
		local d = decor[block]
		if d then
			block.HeaderText:SetPoint("RIGHT", block.rightEdgeOffset or 0, 0)
			block.HeaderText:SetHeight(0)
			block.HeaderText:SetMaxLines(2) -- the header's limit in ObjectiveTrackerBlockMixin:SetStringText
			d.label:Hide()
			d.glow:Hide()
		end
	end

	-- The right edge every distance lines up on: left of the item buttons whenever any tracked quest shows one, so
	-- the column stays straight instead of stepping in beside each button.
	local column = 0

	-- A quest with no area on this continent shows nothing.
	---@param block TFQuestBlock
	local function Update(block)
		local distanceSq, onContinent = C_QuestLog.GetDistanceSqToQuest(block.id)
		if ns.isRetail then
			distanceSq, onContinent = ns.Readable(distanceSq), ns.Readable(onContinent)
		end
		if not distanceSq or not onContinent then
			return Hide(block)
		end
		local d = Decor(block)
		local here = inside[block.id]
		d.label:ClearAllPoints()
		d.label:SetPoint("TOP", block.HeaderText, "TOP")
		d.label:SetPoint("RIGHT", block, "RIGHT", column, 0)
		d.label:SetText(here and L["here"] or Format(math.sqrt(distanceSq)))
		Fit(block, column - d.label:GetStringWidth() - GAP)
		if here then
			d.label:SetTextColor(GREEN_FONT_COLOR:GetRGB()) -- multi-value: r, g, b
		else
			d.label:SetTextColor(0.6, 0.6, 0.6)
		end
		d.label:Show()
		d.glow:SetShown(here)
	end

	-- A cached block (a quest on its way out) is not reset by the layout, so its offset can still allow for an item
	-- button the tracker has since released.
	---@param block TFQuestBlock
	local function Widen(block)
		if not block.cached then
			column = math.min(column, block.rightEdgeOffset or 0)
		end
	end

	local function Layout()
		column = 0
		Each(Widen)
		if column < 0 then
			column = column - GAP
		end
		Each(Update)
	end

	return Hide, Layout
end

ns.Init(function()
	local modules = { QuestObjectiveTracker, CampaignQuestObjectiveTracker }
	---@param fn fun(block: TFQuestBlock)
	local function Each(fn)
		for _, module in ipairs(modules) do
			module:EnumerateActiveBlocks(fn)
		end
	end

	local CheckAreas, inside = CreateAreaProbe()
	local Hide, Layout = CreateDecorations(inside, Each)

	local function Refresh()
		if ns.Active("questDistance") then
			CheckAreas()
			Layout()
		else
			Each(Hide)
		end
	end
	-- The tracker lays its blocks out on the frame after it is marked dirty (DirtiableMixin, from RunNextFrame), so
	-- the labels follow once its dirty flag clears. Watched from a frame of our own: hooksecurefunc on the modules'
	-- EndLayout or OnFreeBlock writes into Blizzard's tracker and taints its layout. A freed block hides its labels
	-- with it, as they are its children.
	local pending = false
	local watcher = CreateFrame("Frame")
	watcher:Hide()
	watcher:SetScript("OnUpdate", function()
		local container = QuestObjectiveTracker.parentContainer
		if container and container.dirty then
			pending = true
		elseif pending then
			pending = false
			Refresh()
		end
	end)
	-- Shown, so polling every frame, only while the feature is on and the tracker is on screen.
	local function Watch()
		watcher:SetShown(ns.Active("questDistance") and ObjectiveTrackerFrame:IsShown())
	end
	Watch()
	ObjectiveTrackerFrame:HookScript("OnShow", Watch)
	ObjectiveTrackerFrame:HookScript("OnHide", Watch)
	ns.OnSettingChanged("questDistance", function()
		Watch()
		Refresh()
	end)

	---@param last {x: number?, y: number?}
	---@param x number
	---@param y number
	---@param yards number
	---@return boolean
	local function Moved(last, x, y, yards)
		return not last.x or (x - last.x) ^ 2 + (y - last.y) ^ 2 > yards * yards
	end

	-- Re-sort only after real movement, or when the watched quests or the distances the client has for them change,
	-- and never in combat, when the tracker's item buttons can't be moved.
	---@type {x: number?, y: number?, known: number?}
	local sorted = {}
	local checked = {}
	C_Timer.NewTicker(1, function()
		-- Questie's tracker option can turn on or off at any time, and sets no flag we can watch.
		Watch()
		if not ns.Active("questDistance") then
			if checked.x then
				sorted.x, checked.x = nil, nil
				Each(Hide)
			end
			return
		end
		local y, x = UnitPosition("player")
		-- The client can hand back a position the addon may not read, which is no number to do sums with.
		if ns.isRetail then
			x, y = ns.Readable(x), ns.Readable(y)
		end
		local readable = x ~= nil and y ~= nil and canaccessvalue(x) and canaccessvalue(y)
		if readable and Moved(checked, x, y, RECHECK) then
			checked.x, checked.y = x, y
			CheckAreas()
		end
		if readable and not InCombatLockdown() then
			local ids, distances, known = Watches()
			if known ~= sorted.known or Moved(sorted, x, y, RESORT) then
				sorted.x, sorted.y, sorted.known = x, y, known
				SortNearest(ids, distances)
			end
		end
		-- Also catches a tracker update that ran without marking it dirty (collapsing it, say).
		Layout()
	end)
end)
