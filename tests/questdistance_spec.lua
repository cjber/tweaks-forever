-- Nearest quests first, driven the way the client drives it: the player moves, the 1 s ticker fires, and the tracker's
-- watch order is what is checked. The client's SortQuestWatches leaves manual watches alone, so the order is the
-- feature's own work.
local ns = {
	Feature = function() end,
	L = { ["%d yd"] = "%d yd", here = "here" },
}

local function Frame()
	local frame = { shown = true, hooks = {} }
	function frame:Hide()
		self.shown = false
	end
	function frame:SetShown(shown)
		self.shown = not not shown
	end
	function frame:IsShown()
		return self.shown
	end
	function frame:SetScript(name, fn)
		self[name] = fn
	end
	function frame:HookScript(name, fn)
		self.hooks[name] = fn
	end
	function frame.SetAllPoints() end
	function frame.SetFillAlpha() end
	function frame.SetBorderAlpha() end
	return frame
end

-- A region of our own on a block: every call is accepted, and a font string measures 6 px a character.
local function Region()
	local region = { text = "" }
	function region:SetText(text)
		self.text = text
	end
	function region:GetStringWidth()
		return #self.text * 6
	end
	return setmetatable(region, {
		__index = function()
			return function() end
		end,
	})
end

-- A 200 px tracker block as Blizzard lays it out: the title runs from the left edge to its RIGHT offset, 6 px a
-- character in lines of 12 px, up to its line limit (two from Blizzard), as tall as its lines unless its height is
-- set. As in the client, a set height does not limit the lines drawn.
local function Block(id, title, rightEdgeOffset)
	local header = { right = rightEdgeOffset, height = 0, maxLines = 2 }
	function header:SetPoint(point, x)
		assert(point == "RIGHT")
		self.right = x
	end
	function header:SetHeight(height)
		self.height = height
	end
	function header:SetMaxLines(lines)
		self.maxLines = lines
	end
	function header:GetNumLines()
		return math.min(self.maxLines, math.ceil(#title * 6 / (200 + self.right)))
	end
	function header:GetHeight()
		if self.height > 0 then
			return self.height
		end
		return 12 * self:GetNumLines()
	end
	return {
		id = id,
		rightEdgeOffset = rightEdgeOffset,
		HeaderText = header,
		CreateFontString = Region,
		CreateTexture = Region,
	}
end

-- A stand-in client as Forever was measured to behave (#80): every watch is manual, AddQuestWatch takes a quest and
-- puts it first, and un-watching the super-tracked quest drops the super-tracking. Quests sit along a line at the
-- yards given in `at`; one missing from `at` is on another continent. `world.x`/`world.y` is the player.
---@param watched integer[] the tracker's order
---@param at table<integer, number>
local function Load(watched, at)
	local world = {
		watches = { unpack(watched) },
		at = at,
		x = 0,
		y = 0,
		super = 0,
		combat = false,
		active = true,
		tracker = Frame(),
		moves = 0, -- watches re-added
		areaChecks = 0,
		blocks = {}, -- tracker blocks, for the layout checks
	}
	local frames = {}
	local module = {
		EnumerateActiveBlocks = function(_, fn)
			for _, block in ipairs(world.blocks) do
				fn(block)
			end
		end,
	}
	local function IndexOf(id)
		for index, watch in ipairs(world.watches) do
			if watch == id then
				return index
			end
		end
	end
	local init
	ns.Init = function(fn)
		init = fn
	end
	ns.Active = function(key)
		assert(key == "questDistance")
		return world.active
	end
	ns.OnSettingChanged = function(key, fn)
		assert(key == "questDistance")
		world.changed = fn
	end
	setfenv(
		assert(loadfile("Quests/QuestDistance.lua")),
		setmetatable({
			UIParent = {},
			CreateColor = function() end,
			GREEN_FONT_COLOR = {
				GetRGB = function() end,
			},
			CreateFrame = function()
				frames[#frames + 1] = Frame()
				return frames[#frames]
			end,
			QuestObjectiveTracker = module,
			CampaignQuestObjectiveTracker = module,
			ObjectiveTrackerFrame = world.tracker,
			C_Timer = {
				NewTicker = function(seconds, fn)
					assert(seconds == 1)
					world.tick = fn
				end,
			},
			C_Map = {
				GetBestMapForUnit = function()
					world.areaChecks = world.areaChecks + 1
				end,
			},
			C_QuestLog = {
				SortQuestWatches = function()
					world.sorts = (world.sorts or 0) + 1
				end,
				GetNumQuestWatches = function()
					return #world.watches
				end,
				GetQuestIDForQuestWatchIndex = function(index)
					return world.watches[index]
				end,
				GetDistanceSqToQuest = function(id)
					local x = world.at[id]
					if x and world.x then
						return (x - world.x) ^ 2 + world.y ^ 2, true
					end
					return 0, false
				end,
				RemoveQuestWatch = function(id)
					local index = IndexOf(id)
					if index then
						table.remove(world.watches, index)
						if world.super == id then
							world.super = 0
						end
					end
				end,
				AddQuestWatch = function(id)
					if not IndexOf(id) then
						table.insert(world.watches, 1, id)
						world.moves = world.moves + 1
					end
				end,
			},
			C_SuperTrack = {
				GetSuperTrackedQuestID = function()
					return world.super
				end,
				SetSuperTrackedQuestID = function(id)
					world.super = id
				end,
			},
			-- nil inside an instance, where the client keeps the position secret.
			UnitPosition = function()
				return world.y, world.x
			end,
			canaccessvalue = function(value)
				return value ~= "secret"
			end,
			wipe = function(t)
				for k in pairs(t) do
					t[k] = nil
				end
			end,
			InCombatLockdown = function()
				return world.combat
			end,
		}, { __index = _G })
	)("TweaksForever", ns)
	init()
	world.watcher = frames[#frames]
	return world
end

---@param world table
---@param expected integer[]
---@param message string
local function Order(world, expected, message)
	local got = table.concat(world.watches, ",")
	assert(got == table.concat(expected, ","), message .. ": " .. got)
end

-- Watched in the order the screenshot showed (531, 276, 28, 573 yards): the first tick sorts, the arrow stays put.
local world = Load({ 1, 2, 3, 4 }, { 531, 276, 28, 573 })
world.super = 1
world.tick()
Order(world, { 3, 2, 1, 4 }, "nearest first")
assert(world.super == 1, "the super-tracked quest keeps its arrow")

-- Standing still, or already in order: nothing is re-watched, so the tracker does not flicker.
local moves = world.moves
world.tick()
assert(world.moves == moves, "no movement, no re-watch")
world.x = 100
world.tick()
Order(world, { 3, 2, 1, 4 }, "moved, order still right")

-- A position the addon may not read is treated as no position: no sums on it, no re-watch.
moves = world.moves
world.x, world.y = "secret", "secret"
world.tick()
assert(world.moves == moves, "an unreadable position re-sorts nothing")
world.x, world.y = 100, 0
assert(world.moves == moves, "already in order: nothing re-watched")

-- The list re-sorts after 25 yards from where it was last sorted, however many ticks that takes.
world = Load({ 1, 2 }, { 10, 30 })
world.tick()
Order(world, { 1, 2 }, "sorted where you stand")
world.x = 13
world.tick()
world.x = 25
world.tick()
Order(world, { 1, 2 }, "25 yards is not yet enough to re-sort")
world.x = 26
world.tick()
Order(world, { 2, 1 }, "over 25 yards from the last sort, in small steps")

-- A distance the client had not worked out when the list was first sorted (just after login) sorts its quest in
-- when it arrives, with no need to move: 759 yards never stays above 757.
world = Load({ 1, 2 }, { 759 })
world.tick()
Order(world, { 1, 2 }, "the only quest with a distance leads")
world.at[2] = 757
world.tick()
Order(world, { 2, 1 }, "a distance that arrives later re-sorts while standing still")
moves = world.moves
world.tick()
assert(world.moves == moves, "then nothing more to re-watch")
-- A quest watched since the last sort goes to its place too: the client puts a new watch first.
world.at[3] = 900
table.insert(world.watches, 1, 3)
world.tick()
Order(world, { 2, 1, 3 }, "a newly watched quest is sorted in without moving")

-- Never in combat, when the tracker's item buttons can't be moved; the sort it missed runs once combat ends.
world = Load({ 1, 2 }, { 10, 90 })
world.tick()
world.combat = true
world.x = 100
world.tick()
Order(world, { 1, 2 }, "no re-sort in combat")
world.combat = false
world.tick()
Order(world, { 2, 1 }, "sorted on leaving combat, without moving again")

-- Quests on another continent go after, in the order they had; ties keep theirs.
world = Load({ 5, 1, 6, 2, 7 }, { [1] = 2, [2] = -2, [7] = 1 })
world.super = 6
world.tick()
Order(world, { 7, 1, 2, 5, 6 }, "no distance after, ties stable")
assert(world.super == 6 and world.moves == 3, "quests with no distance are left alone")

-- No position (inside an instance) and nothing watched: nothing to do.
world = Load({ 2, 1 }, { 10, 20 })
world.x, world.y = nil, nil
world.tick()
Order(world, { 2, 1 }, "no position, no sort")
assert(world.areaChecks == 0, "no position, no area check")
Load({}, {}).tick()

-- Quest areas are checked against your position every 5 yards.
world = Load({ 1 }, { 10 })
world.tick()
assert(world.areaChecks == 1, "areas checked on the first tick")
world.x = 5
world.tick()
assert(world.areaChecks == 1, "5 yards is not yet enough to re-check")
world.x = 6
world.tick()
assert(world.areaChecks == 2, "re-checked after more than 5 yards")

-- Switched off (or Questie's tracker taking over) the order is left alone; back on, it sorts without waiting for you
-- to move.
world = Load({ 1, 2 }, { 10, 90 })
world.tick()
world.active = false
world.tick()
world.watches = { 2, 1 }
world.x = 100
world.tick()
Order(world, { 2, 1 }, "off: the order is the player's")
world.x = 0
world.active = true
world.tick()
Order(world, { 1, 2 }, "back on: sorted at once")

-- The tracker watcher polls every frame, so it is shown only while the feature is on and the tracker is on screen.
local watcher, tracker = world.watcher, world.tracker
assert(watcher.OnUpdate and watcher.shown, "watching while on with the tracker shown")
world.active = false
world.changed()
assert(not watcher.shown, "switched off: no polling")
world.active = true
world.changed()
assert(watcher.shown, "switched back on")
tracker.shown = false
tracker.hooks.OnHide()
assert(not watcher.shown, "tracker hidden: no polling")
tracker.shown = true
tracker.hooks.OnShow()
assert(watcher.shown, "tracker back")
-- A conflict (Questie's own tracker) turning on sets no setting; the ticker catches it.
world.active = false
world.tick()
assert(not watcher.shown, "a conflict stops the polling within a second")

-- A long title ends before its distance (and the item button beside it) at the height Blizzard gave it; switched
-- off, it is Blizzard's again.
world = Load({ 1, 2, 3 }, { 500, 900, 700 })
local long = Block(1, "[18] Collecting Memories", 0)
local button = Block(2, "Short", -30)
local tall = Block(3, "[18] Collecting Memories of the Miners' Union", 0)
world.blocks = { long, button, tall }
world.tick()
-- "500 yd" is 36 px, the item button's column -34 and the gap 4.
assert(long.HeaderText.right == -74, "the title stops left of the distance column: " .. long.HeaderText.right)
assert(long.HeaderText:GetHeight() == 12 and long.HeaderText:GetNumLines() == 1, "a title takes no new line")
assert(tall.HeaderText:GetHeight() == 24 and tall.HeaderText:GetNumLines() == 2, "a two-line title keeps both")
world.tick()
assert(long.HeaderText:GetHeight() == 12 and long.HeaderText:GetNumLines() == 1, "nor on the next tick")
world.active = false
world.changed()
assert(long.HeaderText.right == 0 and button.HeaderText.right == -30, "the native right edges are back")
assert(long.HeaderText.height == 0 and button.HeaderText.height == 0, "and the titles size themselves again")
assert(long.HeaderText.maxLines == 2, "with the header's two lines")

-- A cached block keeps the offset of an item button the tracker has released: the column does not make room for it.
world = Load({ 1, 2 }, { 500, 900 })
long = Block(1, "[18] Collecting Memories", 0)
local cached = Block(2, "Short", -30)
cached.cached = true
world.blocks = { long, cached }
world.tick()
assert(long.HeaderText.right == -40, "no column shift for a cached block: " .. long.HeaderText.right)
-- The Retail tracker owns the order of campaign and manual watches.
ns.isRetail = true
local secured = false
ns.QuestsSecured = function()
	return secured
end
setfenv(
	assert(loadfile("Core/Secret.lua")),
	setmetatable({
		canaccessvalue = function(v)
			return v ~= "secret"
		end,
	}, { __index = _G })
)("TweaksForever", ns)
world = Load({ 2, 1 }, { 10, 90 })
world.tick()
assert(world.sorts == 1 and world.moves == 0)
Order(world, { 2, 1 }, "Retail keeps manual watches")
secured = true
world = Load({ 2, 1 }, { 10, 90 })
world.tick()
assert(not world.sorts and world.moves == 0)
world.x = "secret"
world.tick()
print("questdistance: ok")
