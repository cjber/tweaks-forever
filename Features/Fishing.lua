---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L

-- Fishing addons that already cast on a double-click and manage lures and sound.
local FISHING_ADDONS = { { addon = "FishingBuddy" }, { addon = "FishingAce" } }

ns.Feature({
	key = "easyCast",
	category = "Automation",
	section = "Fishing",
	name = "Double right-click to fish",
	tooltip = "With a fishing pole equipped, double right-click anywhere in the world to cast Fishing. "
		.. "Does nothing in combat or while mounted.",
	retailTooltip = "With a rod in your Fishing tool slot, double right-click in the world to cast Fishing. "
		.. "Does nothing in combat or while mounted.",
	default = not ns.isRetail,
	conflicts = FISHING_ADDONS,
})

ns.Feature({
	key = "applyLure",
	foreverOnly = true,
	category = "Automation",
	section = "Fishing",
	name = "Put on a lure first",
	tooltip = "When your pole has no lure, the double-click puts on the best lure in your bags that your "
		.. "fishing skill allows. Double right-click again to cast.",
	default = true,
	parent = "easyCast",
	conflicts = FISHING_ADDONS,
})

ns.Feature({
	key = "lureWarning",
	foreverOnly = true,
	category = "Automation",
	section = "Fishing",
	name = "Warn about a missing lure",
	tooltip = "A message at the top of the screen when you log in or equip a fishing pole without a lure, and each "
		.. "time you cast without one.",
	default = true,
	conflicts = FISHING_ADDONS,
})

ns.Feature({
	key = "fishingSounds",
	category = "Automation",
	section = "Fishing",
	name = "Louder fishing splashes",
	tooltip = "While a fishing pole is equipped, sound effects play at full volume and music and ambience "
		.. "are silenced, so the bobber's splash is easy to hear. Your volumes come back when you unequip it.",
	retailTooltip = "While you channel Fishing, sound effects play at full volume and music and ambience are muted. "
		.. "Your volumes return when the cast ends.",
	default = false,
	conflicts = FISHING_ADDONS,
})

local FISHING_SPELL = 7620
local DOUBLE_CLICK = 0.4
local MIN_DOUBLE_CLICK = 0.05

-- Classic lures, best first, with the fishing skill each needs (ItemSparse RequiredSkillRank).
local LURES = ns.isRetail and {}
	or {
		{ item = 6533, skill = 100 }, -- Aquadynamic Fish Attractor, +100
		{ item = 6532, skill = 100 }, -- Bright Baubles, +75
		{ item = 7307, skill = 100 }, -- Flesh Eating Worm, +75
		{ item = 6530, skill = 50 }, -- Nightcrawlers, +50
		{ item = 6811, skill = 50 }, -- Aquadynamic Fish Lens, +50
		{ item = 6529, skill = 0 }, -- Shiny Bauble, +25
	}

local SOUNDS = { Sound_SFXVolume = "1", Sound_MusicVolume = "0", Sound_AmbienceVolume = "0" }

---@class TFFishing
local Model = {}
ns.Fishing = Model

---@param last number?
---@param now number
---@return boolean
function Model.IsDoubleClick(last, now)
	return last ~= nil and now - last < DOUBLE_CLICK and now - last > MIN_DOUBLE_CLICK
end

-- The best lure carried that this fishing skill can use, or nil. count(item) is how many are in the bags.
---@param count fun(item: integer): number
---@param skill number
---@return integer?
function Model.BestLure(count, skill)
	for _, lure in ipairs(LURES) do
		if skill >= lure.skill and count(lure.item) > 0 then
			return lure.item
		end
	end
end

---@param item integer
---@return boolean
function Model.IsPole(item)
	local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(item)
	return classID == Enum.ItemClass.Weapon and subclassID == Enum.ItemWeaponSubclass.Fishingpole
end

-- Blizzard_ProfessionsBook lists fishing fourth. Match the active spell in that profession's
-- book so a missing skill or a different ability in the same book never captures the click.
local function FishingName()
	if not ns.isRetail then
		return C_Spell.GetSpellName(FISHING_SPELL)
	end
	local index = select(4, GetProfessions())
	if not index then
		return
	end
	local name, _, _, _, count, offset = GetProfessionInfo(index)
	if not (name and count and offset) then
		return
	end
	for i = 1, count do
		local spell = C_SpellBook.GetSpellBookItemInfo(offset + i, Enum.SpellBookSpellBank.Player)
		if spell and not spell.isPassive and spell.name == name then
			return name
		end
	end
end

local function HasPole()
	if ns.isRetail then
		local slot = C_PaperDollInfo.GetInventorySlotInfo("FishingToolSlot")
		return slot and ns.Readable(GetInventoryItemID("player", slot)) ~= nil
	end
	local item = GetInventoryItemID("player", INVSLOT_MAINHAND)
	return item ~= nil and Model.IsPole(item)
end

local function HasLure()
	return C_PaperDollInfo.GetTemporaryEnchantmentInfo(INVSLOT_MAINHAND) ~= nil
end

local function FishingSkill()
	-- Camelot's order: two primary professions, first aid, fishing, cooking.
	local fishing = select(4, GetProfessions())
	return fishing and select(3, GetProfessionInfo(fishing)) or 0
end

local function WarnNoLure()
	if ns.Active("lureWarning") and HasPole() and not HasLure() then
		UIErrorsFrame:AddMessage(L["Your fishing pole has no lure."], YELLOW_FONT_COLOR:GetRGB()) -- multi-value: r, g, b
	end
end

local function RestoreSounds()
	if ns.db.savedSounds then
		for cvar, value in pairs(ns.db.savedSounds) do
			SetCVar(cvar, value)
		end
		ns.db.savedSounds = nil
	end
end

-- A Retail tool stays equipped between casts. Hold the fishing mix only for the channel.
-- SavedVariables let the next login recover the original volumes after a crash.
local channeling = false
local function UpdateSounds()
	if not ns.Active("fishingSounds") or not (channeling or not ns.isRetail and HasPole()) then
		RestoreSounds()
	elseif not ns.db.savedSounds then
		ns.db.savedSounds = {}
		for cvar, value in pairs(SOUNDS) do
			ns.db.savedSounds[cvar] = GetCVar(cvar)
			SetCVar(cvar, value)
		end
	end
end

local function WatchFishing()
	-- Even a channel stop whose payload is secret must restore the volumes. Register for
	-- the player only and consume the spell ID only on a readable start.
	local channels = CreateFrame("Frame")
	channels:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
	if ns.isRetail then
		local function EndCast()
			channeling = false
			RestoreSounds()
		end
		channels:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
		channels:SetScript("OnEvent", function(_, event, _, _, spellID)
			if event == "UNIT_SPELLCAST_CHANNEL_STOP" then
				EndCast()
				return
			end
			local id = ns.Readable(spellID)
			local name = id and ns.Readable(C_Spell.GetSpellName(id))
			channeling = name ~= nil and name == FishingName()
			UpdateSounds()
		end)
		ns.On("PLAYER_LEAVING_WORLD", EndCast)
		return
	end
	channels:SetScript("OnEvent", function(_, _, _, _, spellID)
		if canaccessvalue(spellID) and C_Spell.GetSpellName(spellID) == FishingName() then
			WarnNoLure()
		end
	end)
	ns.On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
		if isLogin or isReload then
			WarnNoLure()
		end
	end)
	ns.On("PLAYER_EQUIPMENT_CHANGED", function(slot)
		if slot == INVSLOT_MAINHAND then
			WarnNoLure()
			UpdateSounds()
		end
	end)
end

ns.Init(function()
	-- A right-click on the world normally turns the camera, so for one press BUTTON2 is bound to this button.
	-- Forever has no secure snippets (loadstring_untainted is nil), so PostClick clears the binding instead.
	-- It acts on release: the press already belongs to the binding, and the release is when the click lands.
	local button = CreateFrame("Button", "TweaksForeverFishingButton", UIParent, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyDown", "AnyUp")
	button:SetAttribute("useOnKeyDown", false)
	button:SetScript("PostClick", function(self, _, down)
		if not down and not InCombatLockdown() then
			ClearOverrideBindings(self)
		end
	end)

	local lastClick
	ns.On("GLOBAL_MOUSE_DOWN", function(mouseButton)
		if mouseButton ~= "RightButton" then
			return
		end
		if
			not ns.Active("easyCast")
			or InCombatLockdown()
			or IsMounted()
			-- Over open world the list may be empty rather than WorldFrame; a UI frame keeps its own click.
			or (GetMouseFoci()[1] or WorldFrame) ~= WorldFrame
		then
			lastClick = nil
			return
		end
		local now = GetTime()
		local double = Model.IsDoubleClick(lastClick, now)
		lastClick = not double and now or nil
		if not double or not HasPole() then
			return
		end
		local fishing = FishingName()
		if not fishing then
			return
		end
		local lure = not ns.isRetail
			and ns.Active("applyLure")
			and not HasLure()
			and Model.BestLure(C_Item.GetItemCount, FishingSkill())
		button:SetAttribute("type", lure and "item" or "spell")
		if not ns.isRetail then
			-- An item that targets an item (a lure) goes on target-slot once used.
			button:SetAttribute("item", lure and "item:" .. lure)
			button:SetAttribute("target-slot", lure and INVSLOT_MAINHAND)
		end
		button:SetAttribute("spell", fishing)
		-- The press started camera turning; without the release it would never stop.
		if IsMouselooking() then
			MouselookStop()
		end
		SetOverrideBindingClick(button, true, "BUTTON2", button:GetName())
	end)

	WatchFishing()
	-- Combat started between the press and the release, so PostClick could not clear the binding.
	ns.On("PLAYER_REGEN_ENABLED", function()
		ClearOverrideBindings(button)
	end)
	-- SavedVariables are written after this, so the restored volumes stay restored if the game closes.
	ns.On("PLAYER_LOGOUT", RestoreSounds)
	ns.OnSettingChanged("fishingSounds", UpdateSounds)
	UpdateSounds()
end)
