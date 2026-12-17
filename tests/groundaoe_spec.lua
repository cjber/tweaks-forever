-- Features/GroundAoe.lua: the learned ground-targeted spells and the saved choice, the macro the secure button casts,
-- aiming and restoring the camera, deferral in combat, off by default, and the carry-over from Ground AoE Forever
-- (account switch once, spell and key once per character). Frames, settings and the client simulator are covered by
-- tests/sim/ground_aoe_scenario.lua.
local features, inits, handlers, changed = {}, {}, {}, {}
local db, char = {}, {}
local ns
ns = {
	L = setmetatable({}, {
		__index = function(_, key)
			return key
		end,
	}),
	Feature = function(feature)
		features[feature.key] = feature
	end,
	Init = function(fn)
		inits[#inits + 1] = fn
	end,
	Active = function(key)
		return not not db[key] and not ns.conflict
	end,
	OnSettingChanged = function(key, fn)
		changed[key] = fn
	end,
	On = function(event, fn)
		handlers[event] = handlers[event] or {}
		handlers[event][#handlers[event] + 1] = fn
	end,
	core = {
		SafeCall = function(_, fn, ...)
			return fn(...)
		end,
	},
	db = db,
}
local cvars = {
	CursorFreelookCentering = "0",
	CursorStickyCentering = "0",
	CursorCenteredYPos = "0.6",
	cameraYawMoveSpeed = "180.000000",
	cameraPitchMoveSpeed = "90.000000",
}
local camera = { saved = {}, view = nil, mouselook = false, started = 0, stopped = 0 }
local known = { [10] = true, [2120] = false, [5740] = false, [16914] = false, [1510] = false, [1543] = false }
local names = {
	[10] = "Blizzard",
	[2120] = "Flamestrike",
	[5740] = "Rain of Fire",
	[16914] = "Hurricane",
	[1510] = "Volley",
	[1543] = "Flare",
}
local timers = {}
local combat = false
local buttons = {}
local bindings = {}
local bindingsSaved = 0
local opened
local env = setmetatable({
	CreateFrame = function(kind, name)
		local button = {
			kind = kind,
			name = name,
			attributes = {},
			scripts = {},
			clicks = {},
			RegisterForClicks = function(self, ...)
				self.clicks = { ... }
			end,
			SetAttribute = function(self, key, value)
				self.attributes[key] = value
			end,
			GetAttribute = function(self, key)
				return self.attributes[key]
			end,
			SetScript = function(self, key, fn)
				self.scripts[key] = fn
			end,
		}
		buttons[name or kind] = button
		return button
	end,
	UIParent = {},
	C_Spell = {
		GetSpellInfo = function(id)
			return names[id] and { name = names[id] } or nil
		end,
	},
	C_SpellBook = {
		IsSpellKnown = function(id)
			return known[id] == true
		end,
		IsSpellKnownOrInSpellBook = function(id)
			return known[id] == true
		end,
	},
	Enum = {
		SpellBookSpellBank = { Player = 0 },
		SpellBookItemType = { Spell = 1 },
	},
	C_CVar = {
		GetCVar = function(name)
			return cvars[name]
		end,
		SetCVar = function(name, value)
			cvars[name] = value
			return true
		end,
	},
	C_Timer = {
		After = function(_, callback)
			timers[#timers + 1] = callback
		end,
	},
	SaveView = function(index)
		camera.saved[#camera.saved + 1] = index
	end,
	SetView = function(index)
		camera.view = index
	end,
	IsMouselooking = function()
		return camera.mouselook
	end,
	MouselookStart = function()
		camera.mouselook = true
		camera.started = camera.started + 1
	end,
	MouselookStop = function()
		camera.mouselook = false
		camera.stopped = camera.stopped + 1
	end,
	InCombatLockdown = function()
		return combat
	end,
	GetBindingKey = function(action)
		local keys = {}
		for key, bound in pairs(bindings) do
			if bound == action then
				keys[#keys + 1] = key
			end
		end
		table.sort(keys)
		return unpack(keys)
	end,
	SetBinding = function(key, action)
		assert(not combat, "bindings are not changed in combat")
		bindings[key] = action
	end,
	SaveBindings = function(set)
		assert(set == 1)
		bindingsSaved = bindingsSaved + 1
	end,
	GetCurrentBindingSet = function()
		return 1
	end,
	ForeverCore = {
		CharacterKey = function()
			return "Anna-Realm"
		end,
		OpenSettingsPanel = function(...)
			opened = { ... }
		end,
	},
	Settings = { KEYBINDINGS_CATEGORY_ID = 7 },
	ADDONS = "AddOns",
	TweaksForeverCharDB = char,
}, { __index = _G })
env._G = env
local function RunTimers()
	local pending = timers
	timers = {}
	for _, callback in ipairs(pending) do
		callback()
	end
end
setfenv(assert(loadfile("Features/GroundAoe.lua")), env)("TweaksForever", ns)
local model = ns.GroundAoe
local macro = features.groundAoe
local spell = features.groundAoeSpell

-- Registered off by default, standing down for the old addon, with the key button and a per-character spell list.
assert(macro.default == false and macro.category == "Interface" and macro.section == "Spells and training")
assert(macro.conflicts[1].addon == "GroundAoeForever" and spell.conflicts[1].addon == "GroundAoeForever")
assert(macro.buttonName == "Set key")
assert(macro.tooltip:find("Tweaks Forever", 1, true), "the tooltip says where the key is")
macro.button()
assert(opened[1] == 7 and opened[2] == "AddOns", "the button opens Key Bindings at the AddOns section")
assert(spell.parent == "groundAoe" and spell.perCharacter == true and spell.default == "")
assert(env["BINDING_NAME_CLICK TweaksForeverGroundAoeButton:LeftButton"] == "Aim and cast spell")

-- The dropdown lists the learned spells as text IDs, or one empty entry when none is known.
local function login()
	for _, fn in ipairs(inits) do
		fn()
	end
end
local options = spell.options()
assert(#options == 1 and options[1][1] == "10" and options[1][2] == "Blizzard")
known[10] = false
options = spell.options()
assert(#options == 1 and options[1][1] == "" and options[1][2] == "No ground-targeted spell learned yet")
known[10] = true

-- Nothing to carry over, so the feature stays off: the button exists with no macro, and a press does nothing.
char.groundAoeSpell = ""
login()
local button = buttons.TweaksForeverGroundAoeButton
assert(button and button.attributes.type == "macro" and button.attributes.useOnKeyDown == false)
assert(button.clicks[1] == "AnyDown" and button.clicks[2] == "AnyUp")
assert(db.groundAoe == nil and db.groundAoeMigrated == nil and char.groundAoeMigrated == nil)
assert(char.groundAoeSpell == "10", "the first learned spell is saved when the saved one is not learned")
assert(button.attributes.macrotext == nil, "the macro is cleared while the feature is off")
button.scripts.PreClick(button, "LeftButton", true)
assert(not model.IsAiming() and camera.started == 0, "off, a press does not aim")

-- Turned on: the macro casts the highest rank at the cursor and stops on a channel.
db.groundAoe = true
changed.groundAoe()
assert(button.attributes.macrotext == "/stopmacro [channeling]\n/cast [@cursor] Blizzard")
-- Turned off again clears it.
db.groundAoe = false
changed.groundAoe()
assert(button.attributes.macrotext == nil)
db.groundAoe = true
changed.groundAoe()
-- The old addon being loaded stands the feature down.
ns.conflict = true
changed.groundAoe()
assert(button.attributes.macrotext == nil, "stands down for the old addon")
ns.conflict = nil
changed.groundAoe()

-- The spellbook name check finds a learned higher rank whose base ID is no longer marked known.
known[10], known[5740] = false, true
char.groundAoeSpell = "5740"
local skillLines = { [1] = { numSpellBookItems = 1, itemIndexOffset = 0 } }
env.C_SpellBook.GetNumSpellBookSkillLines = function()
	return 1
end
env.C_SpellBook.GetSpellBookSkillLineInfo = function()
	return skillLines[1]
end
env.C_SpellBook.GetSpellBookItemInfo = function()
	return { name = "Rain of Fire", itemType = 1 }
end
handlers.SPELLS_CHANGED[1]()
assert(button.attributes.macrotext == "/stopmacro [channeling]\n/cast [@cursor] Rain of Fire")

-- A saved choice that is no longer learned becomes the first learned spell.
char.groundAoeSpell = "2120"
handlers.SPELLS_CHANGED[1]()
assert(char.groundAoeSpell == "5740")

-- Press saves preset 5 and starts camera aiming with the cursor centred; release restores every setting and the view.
button.scripts.PreClick(button, "LeftButton", true)
assert(model.IsAiming(), "aiming on key down")
assert(camera.saved[1] == 5, "view saved in preset 5")
assert(cvars.CursorCenteredYPos == "0.5" and cvars.CursorStickyCentering == "1")
assert(cvars.CursorFreelookCentering == "0", "centring is a one-start bounce, then the cursor stays put")
assert(cvars.cameraYawMoveSpeed == "0.1" and cvars.cameraPitchMoveSpeed == "0.1", "the warp turn is dipped")
assert(camera.mouselook and camera.started == 2 and camera.stopped == 1, "bounce then normal mouse look")
RunTimers()
assert(cvars.cameraYawMoveSpeed == "180.000000" and cvars.cameraPitchMoveSpeed == "90.000000", "speeds restore")
button.scripts.PreClick(button, "LeftButton", false)
button.scripts.PostClick(button, "LeftButton", false)
assert(not model.IsAiming())
assert(cvars.CursorFreelookCentering == "0" and cvars.CursorStickyCentering == "0")
assert(cvars.CursorCenteredYPos == "0.6")
assert(not camera.mouselook and camera.stopped == 2)
assert(camera.view == 5, "view restored after the cast")

-- An existing mouse look is not stopped or changed on release.
camera.mouselook = true
local started, stopped = camera.started, camera.stopped
button.scripts.PreClick(button, "LeftButton", true)
button.scripts.PostClick(button, "LeftButton", false)
assert(camera.mouselook and camera.started == started and camera.stopped == stopped)
assert(cvars.CursorCenteredYPos == "0.6", "an existing mouse look keeps its cursor settings")
camera.mouselook = false

-- A loading screen while the key is held restores the camera.
button.scripts.PreClick(button, "LeftButton", true)
handlers.PLAYER_LEAVING_WORLD[1]()
assert(not model.IsAiming() and not camera.mouselook and cvars.CursorCenteredYPos == "0.6")

-- No spell learned: nothing is cast, nothing aims, and the saved value is left alone.
env.C_SpellBook.GetNumSpellBookSkillLines = function()
	return 0
end
known[5740] = false
handlers.SPELLS_CHANGED[1]()
assert(button.attributes.macrotext == nil and char.groundAoeSpell == "5740")
local before = camera.started
button.scripts.PreClick(button, "LeftButton", true)
assert(not model.IsAiming() and camera.started == before, "no spell, no aim")
known[5740] = true
handlers.SPELLS_CHANGED[1]()
assert(button.attributes.macrotext:find("Rain of Fire", 1, true))

-- A spellbook change in combat waits for combat to end before writing the secure button.
combat = true
known[1543] = true
char.groundAoeSpell = "1543"
handlers.SPELLS_CHANGED[1]()
assert(button.attributes.macrotext:find("Rain of Fire", 1, true), "combat leaves the secure attribute alone")
combat = false
handlers.PLAYER_REGEN_ENABLED[1]()
assert(button.attributes.macrotext:find("Flare", 1, true), "combat end applies the chosen spell")

-- The old addon's save carries over: the feature turns on once, and each character brings its spell and its key.
local function Fresh(old)
	db, char = {}, {}
	ns.db = db
	env.TweaksForeverCharDB = char
	env.GroundAoeForeverDB = old
	known[10], known[1543], known[5740] = true, true, false
	char.groundAoeSpell = ""
	bindingsSaved = 0
end
Fresh({ characters = { ["Anna-Realm"] = { spellID = 1543 }, ["Ben-Realm"] = { spellID = 10 } } })
bindings = {
	F = "CLICK GroundAoeForeverCastButton:LeftButton",
	G = "CLICK GroundAoeForeverCastButton:LeftButton",
	H = "OTHER",
}
login()
assert(db.groundAoe == true and db.groundAoeMigrated == true, "the old addon's save turns the feature on")
assert(char.groundAoeSpell == "1543" and char.groundAoeMigrated == true, "this character's spell carries over as text")
assert(bindings.F == "CLICK TweaksForeverGroundAoeButton:LeftButton" and bindings.G == bindings.F, "every key moves")
assert(bindings.H == "OTHER" and bindingsSaved == 1, "other keys are left and the bindings are saved once")
assert(buttons.TweaksForeverGroundAoeButton.attributes.macrotext:find("Flare", 1, true))
-- A second login changes nothing, so a choice made afterwards sticks.
db.groundAoe, char.groundAoeSpell = false, "10"
login()
assert(db.groundAoe == false and char.groundAoeSpell == "10" and bindingsSaved == 1)
-- Another character logs in later: the account flag is set, but it still brings its own spell and key.
local second = {}
env.TweaksForeverCharDB = second
second.groundAoeSpell = ""
env.ForeverCore.CharacterKey = function()
	return "Ben-Realm"
end
bindings.J = "CLICK GroundAoeForeverCastButton:LeftButton"
login()
assert(db.groundAoe == false, "the account switch is not set again")
assert(second.groundAoeSpell == "10" and second.groundAoeMigrated == true and bindings.J:find("Tweaks"))
assert(bindingsSaved == 2)
-- A character with no entry, and a save with no key, still finish.
env.ForeverCore.CharacterKey = function()
	return "Cara-Realm"
end
local third = { groundAoeSpell = "" }
env.TweaksForeverCharDB = third
login()
assert(third.groundAoeMigrated == true and third.groundAoeSpell == "10" and bindingsSaved == 2)
-- No old addon, no change.
Fresh(nil)
bindings = { F = "CLICK GroundAoeForeverCastButton:LeftButton" }
login()
assert(db.groundAoe == nil and db.groundAoeMigrated == nil and char.groundAoeMigrated == nil and bindingsSaved == 0)
assert(bindings.F == "CLICK GroundAoeForeverCastButton:LeftButton")
-- A login in combat waits: no rebinding under lockdown.
Fresh({ characters = { ["Cara-Realm"] = { spellID = 1543 } } })
bindings = { F = "CLICK GroundAoeForeverCastButton:LeftButton" }
combat = true
login()
assert(db.groundAoe == true and not char.groundAoeMigrated and bindingsSaved == 0)
combat = false
handlers.PLAYER_REGEN_ENABLED[1]()
assert(char.groundAoeMigrated and char.groundAoeSpell == "1543" and bindings.F:find("Tweaks") and bindingsSaved == 1)
print("groundaoe: ok")
