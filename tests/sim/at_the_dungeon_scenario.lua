-- luacheck: read globals scenario ADDON
-- Core flows: beside the Group Finder's Browse tab, the At the Dungeon list shows only the players at the dungeon or
-- in its zone; turning off Include outdoor zone keeps only players inside; a solo player can be invited and a
-- group's leader whispered; /tweaks dungeon opens the list on its own. Walked with the gamepad interface off and on,
-- and from an old At the Dungeon Forever save, whose settings carry over.

-- The real Group Finder is not booted by the simulator: a stand-in window and Browse tab, the game's map names, and a
-- search whose results each step sets.
local function attach(sim)
	local G = sim.G
	sim.run(function()
		G.LFGParentFrame = G.CreateFrame("Frame", "LFGParentFrame", G.UIParent)
		G.LFGParentFrame:SetSize(700, 500)
		G.LFGParentFrame:SetPoint("CENTER")
		G.LFGParentFrame:Hide()
		G.LFGBrowseFrame = G.CreateFrame("Frame", "LFGBrowseFrame", G.LFGParentFrame)
		G.LFGBrowseFrame:SetAllPoints(G.LFGParentFrame)
		if sim.flavor == "retail" then
			G.LFGListFrame = G.LFGParentFrame
			G.LFGListFrame.SearchPanel = G.LFGBrowseFrame
		end
	end)
	local names = { [36] = "Deadmines", [1436] = "Westfall" }
	sim.impl["C_Map.GetMapInfo"] = function(id)
		return names[id] and { mapID = id, name = names[id], mapType = 3, parentMapID = 0, flags = 0 }
	end
	if sim.flavor == "retail" then
		G.C_RestrictedActions.IsAddOnRestrictionActive = function()
			return false
		end
		G.C_PartyInfo.CanInvite = function()
			return true
		end
		G.C_EncounterJournal.GetInstanceForGameMap = function(id)
			assert(id == 36)
			return 7
		end
		G.EJ_GetInstanceInfo = function(id)
			assert(id == 7)
			return names[36], nil, nil, nil, nil, nil, 70
		end
		G.C_Map.GetMapInfo = function(id)
			return { name = names[id], parentMapID = id == 70 and 1436 or 0, mapType = G.Enum.UIMapType.Zone }
		end
		sim:event("ADDON_LOADED", "Blizzard_GroupFinder", false)
	else
		sim:event("ADDON_LOADED", "Blizzard_GroupFinder_VanillaStyle", false)
	end
	return G
end

local function search(sim, list)
	sim.impl["C_LFGList.GetFilteredSearchResults"] = function()
		local ids = {}
		for index, result in ipairs(list) do
			ids[index] = result.id
		end
		return #list, ids
	end
	local function find(id)
		for _, result in ipairs(list) do
			if result.id == id then
				return result
			end
		end
	end
	sim.impl["C_LFGList.GetSearchResultInfo"] = function(id)
		local r = find(id)
		return r
			and {
				activityIDs = { 799 },
				hasSelf = false,
				isDelisted = false,
				numMembers = #r.members,
				leaderName = r.members[1].name,
			}
	end
	local function player(id, index)
		local member = find(id) and find(id).members[index]
		return member
			and { name = member.name, areaName = member.area, level = 20, classFilename = member.class or "WARRIOR" }
	end
	sim.impl["C_LFGList.GetSearchResultLeaderInfo"] = function(id)
		return player(id, 1)
	end
	sim.impl["C_LFGList.GetSearchResultPlayerInfo"] = player
	sim.impl["C_LFGList.GetActivityInfoTable"] = function(id)
		return id == 799 and { fullName = "Deadmines", shortName = "Deadmines", mapID = 36, maxNumPlayers = 5 } or nil
	end
	sim:event("LFG_LIST_SEARCH_RESULTS_RECEIVED")
	sim:advance(0.2)
end

local function Namespace(sim)
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			return entry.ns
		end
	end
end

local function drawn(frame, text)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetText and (region:GetText() or ""):find(text, 1, true) then
			return true
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsShown() and drawn(child, text) then
			return true
		end
	end
	return false
end

local SEARCH = {
	{ id = 1, members = { { name = "Alyra", area = "Westfall", class = "MAGE" } } },
	{ id = 2, members = { { name = "Bront", area = "Durotar" } } },
	{ id = 3, members = { { name = "Cyra", area = "The Deadmines", class = "PRIEST" } } },
	{ id = 4, members = { { name = "Dorn-Realm", area = "Westfall" }, { name = "Ela", area = "Durotar" } } },
	{ id = 5, members = { { name = "Fen" } } },
}

for _, gamepad in ipairs({ false, true }) do
	local label = gamepad and "gamepad interface on" or "gamepad interface off"
	local function walk(sim)
		sim:setGamepad(gamepad)
		sim:login()
		local G, ns = attach(sim), Namespace(sim)
		search(sim, SEARCH)
		sim.run(function()
			G.LFGParentFrame:Show()
		end)
		sim:advance(0.2)

		local Panel = ns.AtTheDungeonPanel
		local frame = assert(Panel.frame, "the list opens beside the Group Finder")
		assert(frame:IsShown() and frame:GetFrameStrata() == "DIALOG", "the list shows above the HUD")
		assert(drawn(frame, "3 of 5 listings at the dungeon"), "three of the five listings are at the dungeon")
		assert(drawn(frame, "Alyra") and drawn(frame, "Cyra") and drawn(frame, "Dorn"), "zone, inside and a group")
		assert(not drawn(frame, "Bront") and not drawn(frame, "Fen"), "elsewhere and unknown are left out")

		local invites, tells = {}, {}
		G.C_PartyInfo.InviteUnit = function(name)
			invites[#invites + 1] = name
		end
		G.ChatFrameUtil.SendTell = function(name)
			tells[#tells + 1] = name
		end
		local solo, group
		for _, row in ipairs(Panel.rows) do
			if row.entry and row.entry.id == 1 then
				solo = row
			elseif row.entry and row.entry.id == 4 then
				group = row
			end
		end
		sim:click(solo)
		assert(Panel.invite:IsEnabled(), "Invite is on for a solo player")
		sim:click(Panel.invite)
		assert(invites[1] == "Alyra", "Invite invites the selected player")
		sim:click(group)
		assert(not Panel.invite:IsEnabled() and Panel.whisper:IsEnabled(), "a group's leader is whispered, not invited")
		sim:click(Panel.whisper)
		assert(tells[1] == "Dorn-Realm", "Whisper opens a whisper to the leader")

		-- Inside only: the players in the zone leave the list.
		sim.run(function()
			G.Settings.SetValue(ns.SettingVariable("atTheDungeonZone"), false)
		end)
		sim:advance(0.1)
		assert(drawn(frame, "1 of 5 listings at the dungeon"), "only the player inside stays")
		assert(not drawn(frame, "Alyra"), "the player in the zone is left out")

		search(sim, { SEARCH[2], SEARCH[5] })
		assert(drawn(frame, "No one in this search is at the dungeon."), "the empty state says so")

		sim.run(function()
			G.LFGParentFrame:Hide()
		end)
		assert(not frame:IsShown(), "closing the Group Finder closes the list")
		sim:slash("/tweaks dungeon")
		assert(frame:IsShown(), "/tweaks dungeon opens the list on its own")

		sim:expectNoErrors(ADDON)
		if gamepad then
			sim:expectNoGamepadTaint(ADDON)
		end
	end
	local selected = os.getenv("FOREVER_SIM_FLAVOR")
	for _, flavor in ipairs(selected and { selected } or { "forever", "retail" }) do
		scenario(
			flavor .. " " .. ("the At the Dungeon list shows only players at the dungeon (" .. label .. ")"),
			{ flavor = flavor, addons = dofile("tests/forever_core.lua").addons() },
			walk
		)
	end
end

scenario("At the Dungeon Forever's settings carry over once", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	sim.G.AtTheDungeonForeverDB = { showPanel = false, includeZone = true }
	sim:login()
	local G, ns = attach(sim), Namespace(sim)
	assert(ns.db.atTheDungeon == false and ns.db.atTheDungeonMigrated, "the list stays off as the player left it")
	search(sim, SEARCH)
	sim.run(function()
		G.LFGParentFrame:Show()
	end)
	assert(not ns.AtTheDungeonPanel.frame, "the list does not open while it is off")

	ns.db.atTheDungeon = true
	sim = sim:reload()
	ns = Namespace(sim)
	assert(ns.db.atTheDungeon == true, "a later login keeps the player's own choice")
	sim:expectNoErrors(ADDON)
end)
