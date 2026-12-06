-- luacheck: read globals scenario ADDON
-- Core flow: with Accept and turn in quests on, talking to a quest giver accepts the offered quest and hands in a
-- finished one with at most one reward choice; a choice of rewards, and Shift held, leave the window to the player.
local function Namespace(sim)
	local ns
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			ns = entry.ns
		end
	end
	return assert(ns, "Tweaks loaded")
end

local function Start(sim, on, gamepad)
	dofile("tests/sim/forever_core.lua").install(sim)
	sim.world.items[2589] = { name = "Linen Cloth", sell = 13 }
	sim.world.items[2592] = { name = "Wool Cloth", sell = 33 }
	sim:login()
	sim:setGamepad(gamepad or false)
	local G, calls = sim.G, { accepted = 0, rewarded = {} }
	Namespace(sim).db.quests = on
	G.QuestGetAutoAccept = function()
		return false
	end
	G.QuestFlagsPVP = function()
		return false
	end
	G.QuestFrame:UnregisterEvent("QUEST_DETAIL")
	G.AcceptQuest = function()
		calls.accepted = calls.accepted + 1
	end
	G.GetQuestReward = function(choice)
		calls.rewarded[#calls.rewarded + 1] = choice
	end
	return calls
end

for _, gamepad in ipairs({ false, true }) do
	scenario(
		"a quest giver's quest is accepted and the finished one handed in (gamepad interface "
			.. (gamepad and "on" or "off")
			.. ")",
		function(sim)
			local calls = Start(sim, true, gamepad)
			sim:event("QUEST_DETAIL")
			assert(calls.accepted == 1, "the offered quest is accepted")
			sim:openQuestReward(1, { choices = { 2589 } })
			assert(#calls.rewarded == 1 and calls.rewarded[1] == 1, "the single reward is taken")
			sim:expectNoErrors(ADDON)
			if gamepad then
				sim:expectNoGamepadTaint(ADDON)
			end
		end
	)
end

scenario("a choice of rewards and Shift held are left to the player", function(sim)
	local calls = Start(sim, true)
	sim:openQuestReward(1, { choices = { 2589, 2592 } })
	assert(#calls.rewarded == 0, "a choice of rewards waits for the player")
	sim:closeQuestReward()
	sim.modifiers.shift = true
	sim:event("QUEST_DETAIL")
	sim:openQuestReward(2, { choices = { 2589 } })
	sim.modifiers.shift = nil
	assert(calls.accepted == 0 and #calls.rewarded == 0, "Shift skips the automation")
	sim:expectNoErrors(ADDON)
end)

scenario("with the option off a quest giver's window stays as it is", function(sim)
	local calls = Start(sim, false)
	sim:event("QUEST_DETAIL")
	sim:openQuestReward(1, { choices = { 2589 } })
	assert(calls.accepted == 0 and #calls.rewarded == 0, "nothing is clicked for the player")
	sim:expectNoErrors(ADDON)
end)
