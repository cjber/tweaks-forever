local features, initializers, timers = {}, {}, {}
local ns = {
	Feature = function(feature)
		features[feature.key] = feature
	end,
	Init = function(fn)
		initializers[#initializers + 1] = fn
	end,
}

-- A synthetic QuestieDB: two maps 1000 yards square side by side on continent 0, and a handful of made-up NPCs and
-- quests. Area 10 is map 100, area 11 is a subzone of area 10, and area 12 has its map switched off.
local npcs = {
	[1] = { name = "Ada", spawns = { [10] = { { 50, 50 } } }, starts = { 101, 102, 103, 104, 105, 106 }, ends = {} },
	[2] = { name = "Ada", spawns = { [10] = { { 70, 70 } } }, starts = { 107 }, ends = {} }, -- 283 yd off
	[3] = { name = "Bo", spawns = { [11] = { { 52, 50 } } }, starts = {}, ends = { 201, 202, 203 } },
	[4] = { name = "Cy", spawns = { [10] = { { 51, 50 } } }, starts = {}, ends = {} }, -- gives nothing
	[5] = { name = "Di", spawns = { [10] = { { 49, 50 } }, [12] = { { 50, 50 } } }, starts = { 108 }, ends = {} },
	[6] = { name = "Di", spawns = { [10] = { { 50, 49 } } }, starts = { 108 }, ends = {} },
}
-- Enough unnamed NPCs that the name index takes more than one batch, as a real QuestieDB does.
for id = 1000, 1599 do
	npcs[id] = { name = "Filler " .. id }
end
local quests = {
	[101] = { name = "Dry Times", questLevel = 15, requiredLevel = 10 },
	[102] = { name = "Done Before", questLevel = 12, requiredLevel = 8 },
	[103] = { name = "Orcs Only", questLevel = 12, requiredLevel = 8, requiredRaces = 2 },
	[104] = { name = "Next Step", questLevel = 16, requiredLevel = 14, preQuestGroup = { 102 } },
	[105] = { name = "Far Off", questLevel = 20, requiredLevel = 18 },
	[106] = { name = "Crafty", questLevel = 14, requiredLevel = 10, requiredSkill = { 164, 50 } },
	[107] = { name = "Elsewhere", questLevel = 14, requiredLevel = 10 },
	[108] = { name = "Twin", questLevel = 14, requiredLevel = 10 },
	[201] = { name = "Bring Back", questLevel = 14, requiredLevel = 10 },
	[202] = { name = "Half Way", questLevel = 13, requiredLevel = 10 },
	[203] = { name = "Not Taken", questLevel = 13, requiredLevel = 10 },
	[301] = { name = "Either", questLevel = 10, requiredLevel = 10, preQuestSingle = { 900, 102 } },
	[302] = { name = "Or", questLevel = 10, requiredLevel = 10, exclusiveTo = { 102 } },
	[303] = { name = "Mages", questLevel = 10, requiredLevel = 10, requiredClasses = 128 },
	[304] = { name = "Neither", questLevel = 10, requiredLevel = 10, preQuestSingle = { 900, 901 } },
}
local NPC_FIELD = { spawns = "spawns", questStarts = "starts", questEnds = "ends" }
local indexBuilt, indexSync, indexAsync, indexRows
-- The client's CPU clock, and what decoding one NPC's name adds to it.
local clock, readMs = 0, 0.06
local function Entity(rows, fieldOf)
	return {
		GetAll = function(id, keys)
			local row = rows[id]
			if not row then
				return nil
			end
			local values = { n = #keys }
			for i, key in ipairs(keys) do
				values[i] = row[fieldOf and fieldOf[key] or key]
			end
			return values
		end,
		IdsByName = function(name)
			local ids = {}
			for id, row in pairs(rows) do
				if row.name == name then
					ids[#ids + 1] = id
				end
			end
			table.sort(ids)
			return ids[1] and ids or nil
		end,
		-- The whole pass in one call, as an older QuestieDB builds it.
		BuildNameIndex = function()
			indexBuilt, indexSync = true, true
		end,
		-- QuestieDB's yielding build: hands back to its caller after each batch of names.
		BuildNameIndexAsync = function(iterationsPerCycle)
			indexAsync = true
			local ids = {}
			for id in pairs(rows) do
				ids[#ids + 1] = id
			end
			table.sort(ids)
			for i = 1, #ids do
				indexRows = indexRows + 1
				clock = clock + readMs
				if i % iterationsPerCycle == 0 and i < #ids then
					coroutine.yield()
				end
			end
			indexBuilt = true
		end,
	}
end
local library = {
	Npc = Entity(npcs, NPC_FIELD),
	Quest = Entity(quests),
	-- QuestieDB's encoding, which Forever's races 95 and 96 do not follow as a shift of the race's number.
	Enum = { raceMaskById = { [1] = 1, [2] = 2, [95] = 2 ^ 32, [96] = 2 ^ 33 } },
	Support = {
		Get = function(name)
			assert(name == "ZoneDB")
			return {
				private = {
					areaIdToUiMapId = "return { [10] = 100, [12] = 200 }",
					areaIdToUiMapIdOverride = "return { [12] = 0 }",
					subZoneToParentZone = "return { [11] = 10 }",
				},
			}
		end,
	},
}

-- QuestieDB's GetLibQuestieDB, granting contract 6 to Tweaks Forever and handing over `lib`.
local function Getter(lib)
	return function(contract, addonName)
		assert(contract == 6 and addonName == "TweaksForever")
		return lib
	end
end

local flavour = "Forever"
local completed, onQuest, complete = { [102] = true }, { [201] = true, [202] = true }, { [201] = true }
local player = { map = 100, x = 0.5, y = 0.5, level = 12, race = 1, class = 1 }
local postCalls = {}
local function Vector(x, y)
	return {
		GetXY = function()
			return x, y
		end,
	}
end
local env = setmetatable({
	debugprofilestop = function()
		return clock
	end,
	C_Texture = {
		GetAtlasInfo = function()
			return { width = 16, height = 18 }
		end,
	},
	C_Timer = {
		After = function(seconds, fn)
			timers[#timers + 1] = { seconds = seconds, fn = fn }
		end,
	},
	GetLibQuestieDB = Getter(library),
	C_AddOns = {
		GetAddOnMetadata = function(addon, field)
			assert(addon == "QuestieDB" and field == "X-Flavor")
			return flavour
		end,
	},
	C_Map = {
		GetBestMapForUnit = function()
			return player.map
		end,
		GetPlayerMapPosition = function()
			return player.x and Vector(player.x, player.y)
		end,
		-- Map 100 spans x 0-1000 and map 200 spans x 1000-2000.
		GetWorldPosFromMapPos = function(map, position)
			local x, y = position:GetXY()
			return 0, Vector((map == 200 and 1000 or 0) + x * 1000, y * 1000)
		end,
	},
	CreateVector2D = Vector,
	C_QuestLog = {
		IsQuestFlaggedCompleted = function(id)
			return completed[id] or false
		end,
		IsOnQuest = function(id)
			return onQuest[id] or false
		end,
		IsComplete = function(id)
			return complete[id] or false
		end,
	},
	UnitLevel = function()
		return player.level
	end,
	UnitRace = function()
		return "Human", "Human", player.race
	end,
	UnitClass = function()
		return "Warrior", "WARRIOR", player.class
	end,
	GetQuestDifficultyColor = function(level)
		return { r = level, g = 0, b = 0 }
	end,
	GRAY_FONT_COLOR = { r = -1, g = -1, b = -1 },
	HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 },
	canaccessvalue = function(value)
		return value ~= "secret"
	end,
	strtrim = function(text)
		return (text:gsub("^%s+", ""):gsub("%s+$", ""))
	end,
	TooltipDataProcessor = {
		AddTooltipPostCall = function(kind, fn)
			postCalls[kind] = fn
		end,
	},
	Enum = { TooltipDataType = { MinimapMouseover = 21 } },
}, { __index = _G })
assert(loadfile("Locales/enUS.lua"))("TweaksForever", ns)
setfenv(assert(loadfile("Integrations/QuestieSource.lua")), env)("TweaksForever", ns)
setfenv(assert(loadfile("UI/Art.lua")), env)("TweaksForever", ns)
setfenv(assert(loadfile("Core/Secret.lua")), env)("TweaksForever", ns)
setfenv(assert(loadfile("Quests/QuestGivers.lua")), env)("TweaksForever", ns)
local Model = ns.QuestGivers
-- One frame: every timer due now runs once.
local function Frame()
	local due = timers
	timers = {}
	for _, timer in ipairs(due) do
		if timer.seconds == 0 then
			timer.fn()
		else
			timers[#timers + 1] = timer
		end
	end
end
assert(features.giverTooltips.default == true)

-- Without the Forever build of a contract-6 QuestieDB there is nothing to read, and the option is greyed out.
local needs = features.giverTooltips.needs
assert(needs.title == "QuestieDB")
flavour = "Vanilla"
assert(not Model.Attach() and not needs.check())
flavour = "Forever"
env.GetLibQuestieDB = nil
assert(not Model.Attach() and not needs.check())
-- A QuestieDB that refuses the contract leaves it off the same way, and the global is not read around it.
env.GetLibQuestieDB, env.LibQuestieDB = Getter(nil), library
assert(not Model.Attach() and not needs.check())
-- One from before contract 6 has only the global.
env.GetLibQuestieDB = nil
assert(Model.Attach() and needs.check())
env.LibQuestieDB = nil
-- Zone tables that can't be read or run leave it off, never partly on: a lost override would place a spawn on a map
-- the data switches off. Each case is a separate library, since the tables are read once per library.
for _, broken in ipairs({
	{ areaIdToUiMapIdOverride = "return {" },
	{ areaIdToUiMapIdOverride = false },
	{ areaIdToUiMapId = "error('corrupt')" },
	{ subZoneToParentZone = "return 1" },
}) do
	local private = {
		areaIdToUiMapId = "return { [10] = 100, [12] = 200 }",
		areaIdToUiMapIdOverride = "return { [12] = 0 }",
		subZoneToParentZone = "return { [11] = 10 }",
	}
	for field, source in pairs(broken) do
		private[field] = source or nil
	end
	env.GetLibQuestieDB = Getter(setmetatable({
		Support = {
			Get = function()
				return { private = private }
			end,
		},
	}, { __index = library }))
	assert(not Model.Attach() and not needs.check(), next(broken))
end
env.GetLibQuestieDB = Getter(library)
assert(Model.Attach() and needs.check())

-- Names: one per line, icons and colours stripped, and secret text skipped.
local names = Model.Names({
	lines = {
		{ leftText = "|TInterface\\Minimap\\Blip:0|t |cffffd200Ada|r\nBo" },
		{ leftText = "secret" },
		{ leftText = "  " },
	},
})
assert(#names == 2 and names[1] == "Ada" and names[2] == "Bo")

-- The NPC is the one of that name within minimap range; a subzone's spawn is placed on its parent's map.
assert(Model.Resolve("Ada", 0, 500, 500).id == 1, "the other Ada is 283 yd away")
assert(Model.Resolve("Ada", 0, 600, 600) == nil, "both Adas are within range of this point")
assert(Model.Resolve("Ada", 1, 500, 500) == nil, "another continent")
assert(Model.Resolve("Bo", 0, 500, 500).id == 3)
assert(Model.Resolve("Cy", 0, 500, 500) == nil, "an NPC without quests is not a giver")
assert(Model.Resolve("Nobody", 0, 500, 500) == nil)
assert(Model.Resolve("Di", 0, 500, 500) == nil, "two givers of one name in range stay ambiguous")
assert(#Model.Resolve("Ada", 0, 500, 500).points == 1)

-- Offers: only what this character can take, by level, then the next few levels' greyed.
local ada = Model.Resolve("Ada", 0, 500, 500)
local offers, turnIns = Model.Quests(ada)
assert(#turnIns == 0)
assert(#offers == 3, "future quests retain their level; done, race, prerequisites and unknown skill stay filtered")
assert(offers[3].id == 105 and offers[3].soon and offers[3].min == 18, "future giver quest shows unlock level")
assert(offers[1].id == 101 and offers[1].level == 15 and not offers[1].soon)
assert(offers[2].id == 104 and offers[2].soon and offers[2].min == 14, "a prerequisite done, two levels up")
player.level = 20
offers = Model.Quests(ada)
assert(#offers == 3 and offers[3].id == 105 and not offers[3].soon)
player.level = 12
player.race = 2
offers = Model.Quests(ada)
assert(offers[1].id == 103, "Orcs Only opens at 8")

-- Prerequisites: one of the singles, no exclusive quest done, and the class mask.
ada.starts = { 301, 302, 303, 304 }
player.class = 8
offers = Model.Quests(ada)
assert(#offers == 2 and offers[1].id == 301 and offers[2].id == 303)
player.race, player.class = 1, 1

-- Forever's races 95 and 96 are bits 32 and 33 of a mask: a 32-bit shift wraps, and the bit library drops the bit
-- from a mask that cannot hold it.
quests[305] = { name = "Skyborne Only", questLevel = 10, requiredLevel = 10, requiredRaces = 2 ^ 32 }
ada.starts = { 305 }
player.race = 95
offers = Model.Quests(ada)
assert(#offers == 1 and offers[1].id == 305, "a Skyborne race takes its own bit")
player.race = 96
assert(#Model.Quests(ada) == 0, "and not the other Skyborne race's")
player.race = 1
assert(#Model.Quests(ada) == 0, "nor another race's")

-- Turn-ins: the quests in your log this NPC takes, ready ones marked.
local bo = Model.Resolve("Bo", 0, 500, 500)
offers, turnIns = Model.Quests(bo)
assert(#offers == 0 and #turnIns == 2)
assert(turnIns[1].id == 202 and not turnIns[1].ready)
assert(turnIns[2].id == 201 and turnIns[2].ready)

-- Lines: turn-ins first with their state's icon, then offers in level colour or grey with the level they open at.
local lines = Model.Lines(bo)
assert(lines[1][1]:find("SideInProgressquesticon", 1, true) and lines[1][1]:find("[13] Half Way", 1, true))
-- Never stretched: the 16 by 18 atlas keeps its shape within 2% (the escape takes the height first).
local markupHeight, markupWidth = lines[1][1]:match("|A:SideInProgressquesticon:(%d+):(%d+)|a")
assert(math.abs(tonumber(markupWidth) / tonumber(markupHeight) / (16 / 18) - 1) <= 0.02)
assert(lines[2][1]:find("questturnin", 1, true) and lines[2][2] == 14)
ada.starts = { 101, 104 }
lines = Model.Lines(ada)
assert(lines[1][1]:find("questnormal", 1, true) and lines[1][1]:find("[15] Dry Times", 1, true))
assert(lines[1][2] == 15)
assert(lines[2][1]:find("[16] Next Step (level 14)", 1, true) and lines[2][2] == -1)

-- The tooltip: one giver's lines alone, several under their names, nothing outside the map.
lines = Model.TooltipLines({ "Ada" })
assert(#lines == 2 and lines[1][1]:find("Dry Times", 1, true))
lines = Model.TooltipLines({ "Ada", "Bo", "Cy" })
assert(#lines == 6 and lines[1][1] == "Ada" and lines[4][1] == "Bo")
player.x = nil
assert(#Model.TooltipLines({ "Ada" }) == 0, "no map position, as in an instance")
player.x = 0.5

-- Wired up: the name index is built a slice a frame after login, and the minimap tooltip gains the lines.
ns.db = { giverTooltips = true }
ns.Active = function(key)
	return ns.db[key]
end
ns.On = function() end
-- A QuestieDB without the yielding name-index call still names givers on the first ask: nothing is booked at login.
local lazyNpc = {}
for key, value in pairs(library.Npc) do
	lazyNpc[key] = value
end
lazyNpc.BuildNameIndex = nil
lazyNpc.BuildNameIndexAsync = nil
indexBuilt, indexAsync, indexRows = false, false, 0
timers = {}
env.GetLibQuestieDB = Getter(setmetatable({ Npc = lazyNpc }, { __index = library }))
assert(Model.Attach())
initializers[#initializers]() -- QuestGivers.lua's, after QuestieSource.lua's
assert(not indexBuilt and not indexAsync and #timers == 0, "no index work without the yielding call")
env.GetLibQuestieDB = Getter(library)
assert(Model.Attach())
local added, shown = {}, false
local tooltip = {
	AddLine = function(_, text)
		added[#added + 1] = text
	end,
	Show = function()
		shown = true
	end,
}
env.GameTooltip = tooltip
-- The build holds a frame for a millisecond whatever an NPC costs to read, so a slow machine takes more frames and
-- never a longer one; one build is ever booked, and pointing at a giver meanwhile does not finish it on the spot.
for _, cost in ipairs({ 0.06, 0.4 }) do
	readMs = cost
	indexBuilt, indexSync, indexAsync, indexRows = false, false, false, 0
	timers = {}
	initializers[#initializers]()
	assert(not indexBuilt and not indexSync and indexRows == 0, "login reads no names")
	repeat
		assert(#timers == 1, "one build is booked a frame: " .. #timers)
		postCalls[21](tooltip, { lines = { { leftText = "Ada" } } })
		assert(#added == 0 and not shown, "no lines until the names are read")
		local before = clock
		Frame()
		assert(clock - before < 1 + cost, "a frame's slice ends within one NPC of a millisecond: " .. clock - before)
	until indexBuilt
	assert(indexAsync and indexRows == 606, "every NPC is read once across frames: " .. indexRows)
	assert(#timers == 0, "nothing is booked once the names are read")
end
-- A build that fails is reported and stops, and pointing at a giver still names them.
local build, reported = library.Npc.BuildNameIndexAsync, {}
library.Npc.BuildNameIndexAsync = function()
	error("unreadable")
end
ns.core = {
	SafeCall = function(label, fn)
		local ok, err = pcall(fn)
		reported[#reported + 1] = not ok and label .. ": " .. err or nil
	end,
}
initializers[#initializers]()
Frame()
library.Npc.BuildNameIndexAsync = build
assert(
	#timers == 0 and #reported == 1 and reported[1]:find("QuestieDB name index: .*unreadable"),
	"one report, no retry"
)
postCalls[21](tooltip, { lines = { { leftText = "Ada" } } })
assert(#added == 3 and shown)
ns.db.giverTooltips = false
postCalls[21](tooltip, { lines = { { leftText = "Ada" } } })
assert(#added == 3, "switched off")

-- A QuestieDB older than its race table encodes a race as 2 to the race - 1.
ada.starts = { 305 }
quests[305].requiredRaces = 2
player.race = 2
local masks = library.Enum
library.Enum = nil
assert(Model.Attach())
assert(#Model.Quests(ada) == 1, "the plain race encoding without that table")
library.Enum = masks
assert(Model.Attach())
player.race = 1
print("questgivers: ok")
