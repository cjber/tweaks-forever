local callbacks, scripts, registered, attrs = {}, {}, {}, {}
local secret = {}
local slotItem, skill, now, bound, focus, combat, mounted = 123, 7, 0, false
local db = {}
local ns = {
	isRetail = true,
	db = db,
	Feature = function(feature)
		if not feature.foreverOnly then
			db[feature.key] = feature.default
		end
	end,
	Active = function(key)
		assert(db[key] ~= nil, "unexpected feature " .. key)
		return db[key]
	end,
	Init = function(fn)
		fn()
	end,
	On = function(event, fn)
		callbacks[event] = fn
	end,
	OnSettingChanged = function(key, fn)
		callbacks[key] = fn
	end,
}
local volumes = { Sound_SFXVolume = "0.4", Sound_MusicVolume = "0.3", Sound_AmbienceVolume = "0.6" }
local frame = {
	RegisterUnitEvent = function(_, event, unit)
		assert(unit == "player")
		registered[event] = true
	end,
	SetScript = function(_, key, fn)
		scripts[key] = fn
	end,
	RegisterForClicks = function() end,
	SetAttribute = function(_, key, value)
		assert(key ~= "item" and key ~= "target-slot", "never apply a weapon lure")
		attrs[key] = value
	end,
	GetName = function()
		return "TweaksForeverFishingButton"
	end,
}
local env = setmetatable({
	canaccessvalue = function(value)
		return value ~= secret
	end,
	CreateFrame = function(kind, _, _, template)
		if kind == "Button" then
			assert(template == "SecureActionButtonTemplate")
		end
		return frame
	end,
	GetCVar = function(key)
		return volumes[key]
	end,
	SetCVar = function(key, value)
		volumes[key] = value
	end,
	C_PaperDollInfo = {
		GetInventorySlotInfo = function(slot)
			assert(slot == "FishingToolSlot")
			return 28
		end,
	},
	GetInventoryItemID = function(unit, slot)
		assert(unit == "player" and slot == 28)
		return slotItem
	end,
	C_Spell = {
		GetSpellName = function(id)
			assert(id ~= secret)
			return id == 11 and "Pêche" or "Other channel"
		end,
	},
	GetProfessions = function()
		return nil, nil, nil, skill
	end,
	GetProfessionInfo = function(index)
		assert(index == 7)
		return "Pêche", nil, nil, nil, 2, 20
	end,
	Enum = { SpellBookSpellBank = { Player = 0 } },
	C_SpellBook = {
		GetSpellBookItemInfo = function(slot, bank)
			assert(bank == 0 and (slot == 21 or slot == 22))
			return { name = slot == 22 and "Pêche" or "Other ability", isPassive = false }
		end,
	},
	GetMouseFoci = function()
		return { focus }
	end,
	WorldFrame = {},
	GetTime = function()
		return now
	end,
	IsMounted = function()
		return mounted
	end,
	InCombatLockdown = function()
		return combat
	end,
	IsMouselooking = function()
		return false
	end,
	SetOverrideBindingClick = function(button, priority, key, name)
		assert(button == frame and priority and key == "BUTTON2" and name == frame:GetName())
		bound = true
	end,
	ClearOverrideBindings = function()
		bound = false
	end,
}, { __index = _G })
db.savedSounds = { Sound_SFXVolume = "0.7" }
for _, file in ipairs({ "Core/Secret.lua", "Features/Fishing.lua" }) do
	setfenv(assert(loadfile(file)), env)("TweaksForever", ns)
end
assert(db.easyCast == false and db.fishingSounds == false and db.lureWarning == nil and db.applyLure == nil)
local function Click()
	now = now + 0.15
	callbacks.GLOBAL_MOUSE_DOWN("RightButton")
end
local function Pair()
	now = now + 1
	Click()
	Click()
end
Pair()
assert(not bound)
db.easyCast = true
focus = {}
Click()
focus = nil
Click()
assert(not bound, "both clicks must be in the world")
now = now + 1
mounted = true
Click()
mounted = false
Click()
assert(not bound, "a mounted click cannot start a fishing pair")
combat = true
Pair()
combat = false
mounted = true
Pair()
mounted = false
skill = nil
Pair()
skill = 7
slotItem = secret
Pair()
slotItem = nil
Pair()
assert(not bound)
slotItem = 123
Pair()
assert(bound and attrs.type == "spell" and attrs.spell == "Pêche")
scripts.PostClick(frame, "RightButton", false)
assert(not bound)
local function Restored()
	assert(
		volumes.Sound_SFXVolume == "0.7"
			and volumes.Sound_MusicVolume == "0.3"
			and volumes.Sound_AmbienceVolume == "0.6"
			and not db.savedSounds
	)
end
local function Channel(event, spell)
	assert(registered[event])
	scripts.OnEvent(frame, event, "player", secret, spell)
end
local start = "UNIT_SPELLCAST_CHANNEL_START"
db.fishingSounds = true
callbacks.fishingSounds()
Restored()
Channel(start, secret)
Channel(start, 22)
Restored()
Channel(start, 11)
assert(volumes.Sound_SFXVolume == "1" and volumes.Sound_MusicVolume == "0")
Channel("UNIT_SPELLCAST_CHANNEL_STOP", secret)
Restored()
Channel(start, 11)
db.fishingSounds = false
callbacks.fishingSounds()
Restored()
db.fishingSounds = true
callbacks.fishingSounds()
assert(db.savedSounds)
callbacks.PLAYER_LEAVING_WORLD()
Restored()
Channel(start, 11)
callbacks.PLAYER_LOGOUT()
Restored()
print("retail_fishing: ok")
