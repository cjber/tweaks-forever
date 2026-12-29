---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- At the Dungeon: beside the Group Finder's Browse tab, the listings from the game's current search whose leader is
-- at the dungeon or in its zone (UI/AtTheDungeon.lua draws them). The Group Finder gives each player's area name (the
-- zone or the instance they stand in) and each activity's dungeon map ID; the dungeon's zone maps are
-- ns.DungeonZones, and the client names every map in the player's own language, so both sides of the comparison are
-- the client's own words. Nothing here sends anything to another player, and no state is kept: every scan reads the
-- client's latest results.

local KEY, ZONE = "atTheDungeon", "atTheDungeonZone"
-- This feature was the separate addon At the Dungeon Forever. While that addon is still installed it draws its own
-- list, so this one stands down.
local OLD_ADDON = { addon = "AtTheDungeonForever", title = "At the Dungeon Forever" }

ns.Feature({
	key = KEY,
	category = "Interface",
	section = "Group Finder",
	name = "At the Dungeon list",
	retailTooltip = "Show groups whose leader is at the dungeon beside the Premade Groups search results.",
	tooltip = "Beside the Group Finder's Browse tab, list only the listings whose players are at the dungeon or in "
		.. "its zone.",
	default = true,
	conflicts = { OLD_ADDON },
})

ns.Feature({
	key = ZONE,
	category = "Interface",
	section = "Group Finder",
	name = "Include outdoor zone",
	tooltip = "Include players in the dungeon's outdoor zone too. Players with no shown location are left out.",
	default = true,
	parent = KEY,
	conflicts = { OLD_ADDON },
})

---@class TFAtTheDungeon
local AtTheDungeon = {}
ns.AtTheDungeon = AtTheDungeon

-- The members a listing's tooltip names, up to ten as the game's own listing tooltip does.
local MAX_MEMBERS = 10

-- A map or area name as the client writes it, folded for comparison: lower case, trimmed, one space between words,
-- and without a leading "the" ("The Deadmines" and "Deadmines" compare equal). Secret or empty names are nil.
---@param name any
---@return string?
function AtTheDungeon.Normalize(name)
	local value = ns.Readable(name)
	if type(value) ~= "string" then
		return nil
	end
	value = value:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
	value = value:gsub("^the ", "")
	if value == "" then
		return nil
	end
	return value
end

---@param set table<string, boolean>
---@param name any
local function Add(set, name)
	local key = AtTheDungeon.Normalize(name)
	if key then
		set[key] = true
	end
end

-- Every name that counts as the dungeon itself for one activity: its full and short names, the wing's base name
-- before " - " or " (" ("Scarlet Monastery - Graveyard" and "Scarlet Graveyard" both name Scarlet Monastery), and the
-- instance map's own name when the client gives one. Returns two sets of normalized names: inside the dungeon, and
-- in the outdoor zone its entrance is in.
---@param activity table? one GroupFinderActivityInfo
---@param mapName fun(mapID: integer): string? names a UiMap or instance Map ID
---@return table<string, boolean> inside
---@return table<string, boolean> zone
function AtTheDungeon.AllowedFor(activity, mapName)
	local inside, zone = {}, {}
	if type(activity) ~= "table" then
		return inside, zone
	end
	for _, field in ipairs({ "fullName", "shortName" }) do
		local text = ns.Readable(activity[field])
		if type(text) == "string" then
			Add(inside, text)
			local base = text:match("^(.-)%s+%-%s+") or text:match("^(.-)%s+%(")
			if base then
				Add(inside, base)
			end
		end
	end
	local mapID = tonumber(ns.Readable(activity.mapID))
	if mapID and mapID > 0 then
		if ns.isRetail then
			-- GroupFinderActivityInfo gives a game map. The journal's seventh result
			-- is the UI map, as used by Blizzard_EncounterJournal.
			local instance = C_EncounterJournal.GetInstanceForGameMap(mapID)
			if instance then
				local name, _, _, _, _, _, uiMap = EJ_GetInstanceInfo(instance)
				Add(inside, name)
				local info = uiMap and C_Map.GetMapInfo(uiMap)
				local parent = info and info.parentMapID
				local outdoor = parent and parent > 0 and C_Map.GetMapInfo(parent)
				if outdoor and outdoor.mapType == Enum.UIMapType.Zone then
					Add(zone, outdoor.name)
				end
			end
		else
			Add(inside, mapName(mapID))
			for _, zoneMapID in ipairs(ns.DungeonZones[mapID] or {}) do
				Add(zone, mapName(zoneMapID))
			end
		end
	end
	return inside, zone
end

-- Whether an area name is at the dungeon: inside it, or in its zone when the player allows the zone. A missing
-- name is unknown and never matches, so unknown locations are left out.
---@param area any
---@param inside table<string, boolean>
---@param zone table<string, boolean>
---@param includeZone boolean
---@return boolean
function AtTheDungeon.Matches(area, inside, zone, includeZone)
	local key = AtTheDungeon.Normalize(area)
	if not key then
		return false
	end
	return inside[key] == true or (includeZone and zone[key] == true)
end

-- The client's name for a map ID, when it has one.
---@param mapID integer
---@return string?
local function MapName(mapID)
	local info = C_Map.GetMapInfo(mapID)
	if type(info) ~= "table" then
		return nil
	end
	return ns.Readable(info.name)
end

---@param activity table
---@return string?
local function ActivityLabel(activity)
	for _, field in ipairs({ "shortName", "fullName" }) do
		local text = ns.Readable(activity[field])
		if type(text) == "string" and text ~= "" then
			return text
		end
	end
end

---@param resultID integer
---@param count integer
---@return TFAtTheDungeonMember[]
local function Members(resultID, count)
	local members = {}
	for index = 1, math.min(count, MAX_MEMBERS) do
		local info = ns.Readable(C_LFGList.GetSearchResultPlayerInfo(resultID, index))
		if type(info) == "table" then
			members[#members + 1] = {
				name = ns.Readable(info.name),
				area = ns.Readable(info.areaName),
				classFile = ns.Readable(info.classFilename),
				level = ns.Readable(info.level),
			}
		end
	end
	return members
end

-- The Group Finder's current search results, kept to the listings whose leader is at the dungeon it is listed for,
-- or in that dungeon's zone when the zone setting is on. A player whose area the game does not show is left out.
---@return TFAtTheDungeonScan
function AtTheDungeon.Scan()
	local scan = { total = 0, searched = false, entries = {} }
	if ns.isRetail and ns.ChatRestricted() then
		return scan
	end
	local total, results = C_LFGList.GetFilteredSearchResults()
	scan.searched = (tonumber(ns.Readable(total)) or 0) > 0
	results = ns.Readable(results)
	if type(results) ~= "table" then
		return scan
	end
	scan.searched = scan.searched or #results > 0
	local includeZone = ns.Active(ZONE)
	local seen, activities, mapNames = {}, {}, {}
	local function CachedMapName(mapID)
		if mapNames[mapID] == nil then
			mapNames[mapID] = MapName(mapID) or false
		end
		return mapNames[mapID] or nil
	end
	local function CachedActivity(activityID)
		if activities[activityID] == nil then
			activities[activityID] = ns.Readable(C_LFGList.GetActivityInfoTable(activityID)) or false
		end
		return activities[activityID] or nil
	end
	for _, id in ipairs(results) do
		local resultID = tonumber(ns.Readable(id))
		if resultID and not seen[resultID] then
			seen[resultID] = true
			local info = ns.Readable(C_LFGList.GetSearchResultInfo(resultID))
			if type(info) == "table" and ns.Readable(info.isDelisted) ~= true then
				scan.total = scan.total + 1
				local activityIDs = ns.Readable(info.activityIDs)
				local leaderInfo = ns.Readable(C_LFGList.GetSearchResultLeaderInfo(resultID))
				if not ns.isRetail and type(leaderInfo) ~= "table" then
					leaderInfo = ns.Readable(C_LFGList.GetSearchResultPlayerInfo(resultID, 1))
				end
				if type(leaderInfo) ~= "table" then
					leaderInfo = {}
				end
				local area = ns.Readable(leaderInfo.areaName)
				local label, maxPlayers, matches = nil, 0, false
				if type(activityIDs) == "table" and AtTheDungeon.Normalize(area) then
					for _, activityID in ipairs(activityIDs) do
						local aid = tonumber(ns.Readable(activityID))
						local activity = aid and CachedActivity(aid)
						if type(activity) == "table" then
							local inside, zone = AtTheDungeon.AllowedFor(activity, CachedMapName)
							if AtTheDungeon.Matches(area, inside, zone, includeZone) then
								matches = true
								label = label or ActivityLabel(activity)
								maxPlayers = math.max(maxPlayers, tonumber(ns.Readable(activity.maxNumPlayers)) or 0)
							end
						end
					end
				end
				if
					matches
					and (
						not ns.isRetail
						or (
							ns.Readable(info.numMembers)
							and ns.Readable(info.hasSelf) ~= nil
							and ns.Readable(info.isDelisted) == false
						)
					)
				then
					local numMembers = tonumber(ns.Readable(info.numMembers)) or 1
					local leaderName = ns.Readable(info.leaderName)
					local memberName = ns.Readable(leaderInfo.name)
					scan.entries[#scan.entries + 1] = {
						id = resultID,
						name = memberName or leaderName,
						leader = leaderName or memberName,
						level = ns.Readable(leaderInfo.level),
						classFile = ns.Readable(leaderInfo.classFilename),
						area = area,
						dungeon = label or "",
						numMembers = numMembers,
						maxPlayers = maxPlayers,
						hasSelf = ns.Readable(info.hasSelf) == true,
						members = Members(resultID, numMembers),
					}
				end
			end
		end
	end
	return scan
end

-- The separate addon's saved settings load only while it is installed. The first login that finds them carries the
-- player's two choices over, once, so they still hold after that addon is removed.
ns.Init(function()
	local old = AtTheDungeonForeverDB
	if ns.isRetail or type(old) ~= "table" or ns.db.atTheDungeonMigrated then
		return
	end
	ns.db[KEY] = old.showPanel ~= false
	ns.db[ZONE] = old.includeZone ~= false
	ns.db.atTheDungeonMigrated = true
end)
