---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- Things the game asks you to click through. Each acts only while its feature is on and not already handled
-- by another addon; holding Shift skips quest and gossip automation for that window.

local function Leatrix(key)
	return {
		addon = "Leatrix_Plus",
		when = function()
			return LeaPlusDB and LeaPlusDB[key] == "On"
		end,
	}
end

ns.Feature({
	key = "quests",
	category = "Automation",
	section = "Dialogue and loot",
	name = "Accept and turn in quests",
	retailTooltip = "Accepts ordinary quests and turns them in if they cost nothing and offer no reward choice. "
		.. "Hold Shift to answer yourself.",
	tooltip = "Quests are accepted and turned in for you as you talk to an NPC. Hold Shift while talking to skip "
		.. "it. A quest with a choice of rewards is left for you to pick, and so is one that flags you for PvP or "
		.. "costs gold to hand in.",
	default = false,
	conflicts = {
		Leatrix("AutomateQuests"),
		{
			addon = "Questie",
			when = function()
				local profile = Questie and Questie.db and Questie.db.profile
				return profile and (profile.autoaccept or profile.autocomplete)
			end,
		},
		{ addon = "AutoTurnIn" },
		{ polestar = "behavior.autoAccept" },
		{ polestar = "behavior.autoTurnin" },
		{ naowh = "questAccept" },
		{ naowh = "questTurnIn" },
		{ naowh = "questGossip" },
	},
})

ns.Feature({
	key = "gossip",
	category = "Automation",
	section = "Dialogue and loot",
	foreverOnly = true,
	name = "Skip single-option gossip",
	tooltip = "Goes straight to the only thing an NPC offers, or a flight master's flight map. Hold Shift to see it.",
	default = false,
	conflicts = { Leatrix("AutomateGossip"), { polestar = "qol.skipGossip" }, { naowh = "gossipAuto" } },
})

ns.Feature({
	key = "summons",
	category = "Automation",
	section = "Summons and deaths",
	name = "Accept summons",
	tooltip = "Not somewhere you can't teleport from, and in combat it waits for the fight to end. Hold Shift to "
		.. "answer it yourself.",
	default = false,
	conflicts = { Leatrix("AutoAcceptSummon"), { polestar = "qol.acceptSummon" } },
})

ns.Feature({
	key = "resurrections",
	category = "Automation",
	section = "Summons and deaths",
	name = "Accept resurrections",
	tooltip = "From your group, and not from someone in combat, so a battle resurrection is still yours to time. "
		.. "Waits out the game's delay after dying again soon. Hold Shift to answer it yourself.",
	default = false,
	conflicts = { Leatrix("AutoAcceptRes"), { polestar = "qol.acceptResurrect" } },
})

ns.Feature({
	key = "releasePvP",
	category = "Automation",
	section = "Summons and deaths",
	name = "Release in battlegrounds",
	tooltip = "Releases your spirit as soon as you die in a battleground, unless you can resurrect yourself (a "
		.. "soulstone or Reincarnation) or hold Shift.",
	default = false,
	conflicts = { Leatrix("AutoReleasePvP"), { polestar = "qol.autoReleasePvP" } },
})

ns.Feature({
	key = "declineDuels",
	category = "Automation",
	section = "Groups and duels",
	name = "Decline duels",
	default = false,
	conflicts = { Leatrix("NoDuelRequests"), { polestar = "qol.declineDuels" } },
})

ns.Feature({
	key = "duelFriends",
	category = "Automation",
	section = "Groups and duels",
	name = "Except friends and guild",
	tooltip = "Duels from your friends, Battle.net friends and guild still ask you.",
	default = false,
	parent = "declineDuels",
})

ns.Feature({
	key = "partyFriends",
	category = "Automation",
	section = "Groups and duels",
	name = "Accept invites from friends",
	tooltip = "Party invites from your friends, Battle.net friends and guild. Not while you are queued for a "
		.. "battleground, since joining could take you out of the queue. Hold Shift to answer it yourself.",
	default = false,
	conflicts = { Leatrix("AcceptPartyFriends"), { polestar = "qol.acceptPartyFriends" } },
})

ns.Feature({
	key = "partyStrangers",
	category = "Automation",
	section = "Groups and duels",
	name = "Decline stranger invites",
	tooltip = "Party invites from anyone who isn't your friend, Battle.net friend or in your guild are declined. "
		.. "Hold Shift to answer one yourself.",
	default = false,
	conflicts = { Leatrix("NoPartyInvites"), { polestar = "qol.declinePartyStrangers" } },
})

ns.Feature({
	key = "fastLoot",
	category = "Automation",
	section = "Dialogue and loot",
	name = "Faster auto loot",
	tooltip = "Takes everything at once instead of waiting for the loot window. Only while auto loot applies.",
	default = true,
	conflicts = {
		Leatrix("FasterLooting"),
		{ addon = "SpeedyAutoLoot" },
		{ addon = "AutoLootPlus" },
		{ polestar = "qol.fastLoot" },
		{ naowh = "fastLoot" },
	},
})

-- Normal NPC quests only. Retail uses the same panels for campaign, account,
-- adventure map, item and shared offers, including choices that affect other characters.
local function OrdinaryQuest(id)
	id = ns.Readable(id)
	return id
		and id > 0
		and ns.Readable(C_QuestInfoSystem.GetQuestClassification(id)) == Enum.QuestClassification.Normal
		and ns.Readable(C_CampaignInfo.IsCampaignQuest(id)) == false
		and ns.Readable(C_QuestLog.IsAccountQuest(id)) == false
		and ns.Readable(C_QuestLog.IsQuestFlaggedCompletedOnAccount(id)) == false
		and ns.Readable(C_QuestLog.IsRepeatableQuest(id)) == false
end

local function OrdinaryPanel()
	return ns.Readable(UnitExists("npc"))
		and ns.Readable(UnitIsPlayer("npc")) == false
		and ns.Readable(QuestIsFromAdventureMap()) == false
		and ns.Readable(QuestFlagsPVP()) == false
		and OrdinaryQuest(GetQuestID())
end

local function FreeQuest()
	return OrdinaryPanel()
		and ns.Readable(GetQuestMoneyToGet()) == 0
		and ns.Readable(GetNumQuestItems()) == 0
		and ns.Readable(GetNumQuestCurrencies()) == 0
end

local function Quests()
	return ns.Active("quests") and not IsShiftKeyDown() and not (ns.isRetail and ns.QuestsSecured())
end

-- Quests left open this session because they flag you for PvP, by quest ID, so the NPC's list goes on to the next
-- quest instead of opening the same one again.
local leftForYou = {}

-- Completed quests first, then new ones, one per window: each pick reopens the NPC's list.
local function PickGossipQuest()
	for _, quest in ipairs(C_GossipInfo.GetActiveQuests()) do
		if quest.isComplete and (not ns.isRetail or OrdinaryQuest(quest.questID)) then
			C_GossipInfo.SelectActiveQuest(quest.questID)
			return true
		end
	end
	for _, quest in ipairs(C_GossipInfo.GetAvailableQuests()) do
		if
			not quest.isTrivial
			and (not ns.isRetail or OrdinaryQuest(quest.questID))
			and not leftForYou[quest.questID]
		then
			C_GossipInfo.SelectAvailableQuest(quest.questID)
			return true
		end
	end
	return false
end

-- The server sends each option's type and the game draws its icon from it, so every taxi option carries this
-- icon (Interface\GossipFrame\TaxiGossipIcon) whatever its text or language.
local TAXI_ICON = 132057

-- A lone option, or a flight master's taxi among several. The game selects a lone option only when it flags one
-- (selectOptionWhenOnlyOption) and the NPC does not force gossip; every other lone option is taken here, so the
-- request is never sent twice.
local function GossipOption(options)
	if #options == 1 then
		if options[1].selectOptionWhenOnlyOption and not C_GossipInfo.ForceGossip() then
			return nil
		end
		return options[1]
	end
	for _, option in ipairs(options) do
		if option.icon == TAXI_ICON then
			return option
		end
	end
	return nil
end

local function SkipGossip()
	if C_GossipInfo.GetNumAvailableQuests() > 0 or C_GossipInfo.GetNumActiveQuests() > 0 then
		return
	end
	local option = GossipOption(C_GossipInfo.GetOptions())
	if option and option.status == Enum.GossipOptionStatus.Available then
		C_GossipInfo.SelectOptionByIndex(option.orderIndex)
	end
end

ns.On("GOSSIP_SHOW", function()
	if Quests() and PickGossipQuest() then
		return
	end
	-- GossipOptionUIInfo has no action type. Retail already handles selectOptionWhenOnlyOption.
	if not ns.isRetail and ns.Active("gossip") and not IsShiftKeyDown() then
		SkipGossip()
	end
end)

ns.On("QUEST_GREETING", function()
	if not Quests() then
		return
	end
	for index = 1, GetNumActiveQuests() do
		local _, isComplete = GetActiveTitle(index)
		if isComplete and (not ns.isRetail or OrdinaryQuest(GetActiveQuestID(index))) then
			-- Forever's quest greeting takes an index; Ketho's legacy signature omits it.
			---@diagnostic disable-next-line: redundant-parameter
			SelectActiveQuest(index)
			return
		end
	end
	for index = 1, GetNumAvailableQuests() do
		local isTrivial, _, _, _, questID = GetAvailableQuestInfo(index)
		if not isTrivial and (not ns.isRetail or OrdinaryQuest(questID)) and not leftForYou[questID] then
			-- Forever's quest greeting takes an index; Ketho's legacy signature omits it.
			---@diagnostic disable-next-line: redundant-parameter
			SelectAvailableQuest(index)
			return
		end
	end
end)

-- One the server has already accepted (an item that starts a quest) only needs acknowledging; Blizzard closes an
-- area's own and offers it in a popup. A quest that flags you for PvP waits for you to accept it. The auto-accept
-- calls are guarded: Ketho lists them for retail only.
ns.On("QUEST_DETAIL", function(startItem)
	if not Quests() then
		return
	end
	if ns.isRetail then
		if
			(startItem == nil or startItem == 0)
			and FreeQuest()
			and ns.Readable(QuestGetAutoAccept()) == false
			and ns.Readable(QuestIsFromAreaTrigger()) == false
		then
			AcceptQuest()
		end
	elseif QuestGetAutoAccept and QuestGetAutoAccept() then
		if AcknowledgeAutoAcceptQuest and not (QuestIsFromAreaTrigger and QuestIsFromAreaTrigger()) then
			AcknowledgeAutoAcceptQuest()
		end
	elseif QuestFlagsPVP() then
		leftForYou[GetQuestID()] = true
	else
		AcceptQuest()
	end
end)

-- Retail leaves shared quests to the player.
if not ns.isRetail then
	ns.On("QUEST_ACCEPT_CONFIRM", function()
		if Quests() then
			ConfirmAcceptQuest()
			StaticPopup_Hide("QUEST_ACCEPT")
		end
	end)
end

ns.On("QUEST_PROGRESS", function()
	if Quests() and (not ns.isRetail or FreeQuest()) and IsQuestCompletable() then
		CompleteQuest()
	end
end)

-- A hand-in that costs gold waits for you to pay it.
ns.On("QUEST_COMPLETE", function()
	if not Quests() then
		return
	end
	local choices = GetNumQuestChoices()
	if ns.isRetail then
		choices = ns.Readable(choices)
		if (choices == 0 or choices == 1) and FreeQuest() then
			GetQuestReward(choices)
		end
	elseif choices <= 1 and (GetQuestMoneyToGet() or 0) <= 0 then
		GetQuestReward(choices)
	end
end)

-- The summon popup goes only once the game has taken the answer, checked every half second for up to ten seconds;
-- an accept the server refuses leaves it for you.
local SETTLE, TRIES = 0.5, 20
local SUMMON_POPUPS = { "CONFIRM_SUMMON", "CONFIRM_SUMMON_STARTING_AREA", "CONFIRM_SUMMON_SCENARIO" }

local function HideSummonOnceTaken(tries)
	tries = tries or TRIES
	C_Timer.After(SETTLE, function()
		if C_SummonInfo.GetSummonConfirmTimeLeft() <= 0 then
			for _, popup in ipairs(SUMMON_POPUPS) do
				StaticPopup_Hide(popup)
			end
		elseif tries > 1 then
			HideSummonOnceTaken(tries - 1)
		end
	end)
end

-- Not in combat, and not where the game won't let you teleport out. Shift leaves it for you to answer.
local function Summon()
	if not ns.Active("summons") or C_SummonInfo.GetSummonConfirmTimeLeft() <= 0 then
		return
	end
	if ns.isRetail then
		if
			ns.Readable(C_SummonInfo.GetSummonReason()) ~= Enum.SummonReason.Spell
			or ns.Readable(C_SummonInfo.IsSummonSkippingStartExperience()) ~= false
			or IsShiftKeyDown()
		then
			return
		end
	end
	local combat = UnitAffectingCombat("player")
	if (ns.isRetail and ns.Readable(combat) ~= false) or combat or not PlayerCanTeleport() then
		return
	end
	C_SummonInfo.ConfirmSummon()
	HideSummonOnceTaken()
end

-- Set by a summon Shift skipped, so leaving combat doesn't accept it after all.
local summonSkipped = false
ns.On("CONFIRM_SUMMON", function()
	summonSkipped = IsShiftKeyDown()
	if not summonSkipped then
		Summon()
	end
end)
-- A summon that arrived in combat is accepted once the fight ends, if it still stands.
ns.On("PLAYER_REGEN_ENABLED", function()
	if not summonSkipped then
		Summon()
	end
end)

-- The latest resurrection waiting out the corpse delay; an older wait gives way to it.
local resurrectWait = 0

-- The event names the offerer, and a name resolves to a unit only for a group member; anyone else's combat state is
-- unknown, so their resurrection waits for a click. While the game holds your corpse back (the recovery delay after
-- dying again soon), the accept waits it out, and goes ahead only if the same offer still stands. The game closes
-- its resurrect popups itself once you are alive.
local function Resurrect(offerer, wait)
	if not ns.Active("resurrections") or (wait and wait ~= resurrectWait) then
		return
	end
	local current = ResurrectGetOfferer()
	if ns.isRetail then
		offerer, current = ns.Readable(offerer), ns.Readable(current)
		if not offerer or IsShiftKeyDown() then
			return
		end
	end
	if current ~= offerer then
		return
	end
	local exists = UnitExists(offerer)
	if (ns.isRetail and not ns.Readable(exists)) or not exists then
		return
	end
	local combat = UnitAffectingCombat(offerer)
	if (ns.isRetail and ns.Readable(combat) ~= false) or combat then
		return
	end
	local delay = GetCorpseRecoveryDelay()
	if delay > 0 then
		resurrectWait = resurrectWait + 1
		local token = resurrectWait
		C_Timer.After(delay + 0.1, function()
			Resurrect(offerer, token)
		end)
		return
	end
	AcceptResurrect()
end
ns.On("RESURRECT_REQUEST", function(offerer)
	resurrectWait = resurrectWait + 1
	if not IsShiftKeyDown() then
		Resurrect(offerer)
	end
end)

ns.On("PLAYER_DEAD", function()
	local _, instanceType = IsInInstance()
	if not (ns.Active("releasePvP") and instanceType == "pvp") then
		return
	end
	-- The release popup and any self-resurrection options arrive just after the event. Shift held as you die, or
	-- just after, keeps you where you fell.
	local held = IsShiftKeyDown()
	C_Timer.After(0.5, function()
		local dead = UnitIsDead("player")
		if ns.isRetail then
			if
				not ns.Active("releasePvP")
				or not StaticPopup_Visible("DEATH")
				or select(2, IsInInstance()) ~= "pvp"
			then
				return
			end
			dead = ns.Readable(dead)
		end
		if dead and not (held or IsShiftKeyDown()) and #C_DeathInfo.GetSelfResurrectOptions() == 0 then
			RepopMe()
		end
	end)
end)

-- "Name-Realm" for a name with or without its realm, so players of the same name on other realms never match.
---@param name string
---@return string
local function FullName(name)
	if name:find("-", 1, true) then
		return name
	end
	return name .. "-" .. (GetNormalizedRealmName() or "")
end

-- A Battle.net friend playing this game version as `full`, on any of their game accounts.
---@param full string
---@return boolean
local function BattleNetFriend(full)
	for index = 1, BNGetNumFriends() do
		for slot = 1, C_BattleNet.GetFriendNumGameAccounts(index) do
			local game = C_BattleNet.GetFriendGameAccountInfo(index, slot)
			if
				ns.isRetail
				and (
					not ns.Readable(game)
					or not ns.ReadableArgs(game.realmName, game.characterName, game.clientProgram, game.wowProjectID)
				)
			then
				game = nil
			end
			local realm = game and game.realmName and (game.realmName:gsub("[%s%-]", ""))
			local character = game and game.characterName
			if
				game
				and character
				and game.clientProgram == BNET_CLIENT_WOW
				and game.wowProjectID == WOW_PROJECT_ID
				and FullName(realm and realm ~= "" and character .. "-" .. realm or character) == full
			then
				return true
			end
		end
	end
	return false
end

local function FriendInfo(name)
	local info = C_FriendList.GetFriendInfo(name)
	if ns.isRetail then
		return ns.Readable(info)
	end
	return info
end

-- Whether a player is your friend, Battle.net friend or guildmate. An invite carries the inviter's GUID; a duel
-- request only a name, matched with its realm against the friends list, Battle.net friends' characters and the
-- guild roster.
---@param name string?
---@param guid string?
---@return boolean?
local function Known(name, guid)
	local legacy = not ns.isRetail or C_FriendList.IsLegacyFriendSystemEnabled()
	if guid and guid ~= "" then
		local friend = legacy and C_FriendList.IsFriend(guid)
		local guild = IsGuildMember(guid)
		if ns.isRetail and (ns.Readable(friend) == nil or ns.Readable(guild) == nil) then
			return nil
		end
		if friend or guild then
			return true
		end
		local account = C_BattleNet.GetAccountInfoByGUID(guid)
		if ns.isRetail then
			if not ns.ReadableArgs(account) then
				return nil
			end
			if account then
				return ns.Readable(account.isFriend)
			end
		end
		return account and account.isFriend or false
	end
	if not name then
		return false
	end
	local full = FullName(name)
	if (legacy and (FriendInfo(name) or FriendInfo(full))) or BattleNetFriend(full) then
		return true
	end
	if IsInGuild() then
		for member in ns.GuildMembers() do
			if member and FullName(member) == full then
				return true
			end
		end
	end
	return false
end

-- The guild roster is read from the client, which fills it only once asked.
ns.On("PLAYER_ENTERING_WORLD", function()
	if ns.Active("duelFriends") and IsInGuild() then
		C_GuildInfo.GuildRoster()
	end
end)

ns.On("DUEL_REQUESTED", function(challenger)
	if ns.isRetail and (ns.ChatRestricted() or not ns.Readable(challenger)) then
		return
	end
	if ns.Active("declineDuels") and not (ns.Active("duelFriends") and Known(challenger)) then
		CancelDuel()
		StaticPopup_Hide("DUEL_REQUESTED")
	end
end)

-- Joining a group can drop you from a queue: the game's own check where it has one, else battleground queues.
local function Queued()
	if WillAcceptInviteRemoveQueues then
		return not not WillAcceptInviteRemoveQueues()
	end
	for index = 1, GetMaxBattlefieldID() do
		local status = GetBattlefieldStatus(index)
		if status == "queued" or status == "confirm" then
			return true
		end
	end
	return false
end

-- The accept popup goes once you are in the group, checked every half second for up to ten seconds; an accept the
-- server refuses leaves it for you.
local function HideInviteOnceGrouped(tries)
	tries = tries or 20
	C_Timer.After(0.5, function()
		if IsInGroup() then
			StaticPopup_Hide("PARTY_INVITE")
		elseif tries > 1 then
			HideInviteOnceGrouped(tries - 1)
		end
	end)
end

-- An ordinary invite only: one asking for a role or into a quest session has its own window and is left to you.
ns.On("PARTY_INVITE_REQUEST", function(inviter, tank, healer, damage, _, _, guid, questSession, retailSession)
	-- Retail inserts allowMultipleRoles before inviterGUID.
	if ns.isRetail then
		guid, questSession = ns.Readable(questSession), ns.Readable(retailSession)
		if
			ns.ChatRestricted()
			or not ns.Readable(inviter)
			or not guid
			or guid == ""
			or questSession ~= false
			or ns.Readable(tank) ~= false
			or ns.Readable(healer) ~= false
			or ns.Readable(damage) ~= false
		then
			return
		end
	end
	local friends, strangers = ns.Active("partyFriends"), ns.Active("partyStrangers")
	if not (friends or strangers) or IsShiftKeyDown() or tank or healer or damage or questSession then
		return
	end
	local known = Known(inviter, guid)
	if known and friends and not Queued() then
		AcceptGroup()
		HideInviteOnceGrouped()
	elseif known == false and strangers then
		DeclineGroup()
		-- Next frame, after the game has shown its popup for the invite.
		C_Timer.After(0, function()
			StaticPopup_Hide("PARTY_INVITE")
		end)
	end
end)

-- The game can send LOOT_READY again for the same loot window, sometimes with slots the first one didn't have yet:
-- each slot is asked for once per window, and a repeat takes only the slots still unasked. LOOT_CLOSED ends the
-- window; so does a second's quiet, in case a failed open never closed it.
local WINDOW = 1
local requested, requestedAt = {}, nil

ns.On("LOOT_READY", function(autoLoot)
	if ns.isRetail then
		autoLoot = ns.Readable(autoLoot)
	end
	if not (ns.Active("fastLoot") and autoLoot) then
		return
	end
	local now = GetTime()
	if requestedAt and now - requestedAt > WINDOW then
		requested = {}
	end
	requestedAt = now
	for slot = GetNumLootItems(), 1, -1 do
		if not requested[slot] then
			requested[slot] = true
			LootSlot(slot)
		end
	end
end)

ns.On("LOOT_CLOSED", function()
	requested, requestedAt = {}, nil
end)
