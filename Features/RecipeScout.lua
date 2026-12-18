---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- Recipe Scout: within 100 yards of a trainer, a vendor or a creature that sells or drops a recipe the character can
-- still learn, a card names it. QuestieDB gives the locations and the character's professions the ranks; the
-- trainer syllabuses and scroll requirements are Data/RecipeScout*.lua. The index is built in 1 ms slices after a
-- change to the character's skills, level or standing, and the card is placed from a 1 second ticker that exists
-- only while the feature is on (UI/RecipeScoutCard.lua draws it).

local KEY = "recipeScout"
-- This feature was the separate addon Recipe Scout Forever. While that addon is still installed it draws its own
-- card, so this one stands down.
local OLD_ADDON = { addon = "RecipeScoutForever", title = "Recipe Scout Forever" }
local RANGE, CHUNK = 100, 32

-- QuestieDB with the NPC and item tables the index reads, or nil.
---@return TFQuestieDB?
local function Library()
	local db = ns.QuestieDB()
	return db and db.Npc and db.Item and db.Support and db or nil
end

ns.Feature({
	key = KEY,
	category = "Interface",
	section = "Spells and training",
	name = "Show nearby recipes",
	tooltip = "Show a recipe card within 100 yards of a mapped source: a trainer, a vendor or a creature that "
		.. "teaches, sells or drops a recipe you can still learn. Click the card to set a waypoint. "
		.. "Needs Questie, or its QuestieDB addon on its own.",
	default = false,
	conflicts = { OLD_ADDON },
	needs = { title = "QuestieDB", check = Library },
})

---@class TFRecipeScout
local Scout = {}
ns.RecipeScout = Scout

local NPC_FIELDS = { "name", "spawns", "friendlyToFaction", "factionID" }
local ITEM_FIELDS = { "vendors", "npcDrops", "requiredLevel" }
local SIDES = { Alliance = "A", Horde = "H" }
-- The profession spell that names each skill line, so a localised profession name finds its line.
local PROFESSION_SPELLS = {
	[40] = 2842,
	[129] = 3273,
	[182] = 2366,
	[393] = 8613,
	[164] = 2018,
	[165] = 2108,
	[171] = 2259,
	[185] = 2550,
	[186] = 2575,
	[197] = 3908,
	[202] = 4036,
	[333] = 7411,
	[356] = 7620,
}

local L = ns.L

-- What a source does, in the player's words.
---@param kind "Trainer"|"Vendor"|"Creature spawn"
---@return string
function Scout.KindLabel(kind)
	if kind == "Trainer" then
		return L["Trainer"]
	elseif kind == "Vendor" then
		return L["Vendor"]
	end
	return L["Creature spawn"]
end

-- Index only recipes within the character's ranks. Each chunk yields to the client before continuing.
---@param db TFQuestieDB
---@param MapOf fun(area: integer): integer?
---@param ranks table<integer, integer> skill by skill line
---@param level integer
---@param faction string
---@param known fun(spell: integer): boolean?
---@param current fun(): boolean false once a newer build has replaced this one
---@param finish fun(maps: table<integer, table[]>)
function Scout.Build(db, MapOf, ranks, level, faction, known, current, finish)
	local byNPC, maps = {}, {}
	local function offer(npc, kind, spell)
		local source = byNPC[npc]
		if not source then
			source = { id = npc, offers = {} }
			byNPC[npc] = source
		end
		source.offers[kind] = source.offers[kind] or {}
		source.offers[kind][spell] = true
	end
	local standings = {}
	local function standing(factionID)
		if not standings[factionID] then
			local info = C_Reputation.GetFactionDataByID(factionID)
			standings[factionID] = info and info.reaction or 0
		end
		return standings[factionID]
	end
	local function pattern(spell, scroll, rank)
		local id, skill, ability, minLevel, rep, minimum = unpack(scroll)
		if rank < skill or level < minLevel or (ability > 0 and not known(ability)) then
			return
		end
		if rep > 0 and standing(rep) < minimum then
			return
		end
		local item = db.Item.GetAll(id, ITEM_FIELDS) or {}
		if level < (item[3] or 0) then
			return
		end
		for _, npc in ipairs(item[1] or {}) do
			offer(npc, "Vendor", spell)
		end
		local drops = item[2]
		if not drops or not next(drops) then
			drops = ns.RecipeScoutNamedDrops[id]
		end
		for _, npc in ipairs(drops or {}) do
			offer(npc, "Creature spawn", spell)
		end
	end
	local function recipe(spell, row)
		local rank = ranks[row[1]]
		if not rank or known(spell) then
			return
		end
		if row[2] > 0 and rank >= row[3] and level >= row[4] then
			for _, npc in ipairs(ns.RecipeScoutTrainerSets[row[2]]) do
				local ability = ns.RecipeScoutTrainerAbilities[npc]
				if not ability or known(ability) then
					offer(npc, "Trainer", spell)
				end
			end
		end
		for _, scroll in ipairs(ns.RecipeScoutPatterns[spell] or {}) do
			pattern(spell, scroll, rank)
		end
	end
	local function place(id, source)
		local record = db.Npc.GetAll(id, NPC_FIELDS)
		if not record or not record[1] then
			return
		end
		local side = record[3]
		local rep = ns.RecipeScoutReputations[record[4]]
		local approachable = side == "AH" or side == SIDES[faction] or (not side and rep and standing(rep) >= 4)
		if not approachable then
			source.offers.Trainer, source.offers.Vendor = nil, nil
		end
		if not next(source.offers) then
			return
		end
		source.name = record[1]
		for area, positions in pairs(record[2] or {}) do
			local map = MapOf(area)
			if map and map > 0 then
				local points = maps[map] or {}
				maps[map] = points
				for _, coord in ipairs(positions) do
					local x, y = coord[1], coord[2]
					if x and y and x >= 0 and y >= 0 and x <= 100 and y <= 100 then
						points[#points + 1] = { source = source, x = x / 100, y = y / 100 }
					end
				end
			end
		end
	end
	local rows, visit, cursor = ns.RecipeScoutRecipes, recipe, nil
	local function step()
		if not current() then
			return
		end
		local start = debugprofilestop()
		for _ = 1, CHUNK do
			local value
			cursor, value = next(rows, cursor)
			if cursor then
				visit(cursor, value)
			elseif rows == ns.RecipeScoutRecipes then
				rows, visit = byNPC, place
			else
				finish(maps)
				return
			end
			if debugprofilestop() - start >= 1 then
				break
			end
		end
		C_Timer.After(0, step)
	end
	step()
end

-- The closest mapped spawn of each source within range, nearest first.
---@param points table[]?
---@param px number
---@param py number
---@param width number
---@param height number
---@return table[]
function Scout.Nearby(points, px, py, width, height)
	local found, nearest = {}, {}
	for _, point in ipairs(points or {}) do
		local dx, dy = (point.x - px) * width, (point.y - py) * height
		local distance = dx * dx + dy * dy
		local id = point.source.id
		if distance <= RANGE * RANGE and (not nearest[id] or distance < nearest[id].distance) then
			nearest[id] = { point = point, distance = distance }
		end
	end
	for _, entry in pairs(nearest) do
		found[#found + 1] = entry
	end
	table.sort(found, function(a, b)
		if a.distance ~= b.distance then
			return a.distance < b.distance
		end
		return a.point.source.id < b.point.source.id
	end)
	return found
end

-- The skill of each profession the character has, by skill line.
---@return table<integer, integer>
local function Ranks()
	local result, lines = {}, {}
	for line, spell in pairs(PROFESSION_SPELLS) do
		local name = C_Spell.GetSpellName(spell)
		if name then
			lines[name] = line
		end
	end
	for _, index in pairs({ GetProfessions() }) do
		local name, _, skill, _, _, _, reported = GetProfessionInfo(index)
		local line = lines[name] or ns.RecipeScoutParentSkills[reported] or reported
		if line and skill then
			result[line] = skill
		end
	end
	return result
end

-- The recipes this character has learned: what the profession window reported, kept across sessions.
---@return table<integer, boolean>
local function Learned()
	return TweaksForeverCharDB.recipeScoutKnown
end

---@param spell integer
---@return boolean?
local function Known(spell)
	return Learned()[spell] or C_SpellBook.IsSpellKnown(spell)
end

local ticker
local maps, generation, pending, dirty, sawProfessions = nil, 0, false, false, false
local reading -- the read of the profession window in progress, a fresh table for each one
local lastMap, lastX, lastY

local function Update()
	local card = ns.RecipeScoutCard
	if not maps or InCombatLockdown() then
		lastMap = nil
		card.Show(nil, {})
		return
	end
	local map = C_Map.GetBestMapForUnit("player")
	local pos = map and C_Map.GetPlayerMapPosition(map, "player")
	if not map or not pos then
		lastMap = nil
		card.Show(nil, {})
		return
	end
	local x, y = pos:GetXY()
	if map == lastMap and x == lastX and y == lastY then
		return
	end
	local width, height = C_Map.GetMapWorldSize(map)
	if not width or not height or width <= 0 or height <= 0 then
		lastMap = nil
		card.Show(nil, {})
		return
	end
	lastMap, lastX, lastY = map, x, y
	card.Show(map, Scout.Nearby(maps[map], x, y, width, height))
end

-- Drop the index, any build and any read of the profession window in flight, and hide the card.
local function Clear()
	generation = generation + 1
	maps, pending, dirty, reading = nil, false, false, nil
	Update()
end

local function Rebuild()
	local db, MapOf = ns.QuestieSource.Zones()
	if not ns.Active(KEY) or not db or not db.Item or not MapOf or InCombatLockdown() then
		Clear()
		return
	end
	if pending then
		dirty = true
		return
	end
	pending = true
	generation = generation + 1
	local token = generation
	C_Timer.After(0.2, function()
		if token ~= generation then
			return
		end
		dirty = false
		local skills = Ranks()
		-- At login the roster can still be empty. Once professions have appeared, an empty roster
		-- can also mean the player dropped their last profession.
		if sawProfessions or next(skills) then
			sawProfessions = true
			for spell in pairs(Learned()) do
				local row = ns.RecipeScoutRecipes[spell]
				if not row or not skills[row[1]] then
					Learned()[spell] = nil
				end
			end
		end
		Scout.Build(db, MapOf, skills, UnitLevel("player"), UnitFactionGroup("player"), Known, function()
			return token == generation
		end, function(result)
			maps, lastMap, pending = result, nil, false
			Update()
			if dirty then
				Rebuild()
			end
		end)
	end)
end

-- Some crafts are learned in the profession list without being exposed as spellbook spells. Read the open window's
-- recipes in 1 ms slices and save them only once the whole list has been read, so a read that is replaced or
-- stopped leaves the saved recipes as they were.
local function ReadBook()
	local token, seen, index = {}, {}, 0
	local ids
	reading = token
	local function step()
		if token ~= reading then
			return
		end
		-- While the window moves to another profession its list is not settled; the list update that follows reads it.
		if
			C_TradeSkillUI.IsTradeSkillLinked()
			or C_TradeSkillUI.IsTradeSkillGuild()
			or C_TradeSkillUI.IsDataSourceChanging()
		then
			reading = nil
			return
		end
		local start = debugprofilestop()
		-- Some profession windows expose only their visible recipes. Update just those entries.
		ids = ids or (C_TradeSkillUI.GetAllRecipeIDs or C_TradeSkillUI.GetFilteredRecipeIDs)() or {}
		while index < #ids do
			index = index + 1
			local spell = ids[index]
			local info = ns.RecipeScoutRecipes[spell] and C_TradeSkillUI.GetRecipeInfo(spell)
			if info then
				seen[spell] = info.learned or false
			end
			if debugprofilestop() - start >= 1 then
				break
			end
		end
		if index < #ids then
			C_Timer.After(0, step)
			return
		end
		reading = nil
		local known, changed = Learned(), false
		for spell, learned in pairs(seen) do
			if (known[spell] or false) ~= learned then
				known[spell], changed = learned or nil, true
			end
		end
		if changed then
			Rebuild()
		end
	end
	C_Timer.After(0, step)
end

-- The ticker exists only while the feature is on.
local function Apply()
	local on = ns.Active(KEY)
	if on and not ticker then
		ticker = C_Timer.NewTicker(1, Update)
		Rebuild()
	elseif not on and ticker then
		ticker:Cancel()
		ticker = nil
		Clear()
	end
end

-- Carry over Recipe Scout Forever's settings and, for this character, the recipes it saw learned.
local function Migrate()
	local old = RecipeScoutForeverDB
	if type(old) == "table" and not ns.db.recipeScoutMigrated then
		ns.db[KEY] = old.enabled ~= false
		ns.db.recipeScoutMigrated = true
	end
	local char = TweaksForeverCharDB
	char.recipeScoutKnown = char.recipeScoutKnown or {}
	if type(RecipeScoutKnown) == "table" and not char.recipeScoutKnownMigrated then
		for spell, learned in pairs(RecipeScoutKnown) do
			char.recipeScoutKnown[spell] = learned
		end
		char.recipeScoutKnownMigrated = true
	end
end

local function Changed()
	if ns.Active(KEY) then
		Rebuild()
	end
end

for _, event in ipairs({
	"PLAYER_ENTERING_WORLD",
	"SKILL_LINES_CHANGED",
	"SPELLS_CHANGED",
	"PLAYER_LEVEL_UP",
	"UPDATE_FACTION",
	"PLAYER_REGEN_ENABLED",
}) do
	ns.On(event, Changed)
end
ns.On("PLAYER_REGEN_DISABLED", function()
	if ticker then
		Clear()
	end
end)
ns.On("NEW_RECIPE_LEARNED", function(spell)
	if ns.Active(KEY) then
		if ns.RecipeScoutRecipes[spell] then
			Learned()[spell] = true
		end
		-- A read in progress may have passed this recipe before it was learned.
		if reading then
			ReadBook()
		end
		Rebuild()
	end
end)
for _, event in ipairs({ "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED" }) do
	ns.On(event, function()
		if ns.Active(KEY) and not InCombatLockdown() then
			ReadBook()
		end
	end)
end
ns.On("TRADE_SKILL_CLOSE", function()
	reading = nil
end)

ns.Init(function()
	Migrate()
	if Questie and Questie.API and Questie.API.RegisterOnReady then
		Questie.API.RegisterOnReady(Changed)
	end
	ns.OnSettingChanged(KEY, Apply)
	hooksecurefunc(ns, "RefreshConflicts", Apply)
	Apply()
end)
