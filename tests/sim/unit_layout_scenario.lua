-- luacheck: read globals scenario ADDON
-- Prevent unit frame overlap on the game's unit frame globals: off until ticked, then overlapping frames move apart
-- with the gap and the player frame stays put; an overlap found in combat waits for combat to end; the gap slider and
-- unticking take effect at once and put the frames back on the game's anchors; Edit Mode starts from the game's
-- anchors; a group's party frame, a hidden frame and a scaled UI land clear. Also from an old Unit Layout Forever save,
-- whose settings carry over once.
---@diagnostic disable: undefined-global

-- Synthetic Blizzard unit frames, so the addon runs against the real frame methods and the globals it reads.
local DEFAULT = {
	{ key = "PlayerFrame", width = 232, height = 100, left = 100, bottom = 200 },
	{ key = "PetFrame", width = 120, height = 49, left = 140, bottom = 150 },
	{ key = "TargetFrame", width = 232, height = 100, left = 500, bottom = 200 },
	{ key = "TargetFrameToT", width = 120, height = 49, parent = "TargetFrame" },
	{ key = "FocusFrame", width = 232, height = 100, left = 780, bottom = 200 },
	{ key = "FocusFrameToT", width = 120, height = 49, parent = "FocusFrame" },
	{ key = "PartyFrame", width = 120, height = 190, left = 60, bottom = 420 },
	{ key = "BossTargetFrameContainer", width = 232, height = 100, left = 1100, bottom = 450 },
}

local function install(sim, overrides)
	overrides = overrides or {}
	local G = sim.G
	local made = {}
	sim.run(function()
		for _, def in ipairs(DEFAULT) do
			local options = overrides[def.key] or {}
			local parent = def.parent and made[def.parent]
			local frame = G.CreateFrame("Frame", def.key, parent or G.UIParent)
			frame:SetSize(def.width, def.height)
			if parent then
				frame:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 12, 10)
			else
				frame:SetPoint(
					"BOTTOMLEFT",
					G.UIParent,
					"BOTTOMLEFT",
					options.left or def.left,
					options.bottom or def.bottom
				)
			end
			G[def.key] = frame
			made[def.key] = frame
		end
	end)
end

local function move(sim, key, left, bottom)
	sim.run(function()
		sim.G[key]:ClearAllPoints()
		sim.G[key]:SetPoint("BOTTOMLEFT", sim.G.UIParent, "BOTTOMLEFT", left, bottom)
	end)
end

local function rect(sim, key)
	return sim.G[key]:GetScaledRect()
end

local FRAMES = {
	{ "PlayerFrame" },
	{ "PetFrame" },
	{ "TargetFrame" },
	{ "TargetFrameToT", "TargetFrame" },
	{ "FocusFrame" },
	{ "FocusFrameToT", "FocusFrame" },
	{ "PartyFrame" },
	{ "BossTargetFrameContainer" },
}

local function expectApart(sim, label)
	for i = 1, #FRAMES do
		for j = i + 1, #FRAMES do
			local a, b = FRAMES[i], FRAMES[j]
			if a[2] ~= b[1] and b[2] ~= a[1] then
				assert(sim:overlap(sim.G[a[1]], sim.G[b[1]]) == 0, label .. ": " .. a[1] .. " overlaps " .. b[1])
			end
		end
	end
	for _, entry in ipairs(FRAMES) do
		sim:expectOnScreen(sim.G[entry[1]])
	end
end

local function namespace(sim)
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			return assert(entry.ns, "Tweaks Forever loaded")
		end
	end
end

-- Fresh each time: the addon saves into the table it is given.
local function On()
	return { savedVariables = { TweaksForeverDB = { preventOverlap = true } } }
end

local function set(sim, variable, value)
	local setting = assert(sim.G.Settings.GetSetting("TweaksForever_" .. variable), variable .. " is registered")
	sim:input(function()
		setting:SetValue(value)
	end)
end

scenario("frames stay on the game's anchors until the setting is ticked, then move apart with the gap", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim, {
		PetFrame = { left = 700, bottom = 450 },
		TargetFrame = { left = 200, bottom = 200 },
		FocusFrame = { left = 400, bottom = 200 },
	})
	sim:login()
	local ns = namespace(sim)
	assert(ns.db.preventOverlap == false and ns.db.unitFrameGap == 8, "off by default, with the 8 pixel gap")
	assert(rect(sim, "TargetFrame") == 200, "off, the target frame keeps the game's anchor")

	set(sim, "preventOverlap", true)
	local player = { rect(sim, "PlayerFrame") }
	assert(player[1] == 100 and player[2] == 200, "the player frame stays where the game put it")
	local target = { rect(sim, "TargetFrame") }
	assert(target[1] == 340 and target[2] == 200, "target moves to the nearest free spot right of the player")
	local focus = { rect(sim, "FocusFrame") }
	assert(focus[1] ~= 400 or focus[2] ~= 200, "focus also moved out of the way")
	expectApart(sim, "after ticking")

	-- Entering Edit Mode gives the frames back to the game's anchors; leaving it lays them out again.
	sim.run(function()
		sim.G.EventRegistry:TriggerEvent("EditMode.Enter")
	end)
	assert(rect(sim, "TargetFrame") == 200, "Edit Mode starts from the game's anchors")
	sim.run(function()
		sim.G.EventRegistry:TriggerEvent("EditMode.Exit")
	end)
	target = { rect(sim, "TargetFrame") }
	assert(target[1] == 340 and target[2] == 200, "leaving Edit Mode moves the frames apart again")
	expectApart(sim, "after Edit Mode")
	sim:expectNoErrors(ADDON)
end)

scenario("the gap slider and unticking control the layout", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim, { PetFrame = { left = 1000, bottom = 600 }, TargetFrame = { left = 200, bottom = 200 } })
	sim:login(On())
	local ns = namespace(sim)
	assert(ns.Active("preventOverlap"))
	assert(rect(sim, "TargetFrame") == 340, "default gap moves target to 340")

	set(sim, "unitFrameGap", 20)
	assert(ns.db.unitFrameGap == 20, "the slider saved the gap")
	assert(rect(sim, "TargetFrame") == 352, "gap 20 moves target to 352")

	set(sim, "preventOverlap", false)
	local target = { rect(sim, "TargetFrame") }
	assert(target[1] == 200 and target[2] == 200, "unticking puts the frame back on the game's anchor")
	assert(sim.G.TargetFrame:GetNumPoints() == 1, "with the game's own single anchor point")

	set(sim, "preventOverlap", true)
	assert(rect(sim, "TargetFrame") == 352, "ticking again lays the frames out again")
	expectApart(sim, "after options")
	sim:expectNoErrors(ADDON)
end)

scenario("an overlap found in combat waits until combat ends", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim, { PetFrame = { left = 1000, bottom = 600 } })
	sim:login(On())
	move(sim, "TargetFrame", 200, 200)
	sim:enterCombat()
	sim:event("DISPLAY_SIZE_CHANGED")
	sim:event("EDIT_MODE_LAYOUTS_UPDATED")
	local target = { rect(sim, "TargetFrame") }
	assert(target[1] == 200 and target[2] == 200, "nothing moves while in combat")
	assert(sim:overlap(sim.G.PlayerFrame, sim.G.TargetFrame) > 0, "the overlap is still there in combat")

	sim:leaveCombat()
	target = { rect(sim, "TargetFrame") }
	assert(target[1] == 340 and target[2] == 200, "the overlap is fixed once combat ends")
	expectApart(sim, "after combat")
	sim:expectNoErrors(ADDON)
end)

scenario("unticking in combat puts the frames back once combat ends", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim, { PetFrame = { left = 1000, bottom = 600 }, TargetFrame = { left = 200, bottom = 200 } })
	sim:login(On())
	assert(rect(sim, "TargetFrame") == 340)
	sim:enterCombat()
	set(sim, "preventOverlap", false)
	assert(rect(sim, "TargetFrame") == 340, "no frame moves in combat")
	sim:leaveCombat()
	assert(rect(sim, "TargetFrame") == 200, "the game's anchor returns when combat ends")
	sim:expectNoErrors(ADDON)
end)

scenario("party frames that overlap move clear when the group changes", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim)
	sim:login(On())
	local before = {}
	for _, key in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame" }) do
		before[key] = { rect(sim, key) }
	end
	expectApart(sim, "default layout")

	sim:joinGroup({
		{ name = "Ally", classFile = "MAGE", level = 60 },
		{ name = "Other", classFile = "PRIEST", level = 60 },
	})
	-- The party frame grows down the screen and the group event makes it overlap the target and focus frames.
	sim.run(function()
		sim.G.PartyFrame:SetSize(120, 240)
	end)
	move(sim, "PartyFrame", 700, 200)
	sim:event("GROUP_ROSTER_UPDATE")

	for _, key in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame" }) do
		local now = { rect(sim, key) }
		for index = 1, 4 do
			assert(now[index] == before[key][index], key .. " keeps its anchor")
		end
	end
	expectApart(sim, "after joining")
	local party = { rect(sim, "PartyFrame") }
	assert(not (party[1] == 700 and party[2] == 200), "the party frame moved off the frames it covered")
	assert(math.abs(party[3] - 120) < 1 and math.abs(party[4] - 240) < 1, "the party frame keeps its new size")

	sim:leaveGroup()
	expectApart(sim, "after leaving")
	sim:expectNoErrors(ADDON)
end)

scenario("a hidden frame keeps a clear spot for when it appears", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim, { TargetFrame = { left = 500, bottom = 200 }, FocusFrame = { left = 500, bottom = 200 } })
	sim.run(function()
		sim.G.FocusFrame:Hide()
	end)
	sim:login(On())
	assert(
		sim:overlap(sim.G.TargetFrame, sim.G.FocusFrame) == 0,
		"the hidden focus frame is placed clear of the target"
	)
	sim.run(function()
		sim.G.FocusFrame:Show()
	end)
	expectApart(sim, "after showing focus")
	sim:expectNoErrors(ADDON)
end)

scenario("a scaled UI and a small focus frame land in the right screen spot", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim, {
		PetFrame = { left = 700, bottom = 450 },
		TargetFrame = { left = 200, bottom = 200 },
		FocusFrame = { left = 400, bottom = 200 },
	})
	sim.run(function()
		sim.G.UIParent:SetScale(1.25)
		sim.G.FocusFrame:SetScale(0.75)
	end)
	sim:login(On())
	local player = { rect(sim, "PlayerFrame") }
	local target = { rect(sim, "TargetFrame") }
	assert(math.abs(target[1] - (player[1] + player[3] + 8)) < 0.5, "the target sits 8 pixels right of the player")
	expectApart(sim, "scaled UI")
	sim:expectNoErrors(ADDON)
end)

scenario("Unit Layout Forever's settings carry over once", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim, { PetFrame = { left = 1000, bottom = 600 }, TargetFrame = { left = 200, bottom = 200 } })
	sim.G.UnitLayoutForeverDB = { enabled = true, gap = 20 }
	sim:login()
	local ns = namespace(sim)
	assert(ns.db.preventOverlap == true and ns.db.unitFrameGap == 20 and ns.db.unitLayoutMigrated, "carried over")
	assert(rect(sim, "TargetFrame") == 352, "the layout runs with the carried gap")

	-- A later login keeps the player's own choice.
	set(sim, "preventOverlap", false)
	sim = sim:reload()
	ns = namespace(sim)
	assert(ns.db.preventOverlap == false, "a later login keeps the player's own choice")
	sim:expectNoErrors(ADDON)
end)

scenario("an old save with Prevent overlap off stays off, and one with no gap keeps the default", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	install(sim, { PetFrame = { left = 1000, bottom = 600 }, TargetFrame = { left = 200, bottom = 200 } })
	sim.G.UnitLayoutForeverDB = { enabled = false }
	sim:login()
	local ns = namespace(sim)
	assert(ns.db.preventOverlap == false and ns.db.unitFrameGap == 8, "off, and the default gap")
	assert(rect(sim, "TargetFrame") == 200, "the frames stay on the game's anchors")
	sim:expectNoErrors(ADDON)
end)
