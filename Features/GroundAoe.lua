---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L

-- Aim and cast at the cursor: one key aims a ground-targeted spell with the camera and casts it where the cursor is.
-- Holding the key saves the view in camera preset 5, centres the cursor and starts mouse look; releasing casts the
-- spell at the cursor through a secure button, so it works in combat, and puts the view and cursor settings back.
-- This feature was the separate addon Ground AoE Forever. The idea of one-key, camera-aimed ground targeting comes
-- from the Stand and AoE addon; no code was copied from it.

local KEY, SPELL = "groundAoe", "groundAoeSpell"
local BUTTON = "TweaksForeverGroundAoeButton"
local OLD_BINDING = "CLICK GroundAoeForeverCastButton:LeftButton"
local NEW_BINDING = "CLICK " .. BUTTON .. ":LeftButton"
local VIEW = 5

-- Every rank of the ground-targeted spells a player can learn in WoW: Forever, lowest first, from the client's
-- SkillLineAbility and SpellName tables at build 1.60.1.71427 (wago.tools). The first rank stands for the spell in the
-- saved setting; the client casts the highest learned rank of the named spell.
local SPELLS = ns.isRetail and {}
	or {
		{ 10, 6141, 8427, 10185, 10186, 10187 }, -- Blizzard (Mage)
		{ 2120, 2121, 8422, 8423, 10215, 10216 }, -- Flamestrike (Mage)
		{ 5740, 6219, 11677, 11678 }, -- Rain of Fire (Warlock)
		{ 16914, 17401, 17402 }, -- Hurricane (Druid)
		{ 1510, 14294, 14295 }, -- Volley (Hunter)
		{ 1543 }, -- Flare (Hunter)
	}

-- The client's cursor and mouse look settings changed during an aim and restored afterwards. A start with
-- CursorFreelookCentering on warps the cursor to the screen centre, so the two camera turn speeds are dipped for
-- that one start to keep the warp from turning the camera.
local CURSOR = {
	centering = "CursorFreelookCentering",
	sticky = "CursorStickyCentering",
	y = "CursorCenteredYPos",
	yawSpeed = "cameraYawMoveSpeed",
	pitchSpeed = "cameraPitchMoveSpeed",
}
local AIM = {
	centering = "1",
	sticky = "1",
	y = "0.5",
	speed = "0.1",
}

if ns.isRetail then
	for _, name in pairs(CURSOR) do
		if C_CVar.GetCVar(name) == nil then
			return
		end
	end
end

ns.Feature({
	key = KEY,
	category = "Interface",
	section = "Spells and training",
	name = "Aim and cast at the cursor",
	retailTooltip = "Hold the key to aim with the camera. Release to cast at the cursor. Aiming replaces camera preset 5.",
	tooltip = "Hold one key to aim a ground-targeted spell with the camera, and release it to cast the spell there. "
		.. "Choose the key with Set key, or under Key Bindings, AddOns, Tweaks Forever. Your view is kept in camera "
		.. "preset 5 while you aim, replacing anything saved there, and the cursor moves to the screen centre. "
		.. "Goodie items are not covered.",
	default = false,
	buttonName = "Set key",
	button = function()
		ForeverCore.OpenSettingsPanel(Settings.KEYBINDINGS_CATEGORY_ID, ADDONS)
	end,
})

local function WatchBook(refresh)
	ns.On("SPELLS_CHANGED", refresh)
	ns.On("PLAYER_TALENT_UPDATE", refresh)
	ns.On("PLAYER_SPECIALIZATION_CHANGED", function(unit)
		if unit == "player" then
			refresh()
		end
	end)
end

-- The saved choice is a spell ID as text. An empty string means no choice.
ns.Feature({
	key = SPELL,
	category = "Interface",
	section = "Spells and training",
	name = "Spell",
	retailTooltip = "Choose a ground-targeted spell. The list includes all active spells in your spellbook.",
	tooltip = "The ground-targeted spell cast when you use your key. It casts your highest learned rank.",
	default = "",
	parent = KEY,
	perCharacter = true,
	watchOptions = ns.isRetail and WatchBook or nil,
	options = function()
		local known = ns.GroundAoe.Known()
		if #known == 0 then
			return { { "", L["None learned yet"] } }
		end
		local options = {}
		if ns.isRetail then
			options[1] = { "", L["Choose a spell"] }
		end
		for _, spell in ipairs(known) do
			options[#options + 1] = { tostring(spell.id), spell.name }
		end
		return options
	end,
})

---@class TFGroundAoe
local Model = {}
ns.GroundAoe = Model

local button
local aiming
local saved
local speedRestore
local needsApply
local needsMigration

---@param id integer
---@return string?
local function SpellName(id)
	local info = C_Spell.GetSpellInfo(id)
	if ns.isRetail then
		return ns.Readable(info) and ns.Readable(info.name)
	end
	return info and info.name or nil
end

-- Every supported spell this character has learned. Each rank is asked for, because a lower rank may no longer count
-- as known once a higher one replaces it.
---@return { id: integer, name: string }[]
function Model.Known()
	local result = {}
	if ns.isRetail then
		for _, id in ipairs(ns.BookSpells(false)) do
			local name = SpellName(id)
			if name then
				result[#result + 1] = { id = id, name = name }
			end
		end
		return result
	end
	for _, ranks in ipairs(SPELLS) do
		for _, rank in ipairs(ranks) do
			if C_SpellBook.IsSpellKnown(rank) or C_SpellBook.IsSpellKnownOrInSpellBook(rank) then
				local name = SpellName(ranks[1])
				if name then
					result[#result + 1] = { id = ranks[1], name = name }
				end
				break
			end
		end
	end
	return result
end

-- The saved choice when it is still learned, otherwise the first learned supported spell, which is then saved. A new
-- character with one learned spell needs no setup, and a spell learned after login starts working without
-- choosing it again. With none learned the saved value is left as it is.
function Model.Normalize()
	if ns.isRetail then
		return
	end
	local known = Model.Known()
	if #known == 0 then
		return
	end
	local char = TweaksForeverCharDB
	for _, spell in ipairs(known) do
		if tostring(spell.id) == char[SPELL] then
			return
		end
	end
	char[SPELL] = tostring(known[1].id)
end

---@return string?
function Model.MacroText()
	local wanted = TweaksForeverCharDB[SPELL]
	if ns.isRetail and (not wanted or wanted == "") then
		return
	end
	for _, spell in ipairs(Model.Known()) do
		if tostring(spell.id) == wanted then
			return "/stopmacro [channeling]\n/cast [@cursor] " .. spell.name
		end
	end
end

-- Put the chosen spell on the secure button while the feature is on, and clear it otherwise, out of combat only:
-- writing a secure frame's attribute is refused during combat lockdown. A learn or choice made in combat waits for
-- combat to end.
function Model.Apply()
	if not button then
		return
	end
	if InCombatLockdown() then
		needsApply = true
		return
	end
	needsApply = false
	button:SetAttribute("macrotext", ns.Active(KEY) and Model.MacroText() or nil)
end

---@return boolean
function Model.IsAiming()
	return aiming == true
end

-- Put the two camera turn speeds back after the one-frame centring bounce.
local function RestoreSpeeds()
	local speeds = speedRestore
	if not speeds then
		return
	end
	speedRestore = nil
	if speeds.yaw ~= nil then
		C_CVar.SetCVar(CURSOR.yawSpeed, speeds.yaw)
	end
	if speeds.pitch ~= nil then
		C_CVar.SetCVar(CURSOR.pitchSpeed, speeds.pitch)
	end
end

-- Called on the key press, before the secure button casts on release: save the view in preset 5, move the cursor to
-- the screen centre for mouse look aiming and hide it. The button's macrotext is the truth of what will cast, so a
-- spell change made in combat that waits for combat to end, or the feature being off, does not start an aim for a
-- spell the button cannot cast.
function Model.Press()
	if aiming or not button or not button:GetAttribute("macrotext") then
		return
	end
	aiming = true
	SaveView(VIEW)
	saved = {
		centering = C_CVar.GetCVar(CURSOR.centering),
		sticky = C_CVar.GetCVar(CURSOR.sticky),
		y = C_CVar.GetCVar(CURSOR.y),
		yawSpeed = C_CVar.GetCVar(CURSOR.yawSpeed),
		pitchSpeed = C_CVar.GetCVar(CURSOR.pitchSpeed),
	}
	if not IsMouselooking() then
		saved.mouselook = true
		C_CVar.SetCVar(CURSOR.y, AIM.y)
		C_CVar.SetCVar(CURSOR.sticky, AIM.sticky)
		C_CVar.SetCVar(CURSOR.centering, AIM.centering)
		C_CVar.SetCVar(CURSOR.yawSpeed, AIM.speed)
		C_CVar.SetCVar(CURSOR.pitchSpeed, AIM.speed)
		-- The first start warps the cursor to the centre; stopping leaves it there, then a normal start hides it and
		-- keeps the centre as the cursor position the release cast uses.
		MouselookStart()
		MouselookStop()
		C_CVar.SetCVar(CURSOR.centering, saved.centering or "0")
		MouselookStart()
		speedRestore = { yaw = saved.yawSpeed, pitch = saved.pitchSpeed }
		C_Timer.After(0, RestoreSpeeds)
	end
end

-- Called after the cast has started: put the cursor and camera settings back, stop the mouse look if this press
-- began it and restore the saved view.
function Model.Release()
	if not aiming then
		return
	end
	aiming = false
	local previous = saved
	saved = nil
	if previous and previous.mouselook then
		RestoreSpeeds()
		if previous.centering ~= nil then
			C_CVar.SetCVar(CURSOR.centering, previous.centering)
		end
		if previous.sticky ~= nil then
			C_CVar.SetCVar(CURSOR.sticky, previous.sticky)
		end
		if previous.y ~= nil then
			C_CVar.SetCVar(CURSOR.y, previous.y)
		end
		if IsMouselooking() then
			MouselookStop()
		end
	end
	SetView(VIEW)
end

-- Carries Ground AoE Forever's saved settings over. They load only while that addon is installed. The account
-- switch is turned on once; each character, as it first logs in, brings its own spell and moves its key to this
-- feature's binding, so the old addon is left with no key and the player does not bind it again. Rebinding needs
-- out of combat, so a login in combat waits for it to end.
local function Migrate()
	local old = GroundAoeForeverDB
	if ns.isRetail or type(old) ~= "table" then
		return
	end
	if not ns.db.groundAoeMigrated then
		ns.db[KEY] = true
		ns.db.groundAoeMigrated = true
	end
	local char = TweaksForeverCharDB
	if char.groundAoeMigrated then
		return
	end
	if InCombatLockdown() then
		needsMigration = true
		return
	end
	needsMigration = false
	local entry = type(old.characters) == "table" and old.characters[ForeverCore.CharacterKey() or "default"]
	local spellID = type(entry) == "table" and tonumber(entry.spellID)
	if spellID and spellID > 0 then
		char[SPELL] = tostring(spellID)
	end
	local moved = false
	for _, key in ipairs({ GetBindingKey(OLD_BINDING) }) do
		SetBinding(key, NEW_BINDING)
		moved = true
	end
	if moved then
		SaveBindings(GetCurrentBindingSet())
	end
	char.groundAoeMigrated = true
end

_G["BINDING_NAME_CLICK " .. BUTTON .. ":LeftButton"] = L["Aim and cast spell"]

local function Setup()
	if ns.isRetail and InCombatLockdown() then
		return
	end
	Migrate()
	Model.Normalize()
	button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyDown", "AnyUp")
	button:SetAttribute("type", "macro")
	button:SetAttribute("useOnKeyDown", false)
	button:SetScript("PreClick", function(_, _, down)
		if down then
			ns.core.SafeCall("aim", Model.Press)
		end
	end)
	-- PostClick runs after the secure action casts on release; restore then, not before.
	button:SetScript("PostClick", function(_, _, down)
		if not down then
			ns.core.SafeCall("restore", Model.Release)
		end
	end)
	ns.OnSettingChanged(KEY, Model.Apply)
	ns.OnSettingChanged(SPELL, Model.Apply)
	Model.Apply()
end
ns.Init(Setup)

-- Retail refreshes the spell setting through WatchBook. Its value change callback applies the macro.
if not ns.isRetail then
	ns.On("SPELLS_CHANGED", function()
		if button then
			Model.Normalize()
			Model.Apply()
		end
	end)
end

ns.On("PLAYER_REGEN_ENABLED", function()
	if ns.isRetail and not button and ns.db then
		Setup()
	end
	if needsMigration then
		Migrate()
		Model.Normalize()
		needsApply = true
	end
	if needsApply then
		Model.Apply()
	end
end)

-- A loading screen while the key was held would leave the camera aimed; restore it.
ns.On("PLAYER_LEAVING_WORLD", function()
	Model.Release()
end)
