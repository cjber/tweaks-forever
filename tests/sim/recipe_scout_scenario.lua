-- luacheck: read globals scenario ADDON
-- Recipe Scout through the client with a stub QuestieDB: ticking the setting starts the ticker and shows the nearby
-- trainer's card, a click sets a waypoint, combat hides the card, the profession window and a new recipe update the
-- saved book, dropping the last profession forgets it, and unticking stops the ticker. An old Recipe Scout Forever
-- save turns the feature on and brings its recipes over once, and the feature stands down while that addon is loaded.
local function Namespace(sim)
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			return entry.ns
		end
	end
	error("Tweaks Forever loaded")
end

-- A QuestieDB with one trainer at 30, 40 on map 18, and a character who has Leatherworking and every spell but one.
local function StubClient(sim, opts)
	opts = opts or {}
	local G = sim.G
	local flavour, loaded = G.C_AddOns.GetAddOnMetadata, { RecipeScoutForever = opts.oldAddon }
	G.C_AddOns.GetAddOnMetadata = function(name, key)
		if name == "QuestieDB" and key == "X-Flavor" then
			return "Forever"
		end
		return flavour(name, key)
	end
	local isLoaded = G.C_AddOns.IsAddOnLoaded
	G.C_AddOns.IsAddOnLoaded = function(name)
		if loaded[name] ~= nil then
			return loaded[name]
		end
		return isLoaded(name)
	end
	local npc = { "Test trainer", { [88] = { { 30, 40 } } }, "A" }
	local library = {
		Item = { GetAll = function() end },
		Npc = {
			GetAll = function(id)
				if id == 223 then
					return npc
				end
			end,
			IdsByName = function() end,
		},
		Quest = { GetAll = function() end, IdsByName = function() end },
		Support = {
			Get = function()
				return {
					private = {
						areaIdToUiMapId = "return {[88]=18}",
						areaIdToUiMapIdOverride = "return {}",
						subZoneToParentZone = "return {}",
					},
				}
			end,
		},
	}
	G.GetLibQuestieDB = function()
		return library
	end
	G.GetProfessions = function()
		return nil, 2
	end
	G.GetProfessionInfo = function()
		return "Leatherworking", 0, 20, 75, nil, nil, 165
	end
	G.UnitFactionGroup = function()
		return "Alliance"
	end
	G.UnitLevel = function()
		return 20
	end
	G.C_SpellBook.IsSpellKnown = function(spell)
		return spell ~= 2153
	end
	G.C_Spell.GetSpellName = function(spell)
		if spell == 2153 then
			return "Handstitched Leather Pants"
		end
	end
	G.C_Map.GetBestMapForUnit = function()
		return 18
	end
	G.C_Map.GetPlayerMapPosition = function()
		return {
			GetXY = function()
				return 0.30, 0.40
			end,
		}
	end
	G.C_Map.GetMapWorldSize = function()
		return 2000, 1500
	end
	G.C_Map.CanSetUserWaypointOnMap = function(map)
		return map == 18
	end
	local result = { loaded = loaded }
	G.C_Map.SetUserWaypoint = function(point)
		result.target = point
	end
	G.C_SuperTrack.SetSuperTrackedUserWaypoint = function(value)
		result.tracked = value
	end
	return result
end

local function Tick(sim, on)
	local setting = assert(sim.G.Settings.GetSetting("TweaksForever_recipeScout"), "the setting is registered")
	sim:input(function()
		setting:SetValue(on)
	end)
	sim:advance(5)
end

scenario("the nearby trainer card sets a waypoint and hides in combat", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	local G = sim.G
	local client = StubClient(sim)
	sim:login()
	sim:advance(5)
	local ns = Namespace(sim)
	assert(ns.db.recipeScout == false, "off by default")
	assert(G.TweaksForeverRecipeScoutCard == nil, "off, no card is made")
	Tick(sim, true)
	local card = assert(G.TweaksForeverRecipeScoutCard, "nearby trainer card created")
	assert(card:IsShown(), "nearby card shown")
	sim:event("SKILL_LINES_CHANGED")
	assert(card:IsShown(), "skill updates retain the current source during the rebuild")
	card:GetScript("OnMouseUp")(card, "LeftButton")
	local target = client.target
	assert(target and target.uiMapID == 18 and client.tracked, "source waypoint tracked")
	assert(target.position.x == 0.30 and target.position.y == 0.40, "points to the trainer")
	sim:enterCombat()
	assert(not card:IsShown(), "card hidden during combat")
	sim:leaveCombat()
	sim:advance(5)
	assert(card:IsShown(), "the card returns after combat")

	local known = G.TweaksForeverCharDB.recipeScoutKnown
	G.C_TradeSkillUI.GetAllRecipeIDs = nil
	G.C_TradeSkillUI.GetFilteredRecipeIDs = function()
		return { 2153 }
	end
	G.C_TradeSkillUI.GetRecipeInfo = function()
		return { learned = true }
	end
	sim:event("TRADE_SKILL_LIST_UPDATE")
	sim:advance(5)
	assert(not card:IsShown() and known[2153], "visible learned recipes remove the card")
	known[2153] = nil
	sim:event("NEW_RECIPE_LEARNED", 2153)
	assert(known[2153], "learning a new recipe updates the saved book")
	G.GetProfessions = function() end
	sim:event("SKILL_LINES_CHANGED")
	sim:advance(5)
	assert(not known[2153], "dropping the last profession forgets its recipes")

	Tick(sim, false)
	assert(not card:IsShown(), "unticking hides the card")
	sim:expectNoErrors(ADDON)
end)

scenario("Recipe Scout Forever's save turns it on and brings its recipes over once", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	local G = sim.G
	StubClient(sim)
	G.RecipeScoutForeverDB = { enabled = true }
	G.RecipeScoutKnown = { [2153] = true }
	sim:login()
	sim:advance(5)
	local ns = Namespace(sim)
	assert(ns.db.recipeScout == true and ns.db.recipeScoutMigrated == true, "the old save turns the feature on")
	assert(G.TweaksForeverCharDB.recipeScoutKnown[2153] == true, "its learned recipes come over")
	-- 2153 is known, so the trainer has nothing to offer and no card is made.
	assert(G.TweaksForeverRecipeScoutCard == nil or not G.TweaksForeverRecipeScoutCard:IsShown())

	-- A later login keeps the player's own choice.
	ns.db.recipeScout = false
	sim = sim:reload()
	ns = Namespace(sim)
	assert(ns.db.recipeScout == false, "carried over once")
	sim:expectNoErrors(ADDON)
end)

scenario("it stands down while Recipe Scout Forever is loaded", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	local G = sim.G
	StubClient(sim, { oldAddon = true })
	G.RecipeScoutForeverDB = { enabled = true }
	sim:login()
	sim:advance(5)
	local ns = Namespace(sim)
	assert(ns.db.recipeScout == true and ns.ConflictOf("recipeScout") == "Recipe Scout Forever")
	assert(not ns.Active("recipeScout"), "the standalone addon owns the card")
	assert(G.TweaksForeverRecipeScoutCard == nil, "no card of its own")
	sim:expectNoErrors(ADDON)
end)
