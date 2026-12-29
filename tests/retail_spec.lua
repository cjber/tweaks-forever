-- Parse the actual load lists, including those in the packaged addon.
local loader = dofile("tools/forever_sim/loader.lua")
local file = assert(io.open("TweaksForever.toc"))
local source = file:read("*a")
file:close()
local function Files(flavor)
	local toc = loader.parseToc(source, flavor)
	assert(toc.metadata.Interface == "16001, 120107")
	local files = {}
	for _, path in ipairs(toc.files) do
		files[path] = true
	end
	return files
end
local retail, forever = Files("retail"), Files("forever")
assert(retail["Core/Retail.lua"] and not forever["Core/Retail.lua"])
assert(forever["Core/Forever.lua"] and not retail["Core/Forever.lua"])
assert(retail["Data/Credits.lua"] and forever["Data/Credits.lua"], "both games load the player credits")
for path in pairs(forever) do
	if path:match("^Data/") and path ~= "Data/Credits.lua" then
		assert(not retail[path], path)
	end
end
for _, path in ipairs({
	"Integrations/QuestieSource.lua",
	"UI/Spellbook.lua",
	"UI/TrainAll.lua",
	"UI/BeastTraining.lua",
	"UI/PetTrainer.lua",
	"Features/RecipeScout.lua",
	"UI/RecipeScoutCard.lua",
	"Features/TalentReminder.lua",
	"Quests/QuestiePins.lua",
	"Quests/QuestGivers.lua",
	"Quests/QuestProgress.lua",
	"Map/Campsites.lua",
	"Map/DungeonMaps.lua",
	"Map/Exploration.lua",
	"Map/ZoneLevels.lua",
	"UI/Errors.lua",
}) do
	assert(forever[path] and not retail[path], path)
end

local secret = setmetatable({}, {
	__index = error,
	__concat = error,
	__tostring = error,
	__lt = error,
	__add = error,
})
local privateTable = setmetatable({}, { __index = error })
local callbacks, filters = {}, {}
local restricted, combat, permission = false, false, true
local calls, invites = 0, 0
local env = setmetatable({
	canaccessvalue = function(value)
		return not rawequal(value, secret)
	end,
	canaccesstable = function(value)
		assert(type(value) == "table" and not rawequal(value, secret), "check the value before its contents")
		return value ~= privateTable
	end,
	InCombatLockdown = function()
		return combat
	end,
	Enum = {
		AddOnRestrictionType = { Chat = 5 },
		ClubMemberPresence = { Online = 1, Away = 4, Busy = 5 },
		SpellBookItemType = { Spell = 1 },
		SpellBookSpellBank = { Player = 0 },
	},
	C_RestrictedActions = {
		IsAddOnRestrictionActive = function(kind)
			assert(kind == 5)
			return restricted
		end,
	},
	C_Club = {
		GetGuildClubId = function()
			return 3
		end,
		GetClubMembers = function()
			return { secret, 1, 2, 3 }
		end,
		GetMemberInfo = function(_, id)
			if id == 1 then
				return secret
			end
			if id == 2 then
				return { name = secret }
			end
			return { name = "Reader", level = secret, zone = secret, presence = 1 }
		end,
	},
	ChatFrameUtil = {
		AddMessageEventFilter = function(event, fn)
			filters[event] = fn
		end,
		AddSenderNameFilter = function(fn)
			filters.name = fn
		end,
	},
	C_PartyInfo = {
		CanInvite = function()
			return permission
		end,
		InviteUnit = function(name)
			assert(name == "Reader")
			invites = invites + 1
		end,
	},
	strtrim = function(s)
		return s:match("^%s*(.-)%s*$")
	end,
	C_SpellBook = {
		GetNumSpellBookSkillLines = function()
			return 1
		end,
		GetSpellBookSkillLineInfo = function()
			return { itemIndexOffset = 1, numSpellBookItems = 6 }
		end,
		GetSpellBookItemInfo = function(slot)
			return { spellID = slot, itemType = slot == 3 and 2 or 1, isPassive = slot == 4, isOffSpec = slot == 5 }
		end,
		IsSpellKnown = function(id)
			return id ~= 6
		end,
	},
	C_Spell = {
		IsSpellHarmful = function(id)
			if id == 7 then
				return secret
			end
			return true
		end,
	},
}, { __index = _G })
local ns = {
	On = function(event, fn)
		callbacks[event] = fn
	end,
	Init = function() end,
	Feature = function() end,
	Active = function()
		return true
	end,
	L = setmetatable({}, {
		__index = function(_, key)
			return key
		end,
	}),
	db = { whisperInviteKeyword = "inv" },
}
for _, path in ipairs({
	"Core/Retail.lua",
	"Core/Secret.lua",
	"Chat/Shared.lua",
	"Features/WhisperInvite.lua",
	"Features/LootConfirm.lua",
	"UI/WhatsNew.lua",
}) do
	assert(retail[path])
	setfenv(assert(loadfile(path)), env)("TweaksForever", ns)
end
assert(ns.isRetail and ns.Readable(secret) == nil)
assert(not ns.ReadableArgs("public", nil, secret))
assert(ns.ReadableArgs(false, nil, true))
assert(ns.Readable(privateTable) == nil, "a public table can have inaccessible contents")
assert(not ns.ReadableArgs("public", nil, privateTable), "private table after a nil argument")
assert(not ns.Usable(privateTable), "do not index a frame with private contents")
assert(ns.ReadableArgs({}, false, nil), "ordinary tables and false remain readable")
assert(not callbacks.LOOT_BIND_CONFIRM)
assert(not ns.WHATS_NEW:find("rank"))
local nextMember = ns.GuildMembers()
local name, level, zone, online = nextMember()
assert(name == "Reader" and not level and not zone and online and not nextMember())
assert(table.concat(ns.BookSpells(false), ",") == "2,7")
assert(table.concat(ns.BookSpells(true), ",") == "2")
local function Seen()
	calls = calls + 1
end
ns.Chat.Filter({ "CHAT_MSG_SAY" }, Seen)
ns.Chat.NameFilter(Seen)
filters.CHAT_MSG_SAY({}, "CHAT_MSG_SAY", "public", secret)
filters.name("Reader", nil, secret)
local whisper = callbacks.CHAT_MSG_WHISPER
whisper("inv", secret)
whisper(secret, "Reader")
restricted = true
assert(ns.GuildMembers()() == nil)
filters.name("Reader")
whisper("inv", "Reader")
restricted, combat = false, true
whisper("inv", "Reader")
combat, permission = false, secret
whisper("inv", "Reader")
assert(calls == 0 and invites == 0)
permission = true
filters.name("Reader")
whisper("inv", "Reader")
assert(calls == 1 and invites == 1)
-- The simulator carries a shared CVar snapshot. A missing control must leave its option out.
env.C_CVar = { GetCVar = function() end }
ns.Feature = error
for _, path in ipairs({ "Features/GroundAoe.lua", "UI/CameraZoom.lua", "UI/ScreenGlow.lua", "UI/LootSparkles.lua" }) do
	setfenv(assert(loadfile(path)), env)("TweaksForever", ns)
end
-- A protected frame or a private vehicle state must not lead to art or bar changes.
env.C_AddOns = {
	IsAddOnLoaded = function()
		return false
	end,
}
env.hooksecurefunc = function() end
env.PlayerFrame = { state = secret }
ns.Feature = function() end
ns.OnSettingChanged = function() end
ns.Init = function(initialize)
	initialize()
end
local portrait = assert(loadfile("UI/PortraitOnly.lua"))
setfenv(portrait, env)("TweaksForever", ns)
env.PlayerFrame = {
	IsForbidden = function()
		return true
	end,
}
portrait("TweaksForever", ns)
print("retail: load lists, spellbook, roster, restricted chat, invitations, loot, CVars and player frame passed")
