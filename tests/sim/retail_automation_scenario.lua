-- luacheck: read globals scenario ADDON
local options =
	{ flavor = os.getenv("FOREVER_SIM_FLAVOR") or "retail", addons = dofile("tests/forever_core.lua").addons() }
scenario("Retail NPC quests leave campaigns, costs and choices to the player", options, function(sim)
	sim.world.items[2589] = { name = "Linen Cloth", sell = 13 }
	sim.world.items[2592] = { name = "Wool Cloth", sell = 33 }
	sim:login()
	local ns
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			ns = entry.ns
		end
	end
	assert(ns and ns.isRetail)
	local G = sim.G
	local accepted, rewarded, cost, campaign = 0, 0, 0, false
	local function No()
		return false
	end
	local function None()
		return 0
	end
	-- The simulator does not enumerate this Retail rule. Supply a token for the fixture only.
	local rule, secured = {}, false
	G.Enum.GameRule.SecuredQuests = rule
	local active = G.C_GameRules.IsGameRuleActive
	G.C_GameRules.IsGameRuleActive = function(key)
		if key == rule then
			return secured
		end
		return active(key)
	end
	local exists, player = G.UnitExists, G.UnitIsPlayer
	G.UnitExists = function(unit)
		return unit == "npc" or exists(unit)
	end
	G.UnitIsPlayer = function(unit)
		return unit ~= "npc" and player(unit)
	end
	G.QuestFlagsPVP, G.QuestGetAutoAccept, G.QuestIsFromAreaTrigger, G.QuestIsFromAdventureMap = No, No, No, No
	G.GetNumQuestItems, G.GetNumQuestCurrencies = None, None
	G.GetQuestMoneyToGet = function()
		return cost
	end
	G.C_QuestInfoSystem.GetQuestClassification = function()
		return G.Enum.QuestClassification.Normal
	end
	G.C_CampaignInfo.IsCampaignQuest = function()
		return campaign
	end
	G.C_QuestLog.IsAccountQuest, G.C_QuestLog.IsQuestFlaggedCompletedOnAccount, G.C_QuestLog.IsRepeatableQuest =
		No, No, No
	G.AcceptQuest = function()
		accepted = accepted + 1
	end
	G.GetQuestReward = function(choice)
		assert(choice == 1)
		rewarded = rewarded + 1
	end
	G.QuestFrame:UnregisterEvent("QUEST_DETAIL")
	sim.world.questReward = { questID = 1 }
	sim:event("QUEST_DETAIL")
	assert(accepted == 0, "off by default")
	ns.db.quests = true
	secured = true
	sim:event("QUEST_DETAIL")
	assert(accepted == 0, "secured quests")
	secured = false
	campaign = true
	sim:event("QUEST_DETAIL")
	campaign = false
	sim.modifiers.shift = true
	sim:event("QUEST_DETAIL")
	sim.modifiers.shift = nil
	assert(accepted == 0, "campaign and Shift")
	sim:event("QUEST_DETAIL")
	assert(accepted == 1, "ordinary NPC quest")
	sim:openQuestReward(1, { choices = { 2589, 2592 } })
	sim:closeQuestReward()
	cost = 100
	sim:openQuestReward(2, { choices = { 2589 } })
	sim:closeQuestReward()
	assert(rewarded == 0, "choice and cost")
	cost = 0
	sim:openQuestReward(3, { choices = { 2589 } })
	assert(rewarded == 1, "free hand-in")
	sim:closeQuestReward()
	sim:expectNoErrors(ADDON)
end)
