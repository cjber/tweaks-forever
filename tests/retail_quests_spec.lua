-- Drive the registered handlers with Retail payloads, including unreadable values.
local function No()
	return false
end
local function Yes()
	return true
end
local function Zero()
	return 0
end
local function Ignore() end
local secret, handlers, init, settings = {}, {}, {}, {}
local ns = {
	isRetail = true,
	L = setmetatable({}, {
		__index = function(_, key)
			return key
		end,
	}),
	Feature = function(f)
		settings[f.key] = f.default
	end,
	Active = function(key)
		return settings[key]
	end,
	Init = function(fn)
		init[#init + 1] = fn
	end,
	On = function(event, fn)
		handlers[event] = fn
	end,
	OnSettingChanged = function(key, fn)
		handlers[key] = fn
	end,
	core = {
		SafeCall = function(_, fn)
			fn()
		end,
	},
}
local accepted, reward, invited, declined, summoned, resurrected, released, looted = 0, 0, 0, 0, 0, 0, 0, 0
local env = setmetatable({
	canaccessvalue = function(v)
		return v ~= secret
	end,
	C_GameRules = { IsGameRuleActive = No },
	Enum = {
		GameRule = { SecuredQuests = {} },
		QuestClassification = { Normal = 7 },
		SummonReason = { Spell = 0 },
		GossipOptionStatus = { Available = 0 },
	},
	C_QuestInfoSystem = {
		GetQuestClassification = function()
			return 7
		end,
	},
	C_CampaignInfo = { IsCampaignQuest = No },
	C_QuestLog = {
		IsAccountQuest = No,
		IsQuestFlaggedCompletedOnAccount = No,
		IsRepeatableQuest = No,
		GetLogIndexForQuestID = function()
			return 1
		end,
		CanAbandonQuest = Yes,
		IsQuestDisabledForSession = No,
	},
	IsShiftKeyDown = No,
	QuestFlagsPVP = No,
	QuestIsFromAreaTrigger = No,
	QuestIsFromAdventureMap = No,
	QuestGetAutoAccept = No,
	UnitExists = Yes,
	UnitIsPlayer = No,
	GetQuestID = function()
		return 42
	end,
	GetNumQuestItems = Zero,
	GetNumQuestCurrencies = Zero,
	GetQuestMoneyToGet = Zero,
	GetNumQuestChoices = Zero,
	AcceptQuest = function()
		accepted = accepted + 1
	end,
	GetQuestReward = function()
		reward = reward + 1
	end,
	C_GossipInfo = {
		GetOptions = function()
			error("Retail decides which gossip can be skipped")
		end,
	},
	C_Timer = { After = Ignore },
	IsGuildMember = No,
	WillAcceptInviteRemoveQueues = No,
	C_BattleNet = { GetAccountInfoByGUID = Ignore },
	C_FriendList = {
		IsLegacyFriendSystemEnabled = Yes,
		IsFriend = function(id)
			return id == "friend"
		end,
	},
	AcceptGroup = function()
		invited = invited + 1
	end,
	DeclineGroup = function()
		declined = declined + 1
	end,
	C_SummonInfo = {
		GetSummonReason = Zero,
		IsSummonSkippingStartExperience = No,
		GetSummonConfirmTimeLeft = function()
			return 30
		end,
		ConfirmSummon = function()
			summoned = summoned + 1
		end,
	},
	PlayerCanTeleport = Yes,
	UnitAffectingCombat = No,
	GetCorpseRecoveryDelay = Zero,
	ResurrectGetOfferer = function()
		return "Pal"
	end,
	AcceptResurrect = function()
		resurrected = resurrected + 1
	end,
	IsInInstance = function()
		return true, "pvp"
	end,
	UnitIsDead = Yes,
	StaticPopup_Visible = No,
	C_DeathInfo = {
		GetSelfResurrectOptions = function()
			return {}
		end,
	},
	RepopMe = function()
		released = released + 1
	end,
	GetTime = Zero,
	GetNumLootItems = function()
		return 2
	end,
	LootSlot = function()
		looted = looted + 1
	end,
}, { __index = _G })
local function Load(file)
	setfenv(assert(loadfile(file)), env)("TweaksForever", ns)
end
Load("Core/Secret.lua")
Load("Core/Retail.lua")
ns.ChatRestricted = No
Load("Features/Automation.lua")
Load("Quests/QuestButtons.lua")
assert(not settings.quests)
settings.quests = true
handlers.QUEST_DETAIL(0)
handlers.QUEST_COMPLETE()
assert(accepted == 1 and reward == 1)
handlers.QUEST_DETAIL(135)
assert(not handlers.QUEST_ACCEPT_CONFIRM)
local skips = { "QuestFlagsPVP", "QuestIsFromAdventureMap", "QuestIsFromAreaTrigger", "QuestGetAutoAccept" }
for _, field in ipairs(skips) do
	env[field] = Yes
	handlers.QUEST_DETAIL()
	env[field] = No
end
for _, field in ipairs({ "GetQuestMoneyToGet", "GetNumQuestItems", "GetNumQuestCurrencies", "GetNumQuestChoices" }) do
	env[field] = function()
		return 2
	end
	if field ~= "GetNumQuestChoices" then
		handlers.QUEST_DETAIL()
	end
	handlers.QUEST_COMPLETE()
	env[field] = function()
		return secret
	end
	if field ~= "GetNumQuestChoices" then
		handlers.QUEST_DETAIL()
	end
	handlers.QUEST_COMPLETE()
	env[field] = Zero
end
for _, test in ipairs({
	{ env.C_GameRules, "IsGameRuleActive" },
	{ env.C_QuestLog, "IsAccountQuest" },
	{ env.C_QuestLog, "IsQuestFlaggedCompletedOnAccount" },
	{ env.C_QuestLog, "IsRepeatableQuest" },
	{ env.C_CampaignInfo, "IsCampaignQuest" },
	{ env.C_QuestInfoSystem, "GetQuestClassification" },
}) do
	local api, key = test[1], test[2]
	local old = api[key]
	api[key] = Yes
	handlers.QUEST_DETAIL()
	handlers.QUEST_COMPLETE()
	api[key] = old
end
assert(accepted == 1 and reward == 1, "special offers, hand-in costs and reward choices wait")
settings.quests, settings.gossip = false, true
handlers.GOSSIP_SHOW()
settings.partyFriends, settings.partyStrangers = true, true
local function Invite(id, session)
	handlers.PARTY_INVITE_REQUEST("Pal", false, false, false, true, false, true, id, session)
end
ns.ChatRestricted = Yes
Invite("friend", false)
Invite("other", false)
settings.declineDuels = true
handlers.DUEL_REQUESTED("Other")
ns.ChatRestricted = No
handlers.DUEL_REQUESTED(secret)
Invite("friend", true)
Invite(secret, false)
Invite("friend", secret)
assert(invited + declined == 0)
Invite("friend", false)
Invite("other", false)
assert(invited == 1 and declined == 1)
env.C_FriendList.IsLegacyFriendSystemEnabled = No
env.C_FriendList.IsFriend = function()
	error("legacy friends disabled")
end
env.C_BattleNet.GetAccountInfoByGUID = function()
	return { isFriend = true }
end
Invite("bnet", false)
assert(invited == 2 and declined == 1)
settings.summons, settings.resurrections = true, true
env.C_SummonInfo.IsSummonSkippingStartExperience = Yes
handlers.CONFIRM_SUMMON()
env.C_SummonInfo.IsSummonSkippingStartExperience = No
env.C_SummonInfo.GetSummonReason = function()
	return 1
end
handlers.CONFIRM_SUMMON()
env.C_SummonInfo.GetSummonReason = Zero
env.UnitAffectingCombat = function()
	return secret
end
handlers.CONFIRM_SUMMON()
handlers.RESURRECT_REQUEST("Pal")
handlers.RESURRECT_REQUEST(secret)
assert(summoned + resurrected == 0)
env.UnitAffectingCombat = No
handlers.CONFIRM_SUMMON()
handlers.RESURRECT_REQUEST("Pal")
assert(summoned == 1 and resurrected == 1)
settings.releasePvP = true
env.C_Timer.After = function(_, fn)
	fn()
end
handlers.PLAYER_DEAD()
assert(released == 0)
env.StaticPopup_Visible = Yes
handlers.PLAYER_DEAD()
assert(released == 1)
settings.fastLoot = true
handlers.LOOT_READY(secret)
handlers.LOOT_READY(false)
assert(looted == 0)
handlers.LOOT_READY(true)
handlers.LOOT_READY(true)
assert(looted == 2)

local buttons = {}
env.CreateFrame = function(_, name)
	local b = { RegisterForClicks = Ignore }
	function b:SetAttribute(k, v)
		self[k] = v
	end
	b.SetScript = b.SetAttribute
	buttons[name] = b
	return b
end
env.GetCVarBool, env.InCombatLockdown, env.UnitIsDead, env.UnitCanAttack = Yes, No, No, Yes
env.C_QuestLog.UnitIsRelatedToActiveQuest = Yes
env.UnitName = function(unit)
	return unit == "unknown" and secret or unit
end
init[1]()
local target = buttons.TweaksForeverQuestTargetButton
handlers.NAME_PLATE_UNIT_ADDED("unknown")
handlers.NAME_PLATE_UNIT_ADDED("Wolf")
target:PreClick(nil, true)
assert(target.macrotext == "/targetexact Wolf")
settings.questButtons = false
handlers.questButtons()
assert(not target.macrotext, "disable clears a Retail target without another press")
settings.questButtons = true
handlers.questButtons()
target:PreClick(nil, true)
assert(target.macrotext == "/targetexact Wolf")
handlers.NAME_PLATE_UNIT_REMOVED("Wolf")
target:PreClick(nil, true)
assert(not target.macrotext, "no stale targets")
Load("Quests/QuestLog.lua")
assert(ns.QuestLog.CanAbandon(42))
env.C_CampaignInfo.IsCampaignQuest = Yes
assert(not ns.QuestLog.CanAbandon(42))
env.C_CampaignInfo.IsCampaignQuest, env.C_QuestLog.IsAccountQuest = No, Yes
assert(not ns.QuestLog.CanAbandon(42))
env.C_QuestLog.IsAccountQuest = No
env.C_GameRules.IsGameRuleActive = Yes
assert(not ns.QuestLog.CanAbandon(42))
env.C_GameRules.IsGameRuleActive = No
local selected, abandoned, prompt = 1, {}, nil
local log = env.C_QuestLog
log.GetSelectedQuest = function()
	return selected
end
log.SetSelectedQuest = function(id)
	selected = id
end
log.SetAbandonQuest = Ignore
log.GetAbandonQuest = function()
	return selected == 4 and 3 or selected
end
log.GetAbandonQuestItems = function()
	if selected == 2 then
		return { 88 }
	elseif selected == 5 then
		return secret
	end
end
log.AbandonQuest = function()
	abandoned[#abandoned + 1] = selected
end
env.QuestMapQuestOptions_AbandonQuest = function(id)
	prompt = id
end
env.StaticPopup_Visible = Yes
ns.QuestLog.Abandon({ 1 })
assert(#abandoned == 0)
env.StaticPopup_Visible = No
ns.QuestLog.Abandon({ 4 })
ns.QuestLog.Abandon({ 5 })
ns.QuestLog.Abandon({ 1, 2, 3 })
assert(#abandoned == 1 and abandoned[1] == 1 and prompt == 2 and selected == 1)
print("retail quests: ok")
