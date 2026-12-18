-- luacheck: ignore 212/self 631
-- Features/RecipeScout.lua: the index (trainers, vendors, named drops, every gate on a recipe), the nearby read, the
-- ticker that exists only while the feature is on, the carry-over from Recipe Scout Forever and the card's pages.
-- tests/sim/recipe_scout_scenario.lua runs it through the client.
local pending = {}
local function Drain()
	while #pending > 0 do
		table.remove(pending, 1)()
	end
end

-- The generated data is read as the addon reads it.
local data = {}
for _, file in ipairs({ "RecipeScoutRecipes", "RecipeScoutPatterns" }) do
	setfenv(assert(loadfile("Data/" .. file .. ".lua")), setmetatable({}, { __index = _G }))("TweaksForever", data)
end
local row = data.RecipeScoutRecipes[2153]
assert(row[3] == 15 and data.RecipeScoutTrainerSets[row[2]][1] == 223, "Handstitched Leather Pants: trainer 223 at 15")
assert(data.RecipeScoutPatterns[2158][1][1] == 2406)
assert(data.RecipeScoutPatterns[19068][1][1] == 15742 and data.RecipeScoutPatterns[19068][2][1] == 20253)
assert(data.RecipeScoutPatterns[19068][2][5] == 576 and data.RecipeScoutPatterns[19068][2][6] == 5)
assert(data.RecipeScoutParentSkills[2947] == 393 and data.RecipeScoutPatterns[1262985][1][1] == 273098)

local function Load(opts)
	opts = opts or {}
	local db = opts.db or {}
	local char = opts.char or {}
	local state = { combat = false, reaction = 4, conflict = false, library = true, shown = {}, tickers = {} }
	state.clock, state.reads, state.lists, state.indexes = 0, 0, 0, 0
	local handlers, inits, features, hooks, changed = {}, {}, {}, {}, nil
	local reaction = function()
		return { reaction = state.reaction }
	end
	local npcs = opts.npcs or {}
	local library = {
		Item = {
			GetAll = function(id)
				return opts.items and opts.items[id]
			end,
		},
		Npc = {
			GetAll = function(id)
				return npcs[id]
			end,
		},
		Support = { Get = function() end },
	}
	local ns
	ns = {
		db = db,
		L = setmetatable({}, {
			__index = function(_, phrase)
				return phrase
			end,
		}),
		Feature = function(feature)
			features[feature.key] = feature
		end,
		Init = function(fn)
			inits[#inits + 1] = fn
		end,
		On = function(event, fn)
			handlers[event] = handlers[event] or {}
			table.insert(handlers[event], fn)
		end,
		Active = function(key)
			return not not db[key] and not state.conflict and not state.missing
		end,
		OnSettingChanged = function(key, fn)
			assert(key == "recipeScout")
			changed = fn
		end,
		RefreshConflicts = function() end,
		QuestieDB = function()
			return state.library and library or nil
		end,
		QuestieSource = {
			Zones = function()
				if state.library then
					return library, function(area)
						return opts.maps and opts.maps[area]
					end
				end
			end,
		},
		RecipeScoutCard = {
			Show = function(map, found)
				state.shown = { map = map, found = found }
			end,
		},
	}
	for name, value in pairs(data) do
		ns[name] = opts.data and opts.data[name] or value
	end
	local env = setmetatable({
		TweaksForeverCharDB = char,
		RecipeScoutForeverDB = opts.old,
		RecipeScoutKnown = opts.oldKnown,
		debugprofilestop = function()
			return state.clock
		end,
		C_Timer = {
			After = function(_, callback)
				pending[#pending + 1] = callback
			end,
			NewTicker = function(_, callback)
				local ticker = { callback = callback }
				function ticker:Cancel()
					self.cancelled = true
				end
				state.tickers[#state.tickers + 1] = ticker
				return ticker
			end,
		},
		C_Reputation = { GetFactionDataByID = reaction },
		C_Spell = { GetSpellName = function() end },
		C_SpellBook = {
			IsSpellKnown = function(spell)
				return state.spells and state.spells[spell]
			end,
		},
		C_TradeSkillUI = {
			IsTradeSkillLinked = function()
				return state.linked == true
			end,
			IsDataSourceChanging = function()
				return state.changing == true
			end,
			IsTradeSkillGuild = function()
				return false
			end,
			GetAllRecipeIDs = function()
				state.lists = state.lists + 1
				return state.book or {}
			end,
			-- 0.06 ms a recipe, about what the client took in game.
			GetRecipeInfo = function(spell)
				state.clock, state.reads = state.clock + 0.06, state.reads + 1
				return { learned = state.learned and state.learned[spell] }
			end,
		},
		C_Map = {
			GetBestMapForUnit = function()
				return 18
			end,
			GetPlayerMapPosition = function()
				return {
					GetXY = function()
						return state.x or 0.5, 0.5
					end,
				}
			end,
			GetMapWorldSize = function()
				return 2000, 1000
			end,
		},
		GetProfessions = function()
			state.indexes = state.indexes + 1
			return state.professions and 1 or nil
		end,
		GetProfessionInfo = function()
			return "Leatherworking", 0, state.skill or 40, 75, nil, nil, 165
		end,
		UnitLevel = function()
			return state.level or 20
		end,
		UnitFactionGroup = function()
			return "Alliance"
		end,
		InCombatLockdown = function()
			return state.combat
		end,
		Questie = nil,
		hooksecurefunc = function(target, name, fn)
			assert(target == ns and name == "RefreshConflicts", "only this addon's own RefreshConflicts is hooked")
			hooks[#hooks + 1] = fn
		end,
	}, { __index = _G })
	setfenv(assert(loadfile("Features/RecipeScout.lua")), env)("TweaksForever", ns)
	local t = { ns = ns, env = env, db = db, char = char, state = state, feature = features.recipeScout }
	function t.init()
		for _, fn in ipairs(inits) do
			fn()
		end
	end
	function t.fire(event, ...)
		for _, fn in ipairs(handlers[event] or {}) do
			fn(...)
		end
	end
	function t.toggle(on)
		db.recipeScout = on
		changed()
	end
	function t.refresh()
		for _, fn in ipairs(hooks) do
			fn()
		end
	end
	function t.live()
		local n = 0
		for _, ticker in ipairs(state.tickers) do
			n = n + (ticker.cancelled and 0 or 1)
		end
		return n
	end
	return t
end

-- The registration: off by default, needs QuestieDB, stands down for the standalone addon.
local t = Load()
local feature = t.feature
assert(feature.default == false and feature.category == "Interface" and feature.section == "Spells and training")
assert(feature.needs.title == "QuestieDB")
assert(feature.conflicts[1].addon == "RecipeScoutForever")
assert(feature.needs.check() ~= nil)
t.state.library = false
assert(feature.needs.check() == nil, "no QuestieDB, nothing to read")

-- The index. Alliance trainers and vendors, a mob, a named drop and a vendor behind a reputation, within 100 yards.
local npcs = {
	[20] = { "Trainer", { [88] = { { 50, 50 }, { 50.1, 50 }, { -1, -1 } } }, "A" },
	[21] = { "Other faction", { [88] = { { 50, 50 } } }, "H" },
	[22] = { "Specialist", { [88] = { { 50, 50 } } }, "AH" },
	[34] = { "Timbermaw vendor", { [88] = { { 50, 50 } } }, nil, 414 },
	[31] = { "Vendor", { [88] = { { 48, 52 } } }, "AH" },
	[32] = { "Mob", { [88] = { { 51, 50 } } } },
	[33] = { "Named drop", { [88] = { { 52, 50 } } } },
}
local recipes = {
	[1] = { 165, 1, 15, 10 },
	[2] = { 165, 0, 0, 0 },
	[3] = { 999, 1, 1, 0 },
	[4] = { 165, 0, 0, 0 },
}
local fixtures = {
	npcs = npcs,
	maps = { [88] = 18 },
	items = {
		[42] = { { 31 }, { 32 }, 20 },
		[44] = { { 34 } },
	},
	data = {
		RecipeScoutPatterns = {
			[2] = { { 42, 40, 9, 0, 0, 0 }, { 44, 40, 9, 0, 576, 5 } },
			[4] = { { 43, 40, 0, 0, 0, 0 } },
		},
		RecipeScoutReputations = data.RecipeScoutReputations,
		RecipeScoutRecipes = recipes,
		RecipeScoutTrainerSets = { { 20, 21, 22 } },
		RecipeScoutTrainerAbilities = { [22] = 10 },
		RecipeScoutNamedDrops = { [43] = { 33 } },
	},
}
fixtures.data.RecipeScoutReputations = { [414] = 576 }
local s = Load(fixtures)
local function Scan(rank, level, spells)
	local maps
	s.ns.RecipeScout.Build(
		s.ns.QuestieDB(),
		function(area)
			return fixtures.maps[area]
		end,
		{ [165] = rank },
		level,
		"Alliance",
		function(id)
			return spells[id]
		end,
		function()
			return true
		end,
		function(value)
			maps = value
		end
	)
	Drain()
	return s.ns.RecipeScout.Nearby(maps[18], 0.5, 0.5, 2000, 1000)
end
assert(#Scan(14, 60, {}) == 0, "below the trainer's skill")
assert(#Scan(70, 9, { [4] = true }) == 0, "below the scroll's level")
local found = Scan(40, 20, { [9] = true })
assert(#found == 4 and found[1].point.source.offers.Trainer[1], "trainer, vendor, mob and named drop")
assert(found[2].point.source.offers["Creature spawn"][2])
assert(found[3].point.source.offers["Creature spawn"][4])
assert(found[4].point.source.offers.Vendor[2])
s.state.reaction = 5
assert(#Scan(40, 20, { [9] = true }) == 5, "eligible alternate vendor at Friendly")
assert(#Scan(40, 20, { [1] = true, [2] = true, [4] = true }) == 0, "learned recipes are not offered")
assert(#s.ns.RecipeScout.Nearby({ found[1].point }, 0.70, 0.5, 2000, 1000) == 0, "beyond 100 yards")
assert(#s.ns.RecipeScout.Nearby({ found[1].point }, 0.5, 0.51, 2000, 1000) == 1, "within 100 yards")
assert(s.ns.RecipeScout.KindLabel("Trainer") == "Trainer" and s.ns.RecipeScout.KindLabel("Creature spawn") ~= "")

-- Off by default: no ticker, no work, and the events do nothing.
local function Live(opts)
	local f = Load(opts or fixtures)
	f.state.professions = true
	f.state.spells = { [10] = false }
	f.init()
	return f
end
local f = Live()
assert(f.live() == 0 and f.state.shown.map == nil, "off: no ticker and no card")
f.fire("PLAYER_ENTERING_WORLD")
f.fire("SKILL_LINES_CHANGED")
f.fire("TRADE_SKILL_LIST_UPDATE")
assert(#pending == 0, "off: events book no work")

-- On: the ticker starts once and the card follows the index; off again: the ticker stops and the card is gone.
f.toggle(true)
assert(f.live() == 1, "on: one ticker")
f.refresh()
f.refresh()
assert(f.live() == 1, "a conflict refresh while on starts nothing more")
Drain()
f.state.ticker = f.state.tickers[1]
f.state.ticker.callback()
assert(f.state.shown.map == 18 and f.state.shown.found[1], "the nearby source is shown")
f.state.x = 0.9
f.state.ticker.callback()
assert(#f.state.shown.found == 0, "away from every source the card is gone")
f.toggle(false)
assert(f.live() == 0 and f.state.tickers[1].cancelled, "off: the ticker is cancelled")
assert(f.state.shown.map == nil and #f.state.shown.found == 0)
f.fire("SPELLS_CHANGED")
assert(#pending == 0, "off again: events book no work")

-- A conflict (the standalone addon loaded) and a missing QuestieDB stop it the same way, and clearing them restarts.
f.toggle(true)
Drain()
assert(f.live() == 1)
f.state.conflict = true
f.refresh()
assert(f.live() == 0 and f.state.shown.map == nil, "the old addon loaded: stands down")
f.state.conflict = false
f.refresh()
Drain()
assert(f.live() == 1, "the old addon gone: back on")
f.state.missing = true
f.refresh()
assert(f.live() == 0, "QuestieDB missing: stands down")

-- Combat hides the card and stops the index; leaving it rebuilds.
local c = Live()
c.toggle(true)
Drain()
c.state.tickers[1].callback()
assert(c.state.shown.found[1])
c.state.combat = true
c.fire("PLAYER_REGEN_DISABLED")
assert(c.state.shown.map == nil and #c.state.shown.found == 0, "combat hides the card")
c.fire("PLAYER_REGEN_ENABLED")
assert(#pending == 0, "no index is built while in combat")
c.state.combat = false
c.fire("PLAYER_REGEN_ENABLED")
Drain()
c.state.x = 0.5
c.state.tickers[1].callback()
assert(c.state.shown.found[1], "out of combat the card returns")

-- Learned recipes are kept per character: the profession window's report, a new recipe, and a dropped profession.
c.state.book, c.state.learned = { 1 }, { [1] = true }
c.fire("TRADE_SKILL_LIST_UPDATE")
Drain()
assert(c.char.recipeScoutKnown[1] == true, "the profession window's learned recipes are saved on the character")
c.char.recipeScoutKnown[1] = nil
c.fire("NEW_RECIPE_LEARNED", 1)
assert(c.char.recipeScoutKnown[1] == true, "a new recipe is saved")
c.fire("NEW_RECIPE_LEARNED", 999)
assert(c.char.recipeScoutKnown[999] == nil, "a spell this addon does not track is not saved")
c.state.professions = false
c.fire("SKILL_LINES_CHANGED")
Drain()
assert(c.char.recipeScoutKnown[1] == nil, "dropping the last profession forgets its recipes")

-- The profession window is read in 1 ms slices and saved in one go at the end.
do
	local COUNT = 400
	local book, learned, rows = {}, {}, { [1001] = { 185, 0, 0, 0 } }
	for spell = 1, COUNT do
		book[spell], learned[spell], rows[spell] = spell, spell % 2 == 1, { 165, 0, 0, 0 }
	end
	local large = { data = { RecipeScoutRecipes = rows, RecipeScoutPatterns = {} } }
	-- A character with the feature on, recipe 2 saved earlier and the window just opened.
	local function Open()
		local w = Live(large)
		w.toggle(true)
		Drain()
		w.char.recipeScoutKnown = { [2] = true }
		w.state.book, w.state.learned = book, learned
		w.state.reads, w.state.lists, w.state.indexes = 0, 0, 0
		w.fire("TRADE_SKILL_LIST_UPDATE")
		assert(w.state.lists == 0 and w.state.reads == 0, "the event itself reads nothing")
		return w
	end
	local function Step()
		table.remove(pending, 1)()
	end
	local function Untouched(w)
		local saved = w.char.recipeScoutKnown
		return next(saved) == 2 and saved[2] == true and next(saved, 2) == nil
	end

	local w = Open()
	local slices = 0
	while w.state.reads < COUNT do
		assert(Untouched(w), "nothing is saved before the whole list has been read")
		local reads, clock = w.state.reads, w.state.clock
		Step()
		slices = slices + 1
		assert(w.state.reads - reads <= 17 and w.state.clock - clock < 1.06, "a slice ends at 1 ms")
	end
	assert(slices == 24 and w.state.lists == 1, "a large profession takes many slices and one list")
	assert(w.char.recipeScoutKnown[1] and w.char.recipeScoutKnown[399], "the learned recipes are saved")
	assert(w.char.recipeScoutKnown[2] == nil, "a recipe the window says is not learned is dropped")
	Drain()
	assert(w.state.indexes == 1, "the index is rebuilt once")
	w.fire("TRADE_SKILL_LIST_UPDATE")
	Drain()
	assert(w.state.reads == 2 * COUNT and w.state.indexes == 1, "nothing new in the window: no rebuild")

	-- A newer list update replaces the read.
	w = Open()
	Step()
	w.state.book = { 1, 3 }
	w.fire("TRADE_SKILL_LIST_UPDATE")
	Drain()
	assert(w.state.lists == 2 and w.state.reads == 17 + 2, "the old read stops and the new list is read")
	assert(w.char.recipeScoutKnown[3] and w.char.recipeScoutKnown[5] == nil, "only the new list is saved")
	assert(w.char.recipeScoutKnown[2] == true, "a saved recipe outside the list stays saved")
	assert(w.state.indexes == 1)

	-- Another profession mid-read: the old one's recipes are dropped unsaved and the new one's are read when ready.
	w = Open()
	Step()
	w.state.changing = true
	Step()
	assert(#pending == 0 and w.state.reads == 17, "the read stops while the window changes profession")
	w.fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
	Drain()
	assert(w.state.lists == 1 and Untouched(w), "an unsettled list is not read")
	w.state.changing, w.state.book, w.state.learned = false, { 1001 }, { [1001] = true }
	w.fire("TRADE_SKILL_LIST_UPDATE")
	w.fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
	Step()
	Step()
	assert(w.state.lists == 2, "two events in a frame read the list once")
	assert(w.char.recipeScoutKnown[1001] and w.char.recipeScoutKnown[1] == nil and w.char.recipeScoutKnown[2])
	Drain()

	-- Anything else that ends a read leaves the saved recipes alone.
	for reason, stop in pairs({
		["the window closes"] = function()
			w.fire("TRADE_SKILL_CLOSE")
		end,
		["the feature is turned off"] = function()
			w.toggle(false)
		end,
		["combat starts"] = function()
			w.state.combat = true
			w.fire("PLAYER_REGEN_DISABLED")
		end,
		["another player's profession opens"] = function()
			w.state.linked = true
		end,
	}) do
		w = Open()
		Step()
		stop()
		Drain()
		assert(w.state.reads == 17 and w.state.indexes == 0 and Untouched(w), reason)
	end

	-- A recipe learned after the read passed it is not undone.
	w = Open()
	Step()
	w.state.learned = setmetatable({ [2] = false, [4] = true }, { __index = learned })
	w.fire("NEW_RECIPE_LEARNED", 4)
	Drain()
	assert(w.char.recipeScoutKnown[4] == true and w.char.recipeScoutKnown[1] == true, "the new recipe stays saved")
end

-- The carry-over from Recipe Scout Forever: its switch once, its learned recipes once per character, nothing without it.
local fresh = Load({ db = {}, char = {} })
fresh.init()
assert(fresh.db.recipeScout == nil and fresh.db.recipeScoutMigrated == nil, "no old addon: nothing carried")
assert(type(fresh.char.recipeScoutKnown) == "table" and not fresh.char.recipeScoutKnownMigrated)
local old = Load({ db = { recipeScout = false }, char = {}, old = { enabled = true }, oldKnown = { [2153] = true } })
old.init()
assert(old.db.recipeScout == true and old.db.recipeScoutMigrated == true, "the old switch is carried")
assert(old.char.recipeScoutKnown[2153] == true and old.char.recipeScoutKnownMigrated, "its recipes are carried")
old.db.recipeScout, old.char.recipeScoutKnown[2153] = false, nil
local again = Load({ db = old.db, char = old.char, old = { enabled = true }, oldKnown = { [2153] = true } })
again.init()
assert(again.db.recipeScout == false and again.char.recipeScoutKnown[2153] == nil, "carried once")
local off = Load({ db = {}, char = {}, old = { enabled = false } })
off.init()
assert(off.db.recipeScout == false, "an old switch that was off stays off")
local second = Load({ db = old.db, char = {}, old = { enabled = true }, oldKnown = { [7] = true } })
second.init()
assert(
	second.char.recipeScoutKnown[7] == true and second.db.recipeScout == false,
	"another character brings its recipes"
)

-- The card: five lines a page, the wheel turns pages, a click sets a waypoint, and a page holds still across a redraw.
do
	local lines, shown, scripts = {}, false, {}
	local waypoint, tracked
	local tooltip = {}
	for _, name in ipairs({ "SetOwner", "ClearAllPoints", "SetPoint", "EnableMouse", "EnableMouseWheel" }) do
		tooltip[name] = function() end
	end
	function tooltip:ClearLines()
		lines = {}
	end
	function tooltip:AddLine(text)
		lines[#lines + 1] = text
	end
	function tooltip:Show()
		shown = true
	end
	function tooltip:Hide()
		shown = false
	end
	function tooltip:IsShown()
		return shown
	end
	function tooltip:SetScript(name, fn)
		scripts[name] = fn
	end
	local panel = { open = false, hooks = {} }
	function panel:IsShown()
		return self.open
	end
	function panel:HookScript(name, fn)
		self.hooks[name] = fn
	end
	local cns = {
		L = setmetatable({}, {
			__index = function(_, phrase)
				return phrase
			end,
		}),
		RecipeScout = { KindLabel = tostring },
	}
	local cenv = setmetatable({
		SettingsPanel = panel,
		UIParent = {},
		UiMapPoint = {
			CreateFromCoordinates = function(map, x, y)
				return { map = map, x = x, y = y }
			end,
		},
		CreateFrame = function(kind, name)
			assert(kind == "GameTooltip" and name == "TweaksForeverRecipeScoutCard")
			return tooltip
		end,
		C_Spell = {
			GetSpellName = function(spell)
				return "Recipe " .. spell
			end,
		},
		C_Map = {
			CanSetUserWaypointOnMap = function()
				return true
			end,
			SetUserWaypoint = function(point)
				waypoint = point
			end,
		},
		C_SuperTrack = {
			SetSuperTrackedUserWaypoint = function(value)
				tracked = value
			end,
		},
	}, { __index = _G })
	setfenv(assert(loadfile("UI/RecipeScoutCard.lua")), cenv)("TweaksForever", cns)
	local card = cns.RecipeScoutCard
	local offers = {}
	for spell = 1, 7 do
		offers[spell] = true
	end
	local entry = { point = { x = 0.3, y = 0.4, source = { id = 5, name = "Trainer", offers = { Trainer = offers } } } }
	card.Show(18, { entry })
	assert(lines[1] == "Trainer" and lines[2] == "Recipes you can learn", "the card says its lines are recipes")
	assert(#lines == 2 + 5 + 2, "two headings, five recipes, the page and the waypoint line")
	assert(lines[8] == "Scroll for more (1/2)" and lines[9] == "Click to set a waypoint")
	scripts.OnMouseWheel(tooltip, -1)
	assert(#lines == 2 + 2 + 2 and lines[5] == "Scroll for more (2/2)", "the wheel turns to the second page")
	card.Show(18, { entry })
	assert(lines[5] == "Scroll for more (2/2)", "the same page stays across a redraw")
	scripts.OnMouseUp(tooltip, "LeftButton")
	assert(waypoint.map == 18 and waypoint.x == 0.3 and waypoint.y == 0.4 and tracked, "a click sets the waypoint")
	panel.open = true
	panel.hooks.OnShow()
	assert(not shown, "opening the settings panel hides the card")
	card.Show(18, { entry })
	assert(not shown, "a redraw while the panel is open keeps the card hidden")
	panel.open = false
	panel.hooks.OnHide()
	assert(shown and lines[1] == "Trainer", "closing the panel brings the card back")
	card.Show(nil, {})
	assert(not shown, "no sources hides the card")
	panel.hooks.OnHide()
	assert(not shown, "closing the panel with no source in range shows nothing")
end
print("recipescout: ok")
