-- Features/AtTheDungeon.lua: area names fold the way the client writes them, a dungeon and its wing names count as
-- inside and its zones as the zone, an unknown location never matches; the scan keeps only listings whose leader is
-- at the dungeon, and the separate addon's saved settings carry over once.
local features, inits, db = {}, {}, { atTheDungeon = true, atTheDungeonZone = true }
local ns = {
	Feature = function(feature)
		features[feature.key] = feature
	end,
	Init = function(fn)
		inits[#inits + 1] = fn
	end,
	Active = function(key)
		return db[key] == true
	end,
	Readable = function(value)
		if value == "secret" then
			return nil
		end
		return value
	end,
	DungeonZones = { [36] = { 1436 }, [189] = { 1420 } },
	db = db,
}

local names = { [36] = "The Deadmines", [1436] = "Westfall", [189] = "Scarlet Monastery", [1420] = "Tirisfal Glades" }
local activities = {
	[799] = { fullName = "Deadmines", shortName = "Deadmines", mapID = 36, maxNumPlayers = 5 },
	[700] = { fullName = "Westfall", shortName = "Westfall", mapID = 0, maxNumPlayers = 0 },
}
local results = {}
local env = setmetatable({
	C_Map = {
		GetMapInfo = function(id)
			return names[id] and { mapID = id, name = names[id] }
		end,
	},
	C_LFGList = {
		GetFilteredSearchResults = function()
			local ids = {}
			for index, r in ipairs(results) do
				ids[index] = r.id
			end
			return #results, ids
		end,
		GetSearchResultInfo = function(id)
			for _, r in ipairs(results) do
				if r.id == id then
					return {
						activityIDs = r.activities or { 799 },
						isDelisted = r.delisted == true,
						hasSelf = r.hasSelf == true,
						numMembers = #r.members,
						leaderName = r.leaderName,
					}
				end
			end
		end,
		GetSearchResultLeaderInfo = function(id)
			for _, r in ipairs(results) do
				local leader = r.id == id and r.members[1]
				if leader then
					return { name = leader.name, areaName = leader.area, level = 20, classFilename = "WARRIOR" }
				end
			end
		end,
		GetSearchResultPlayerInfo = function(id, index)
			for _, r in ipairs(results) do
				local member = r.id == id and r.members[index]
				if member then
					return { name = member.name, areaName = member.area, level = 20, classFilename = "WARRIOR" }
				end
			end
		end,
		GetActivityInfoTable = function(id)
			return activities[id]
		end,
	},
}, { __index = _G })
setfenv(assert(loadfile("Features/AtTheDungeon.lua")), env)("TweaksForever", ns)
local A = ns.AtTheDungeon

assert(features.atTheDungeon.default == true and features.atTheDungeon.section == "Group Finder")
assert(features.atTheDungeonZone.default == true and features.atTheDungeonZone.parent == "atTheDungeon")
assert(features.atTheDungeon.conflicts[1].addon == "AtTheDungeonForever", "stands down while the old addon is loaded")

-- Names
assert(A.Normalize("The Deadmines") == "deadmines", "a leading The is ignored")
assert(A.Normalize("  The   Dead  mines ") == "dead mines", "trimmed, spaces collapsed")
assert(A.Normalize("") == nil and A.Normalize(nil) == nil and A.Normalize(123) == nil, "no name is unknown")
assert(A.Normalize("secret") == nil, "a secret name is unknown")

local function mapName(id)
	return names[id]
end
local inside, zone = A.AllowedFor({ fullName = "Deadmines", shortName = "Deadmines", mapID = 36 }, mapName)
assert(inside.deadmines and zone.westfall, "the dungeon counts as inside and its zone as the zone")
assert(A.Matches("The Deadmines", inside, zone, false), "inside matches without the zone")
assert(A.Matches("Westfall", inside, zone, true), "the zone matches when allowed")
assert(not A.Matches("Westfall", inside, zone, false), "the zone does not match when inside only")
assert(not A.Matches("Durotar", inside, zone, true), "another zone does not match")
assert(not A.Matches(nil, inside, zone, true), "an unknown location never matches")
local wing, wingZone =
	A.AllowedFor({ fullName = "Scarlet Monastery - Graveyard", shortName = "Scarlet Graveyard", mapID = 189 }, mapName)
assert(wing["scarlet monastery"] and wing["scarlet graveyard"], "a wing's base and own names count as the dungeon")
assert(wingZone["tirisfal glades"], "the wing's zone counts as the zone")
assert(A.AllowedFor({ fullName = "Dire Maul (East)", mapID = 429 }, mapName)["dire maul"], "a bracketed wing")
local zoneOnly, noZone = A.AllowedFor({ fullName = "Westfall", mapID = 0 }, mapName)
assert(zoneOnly.westfall and next(noZone) == nil, "a zone activity matches its own name")
assert(next((A.AllowedFor(nil, mapName))) == nil, "no activity gives no names")

-- The scan
results = {
	{ id = 1, members = { { name = "Alyra", area = "Westfall" } } },
	{ id = 2, members = { { name = "Bront", area = "Durotar" } } },
	{ id = 3, members = { { name = "Fen" } } },
	{
		id = 4,
		leaderName = "Dorn-Realm",
		members = { { name = "Dorn", area = "The Deadmines" }, { name = "Ela", area = "Durotar" } },
	},
	{ id = 5, delisted = true, members = { { name = "Gone", area = "Deadmines" } } },
	{ id = 6, activities = "secret", members = { { name = "Hid", area = "Deadmines" } } },
	{ id = 7, activities = { 700 }, members = { { name = "Ivo", area = "Westfall" } } },
	{ id = 8, hasSelf = true, members = { { name = "Me", area = "Deadmines" } } },
}
local function scan()
	local got = {}
	for _, entry in ipairs(A.Scan().entries) do
		got[entry.id] = entry
	end
	return got
end
local all = A.Scan()
assert(all.total == 7 and all.searched, "the total counts live results only")
local got = scan()
assert(got[1] and got[1].dungeon == "Deadmines" and got[1].area == "Westfall", "a player in the zone is listed")
assert(not got[2] and not got[3], "another zone and an unknown area are left out")
assert(got[4].numMembers == 2 and got[4].maxPlayers == 5, "a group is listed with its size")
assert(got[4].leader == "Dorn-Realm" and got[4].name == "Dorn", "the listing's leader name and the shown name")
assert(got[4].members[2].area == "Durotar", "members carry their areas for the tooltip")
assert(not got[5] and not got[6], "a delisted listing and a secret activity list are left out")
assert(got[7] and got[7].dungeon == "Westfall", "a zone listing is listed under its zone")
assert(got[8] and got[8].hasSelf, "your own listing is listed when you are there")
db.atTheDungeonZone = false
got = scan()
assert(not got[1] and got[4] and got[8], "with the zone off, only players inside stay")
db.atTheDungeonZone = true
env.C_LFGList.GetFilteredSearchResults = function()
	return 0, "secret"
end
local secret = A.Scan()
assert(secret.total == 0 and not secret.searched and #secret.entries == 0, "a secret results list scans as empty")

-- The old addon's settings carry over once
local function login()
	for _, fn in ipairs(inits) do
		fn()
	end
end
login()
assert(db.atTheDungeon and db.atTheDungeonZone and not db.atTheDungeonMigrated, "nothing to carry over")
env.AtTheDungeonForeverDB = { showPanel = false }
login()
assert(db.atTheDungeon == false and db.atTheDungeonZone == true, "the old choices carry over, a missing one on")
assert(db.atTheDungeonMigrated, "and the carry-over is recorded")
db.atTheDungeon = true
login()
assert(db.atTheDungeon == true, "a later login leaves the player's own choice alone")

print("atthedungeon_spec: ok")
