---@type string, TFNamespace
local addonName, ns = ...

if ns.broken then
	return
end

if ns.L then
	ns.ReportTitle = ns.L["Tweaks Forever report"]
end

-- The shared services, registered once: the report window's title, this addon's own report lines, and later the
-- journal and log that live in TweaksForeverDB. Core/Report.lua defines the lines after this file loads, so they are
-- read when the window opens.
ns.core = ForeverCore.Register(addonName, {
	title = ns.ReportTitle,
	lines = function()
		return ns.ReportLines()
	end,
})

-- Hands the generated player credits to the shared Thanks page (WFA-31). An older core has no Credits module, and the
-- addon loads as before.
if ns.Credits and type(ForeverCore.Credits) == "table" then
	ns.core.SafeCall("credits", ForeverCore.Credits.Register, "Tweaks Forever", ns.Credits)
end

-- Features, in declaration order, and by key. Each is { key, category, name, tooltip, default, conflicts }, plus
-- `options` ({ { value, label } }) for a choice rather than an on/off switch, `parent` (a key) to indent it
-- under that feature and grey it out while the parent is off, and `needs` ({ title, check }) for another addon it
-- can't work without: off and greyed out while `check` finds it missing.
ns.features = {}
---@type table<string, TFFeature>
local byKey = {}
-- [key] = title of the addon already doing that feature's job, once addons have loaded.
---@type table<string, string>
local conflicted = {}
-- [key] = title of the addon a feature needs and can't find, once addons have loaded.
---@type table<string, string>
local missing = {}
-- [CVar name] = true for each of the game's own settings a feature's conflict watches.
---@type table<string, boolean>
local watchedCVars = {}
local pending, ready = {}, false

-- Chat is for replies to the player's own commands and receipts of what was done for them (a repair, a sale).
---@param message string
function ns.Print(message)
	print("|cffffd200Tweaks Forever:|r " .. message)
end

---@type RaidWarningFrame?
local alertFrame

-- Something the player should see now (a rare, a pull): a banner just below the game's raid warnings, where it is seen
-- during play, never a chat line lost among other addons' output (#627). The frame is ours because a message of ours on
-- RaidWarningFrame taints it, and boss emotes with secret text then error in our name (#816). The banner holds four
-- messages and drops the oldest for a fifth, so a caller with several at once joins them into one.
---@param message string
function ns.Alert(message)
	if not alertFrame then
		alertFrame = CreateFrame("Frame", nil, UIParent, "RaidWarningFrameTemplate") --[[@as RaidWarningFrame]]
		alertFrame:SetFrameStrata("HIGH")
		-- The template's OnLoad registers the game's raid warning and boss emote events; our banner shows only ours.
		alertFrame:UnregisterAllEvents()
		alertFrame:SetPoint("TOP", RaidWarningFrame, "BOTTOM")
	end
	alertFrame:AddMessage(message, ChatTypeInfo.RAID_WARNING)
end

-- Widens a button to its label, never below `width`: a translated label can run past the width chosen for the
-- English, and UIPanelButtonTemplate neither shrinks nor wraps its text. Call it after each SetText.
---@param button Button
---@param width number
function ns.FitButton(button, width)
	button:SetWidth(math.max(width, math.ceil(button:GetTextWidth()) + 24))
end

-- The bag frames, read straight from the container. ContainerFrameUtil_EnumerateContainerFrames builds Blizzard's
-- cached list on its first call, so calling it first from here left that list tainted and the bank blocked.
---@return fun(): ContainerFrameTemplate|ContainerFrameCombinedBags?
function ns.ContainerFrames()
	local frames, index = ContainerFrameContainer.ContainerFrames, -1
	return function()
		index = index + 1
		if index == 0 then
			return ContainerFrameCombinedBags
		end
		return frames[index]
	end
end

-- A bag frame's slot count, never through GetBagSize: that caches self.size on first call, and caching it from
-- here would leave Blizzard's bag code reading a value this addon wrote.
---@param container ContainerFrameTemplate|ContainerFrameCombinedBags
---@return integer
function ns.BagSize(container)
	return container.size or C_Container.GetContainerNumSlots(container:GetID())
end

-- A bag frame's item buttons that hold a slot, as EnumerateValidItems but read-only.
---@param container ContainerFrameTemplate|ContainerFrameCombinedBags
---@return fun(): integer?, ContainerFrameItemButtonTemplate?
function ns.BagItems(container)
	local size, index = container.size or 0, 0
	return function()
		index = index + 1
		if index <= size then
			return index, container.Items[index]
		end
	end
end

-- Every item button in an open bag. A button of a bag frame not in use can still report IsShown with no slot.
---@param fn fun(button: ContainerFrameItemButtonTemplate)
function ns.ForEachBagButton(fn)
	for container in ns.ContainerFrames() do
		if container:IsShown() then
			for _, button in ns.BagItems(container) do
				fn(button)
			end
		end
	end
end

-- Run fn(tooltip, ...) as GameTooltip fills from a C_TooltipInfo getter (GetBagItem for SetBagItem, and so on),
-- with the arguments it was called with. Never hooksecurefunc(GameTooltip, "SetBagItem"): Blizzard's own calls
-- to a tooltip method an addon has hooked then fail with "attempt to call a nil value".
---@param dataType Enum.TooltipDataType
---@param getters table<string, true>
---@param fn fun(tooltip: GameTooltip, getter: string, ...: any)
function ns.OnTooltip(dataType, getters, fn)
	TooltipDataProcessor.AddTooltipPostCall(dataType, function(tooltip)
		if tooltip ~= GameTooltip or not ns.Usable(tooltip) then
			return
		end
		local info = tooltip:GetProcessingTooltipInfo()
		if ns.isRetail and (not ns.Readable(info) or not ns.ReadableArgs(info.getterName, info.getterArgs)) then
			return
		end
		local args = info and info.getterArgs
		if
			ns.isRetail
			and args
			and (not ns.ReadableArgs(args.n) or not ns.ReadableArgs(unpack(args, 1, args.n or #args)))
		then
			return
		end
		if info and getters[info.getterName] then
			ns.core.SafeCall(
				"tooltip",
				fn,
				GameTooltip,
				info.getterName,
				unpack(args or {}, 1, args and args.n or 0) -- multi-value: the getter's arguments
			)
		end
	end)
end

-- Declare a feature. A conflict is { addon = folder name, title = shown name, when = optional check of that
-- addon's own setting }; with no `when`, the addon being loaded is the conflict. { polestar = setting path } is
-- Polestar's own setting, on (ns.PolestarOn) while Polestar is loaded; `addon` can name another of its addons that
-- must be loaded too. { openmap = option } is one of OpenMap's world map options, on (ns.OpenMapOn) while OpenMap
-- is loaded. { naowh = switch } is one of Naowh Forever's QoL switches, on (ns.NaowhOn) while its QoL module is
-- loaded. { cvar = { names } } is one of the game's own settings, a conflict while any of its CVars is on; `title`
-- names it (an L[...] phrase, as it is shown to the player).
---@param feature TFFeature
function ns.Feature(feature)
	if ns.isRetail then
		if feature.foreverOnly then
			return
		end
		feature.tooltip = feature.retailTooltip or feature.tooltip
	end
	assert(not byKey[feature.key], "duplicate feature " .. feature.key)
	feature.conflicts = feature.conflicts or {}
	for _, conflict in ipairs(feature.conflicts) do
		if conflict.cvar then
			assert(conflict.title, "a cvar conflict needs a title")
			for _, name in ipairs(conflict.cvar) do
				watchedCVars[name] = true
			end
		elseif conflict.polestar then
			conflict.addon, conflict.title = conflict.addon or "Polestar", "Polestar"
		elseif conflict.openmap then
			-- Its TOC title is colour-coded, so name it plainly.
			conflict.addon, conflict.title = conflict.addon or "OpenMap", "OpenMap"
		elseif conflict.naowh then
			conflict.addon, conflict.title = "NaowhForever_QoL", "Naowh Forever"
		end
	end
	ns.features[#ns.features + 1] = feature
	byKey[feature.key] = feature
end

-- Whether Polestar is loaded with one of its settings on, read through its own Polestar.Get. Its settings are
-- true/false, or a choice where "off" is off. Anything unreadable counts as off.
---@param path string
---@return boolean
function ns.PolestarOn(path)
	if not (C_AddOns.IsAddOnLoaded("Polestar") and Polestar and Polestar.Get) then
		return false
	end
	local ok, value = pcall(Polestar.Get, path)
	return ok and value ~= nil and value ~= false and value ~= "off"
end

-- Whether OpenMap is loaded and its world map runs with one of its options on. It keeps them in
-- OpenMapDB.worldmap, filled from its defaults as it loads: a missing table or option is its default, and every
-- option it shares with a feature here starts on. Its options are true/false, or a choice where "hide" is off
-- (unexplored areas hidden, as the game's own map does). Whether the world map runs is its module's own flag once
-- it has started (false when it failed to start; switching it in OpenMap's options takes a reload there too), and
-- its saved setting before then.
---@param option string
---@return boolean
function ns.OpenMapOn(option)
	if not C_AddOns.IsAddOnLoaded("OpenMap") then
		return false
	end
	local db = type(OpenMapDB) == "table" and OpenMapDB.worldmap
	db = type(db) == "table" and db or {}
	local modules = type(OpenMap) == "table" and OpenMap.modules
	local worldmap = type(modules) == "table" and modules.worldmap
	local running = db.enabled ~= false
	if type(worldmap) == "table" and type(worldmap.enabled) == "boolean" then
		running = worldmap.enabled
	end
	local value = db[option]
	return running == true and value ~= false and value ~= "hide"
end

-- Whether Naowh Forever's QoL module is loaded with one of its switches on, read through its own settings store,
-- which follows the character's profile and fills in its defaults. Anything unreadable counts as off.
---@param switch string
---@return boolean
function ns.NaowhOn(switch)
	if not C_AddOns.IsAddOnLoaded("NaowhForever_QoL") then
		return false
	end
	local settings = NaowhForever and NaowhForever.QoLSettings
	if not (settings and settings.Get) then
		return false
	end
	local ok, on = pcall(function()
		return settings.Get("enabled") and settings.Get(switch)
	end)
	return ok and not not on
end

---@param conflict TFConflict
---@return boolean?
local function Applies(conflict)
	if conflict.polestar then
		return ns.PolestarOn(conflict.polestar)
	elseif conflict.openmap then
		return ns.OpenMapOn(conflict.openmap)
	elseif conflict.naowh then
		return ns.NaowhOn(conflict.naowh)
	elseif conflict.cvar then
		for _, name in ipairs(conflict.cvar) do
			if C_CVar.GetCVarBool(name) then
				return true
			end
		end
		return false
	end
	return not conflict.when or conflict.when()
end

---@param feature TFFeature
---@return string?
local function FindConflict(feature)
	for _, conflict in ipairs(feature.conflicts) do
		local addon = conflict.addon
		if (not addon or C_AddOns.IsAddOnLoaded(addon)) and Applies(conflict) then
			return conflict.title or (addon and C_AddOns.GetAddOnMetadata(addon, "Title")) or addon
		end
	end
end

-- Re-read other addons' settings; they may have changed theirs since login.
function ns.RefreshConflicts()
	for _, feature in ipairs(ns.features) do
		local ok, title = pcall(FindConflict, feature)
		conflicted[feature.key] = ok and title or nil
		local needs = feature.needs
		local found, present = true, true
		if needs then
			found, present = pcall(needs.check)
		end
		missing[feature.key] = not (found and present) and needs and needs.title or nil
	end
end

-- The addon a feature needs and can't find, if any.
---@param key string
---@return string?
function ns.MissingOf(key)
	return missing[key]
end

---@param key string
---@return string?
function ns.ConflictOf(key)
	return conflicted[key]
end

-- Switched on, not already handled by another addon and not missing one it needs. Checked when the feature acts,
-- so toggles apply at once. Off until PLAYER_LOGIN has read the saved settings: some events (map markers,
-- nameplates) reach a feature while the world loads, before then (#202).
---@param key string
---@return boolean
function ns.Active(key)
	assert(byKey[key], "unknown feature " .. key)
	return ns.db ~= nil and not not ns.db[key] and not conflicted[key] and not missing[key]
end

-- The Settings variable a feature's setting is registered under.
---@param key string
---@return string
function ns.SettingVariable(key)
	assert(byKey[key], "unknown feature " .. key)
	return "TweaksForever_" .. key
end

-- Run fn whenever the player changes a feature's setting.
---@param key string
---@param fn function
function ns.OnSettingChanged(key, fn)
	Settings.SetOnValueChangedCallback(ns.SettingVariable(key), function(...)
		ns.core.SafeCall("setting " .. key, fn, ...)
	end)
end

local handlers = {}
local events = CreateFrame("Frame")
-- Each handler runs through ns.core.SafeCall: one that fails is kept for /tweaks report, reaches the game's error
-- handler, and doesn't stop the rest.
events:SetScript("OnEvent", function(_, event, ...)
	if ns.isRetail and not ns.ReadableArgs(...) then
		return
	end
	for _, fn in ipairs(handlers[event]) do
		ns.core.SafeCall(event, fn, ...)
	end
end)

---@param event WowEvent
---@param fn function
function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		events:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end

-- Run fn for a unit event about `unit` only. RegisterUnitEvent has the client filter the units, so an event that
-- fires for every party, raid and nameplate unit wakes the addon only for the one it reads (#637). Each call owns
-- its frame: a second RegisterUnitEvent for the same event on one frame replaces the first's units.
---@param event WowEvent
---@param unit string
---@param fn function
function ns.OnUnit(event, unit, fn)
	local frame = CreateFrame("Frame")
	frame:SetScript("OnEvent", function(_, _, ...)
		if ns.isRetail and not ns.ReadableArgs(...) then
			return
		end
		ns.core.SafeCall(event, fn, ...)
	end)
	frame:RegisterUnitEvent(event, unit)
end

-- A feature that yields to one of the game's own settings follows that setting as the player changes it.
ns.On("CVAR_UPDATE", function(name)
	if ready and watchedCVars[name] then
		ns.RefreshConflicts()
	end
end)

-- Blizzard's rule for a modified click (ContainerFrameItemButtonMixin:OnClick): with the auto-loot toggle held, a
-- button other than the left one on a lootable item is an ordinary click.
---@param button ContainerFrameItemButtonTemplate
---@param mouseButton string
---@return boolean
local function IsModifiedBagClick(button, mouseButton)
	if not IsModifiedClick() then
		return false
	end
	if mouseButton ~= "LeftButton" and IsModifiedClick("AUTOLOOTTOGGLE") then
		local info = C_Container.GetContainerItemInfo(button:GetBagID(), button:GetID())
		if ns.isRetail then
			return ns.Readable(info) ~= nil and ns.Readable(info.hasLoot) == false
		end
		return not (info and info.hasLoot)
	end
	return true
end

-- Hook every bag slot button once, as its bag opens. `update` runs as a bag opens (callers
-- also refresh on BAG_UPDATE_DELAYED); `click` runs after a modified click. Script hooks only: hooksecurefunc on a
-- button's methods, or on ContainerFrameItemButtonMixin, writes into Blizzard's tables and taints its bag code.
---@param update fun(button: ContainerFrameItemButtonTemplate)
---@param click fun(button: ContainerFrameItemButtonTemplate, mouseButton: string)
function ns.HookBagButtons(update, click)
	local hooked = {}
	-- A bag reports its size before its buttons exist, so a slot can have no button yet.
	local function Hook(button)
		if not button or hooked[button] then
			return
		end
		hooked[button] = true
		button:HookScript("OnClick", function(self, mouseButton)
			if IsModifiedBagClick(self, mouseButton) then
				ns.core.SafeCall("bag click", click, self, mouseButton)
			end
		end)
	end
	hooksecurefunc("ContainerFrame_GenerateFrame", function(container)
		for _, button in ns.BagItems(container) do
			Hook(button)
			ns.core.SafeCall("bag update", update, button)
		end
	end)
	for container in ns.ContainerFrames() do
		for _, button in ns.BagItems(container) do
			Hook(button)
		end
	end
end

-- Whether the modified click held now is bound to one of the game's bag actions, which may have been remapped.
function ns.IsBagActionClick()
	for _, action in ipairs({ "EXPANDITEM", "CHATLINK", "DRESSUP", "SPLITSTACK", "AUTOLOOTTOGGLE" }) do
		if IsModifiedClick(action) then
			return true
		end
	end
	return false
end

-- Run once every addon has loaded (their saved variables are readable, so conflicts are known).
---@param fn fun()
function ns.Init(fn)
	if ready then
		ns.core.SafeCall("startup", fn)
	else
		pending[#pending + 1] = fn
	end
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
-- A load-on-demand addon (Polestar's quest database) can become a conflict after login.
ns.On("ADDON_LOADED", function()
	if ready then
		ns.RefreshConflicts()
	end
end)
login:SetScript("OnEvent", function()
	local db = TweaksForeverDB or {}
	db.junk = db.junk or {}
	-- Settings retired with what they belonged to: the entrance pins' switch, the old companion hints and the Forever
	-- addons page's hint setting and dismissed hints, which ForeverCore no longer has, and the quest
	-- icon on nameplates the game draws itself.
	db.companionHints = nil
	db.suggestFamily = nil
	db.familyDismissed = nil
	db.dungeonEntrances = nil
	db.questPlates = nil
	-- Every profile saves each feature's default here, so a later change of default reaches only new profiles. A
	-- feature whose default changed names the old one as `formerDefault`: once per profile, a value still equal to it
	-- gives way to the new default, and from then on the saved value is the player's.
	db.revisedDefaults = db.revisedDefaults or {}
	for _, feature in ipairs(ns.features) do
		if feature.formerDefault ~= nil and not db.revisedDefaults[feature.key] then
			if db[feature.key] == feature.formerDefault then
				db[feature.key] = nil
			end
			db.revisedDefaults[feature.key] = true
		end
		if db[feature.key] == nil and not feature.perCharacter then
			db[feature.key] = feature.default
		end
	end
	TweaksForeverDB, ns.db = db, db
	-- Attached once the saved variables and their defaults are in: what SafeCall recorded before this line arrives
	-- with it, and a /reload keeps it. The journal and the log ring are ForeverCore's, under `errors` and `log` in
	-- this same table, which Attach makes when they are missing and merges into when an older save has them.
	ns.core.Attach(db)
	TweaksForeverCharDB = TweaksForeverCharDB or {}
	for _, feature in ipairs(ns.features) do
		if feature.perCharacter and TweaksForeverCharDB[feature.key] == nil then
			TweaksForeverCharDB[feature.key] = feature.default
		end
	end
	-- Protected: the conflict check reads other addons' state, and an error there must not keep the settings page and
	-- /tweaks (started below) from loading.
	ns.core.SafeCall("startup", ns.RefreshConflicts)
	-- Polestar applies its settings at once, so its matching features here follow them at once too.
	if Polestar and type(Polestar.On) == "function" and C_AddOns.IsAddOnLoaded("Polestar") then
		pcall(Polestar.On, "SETTING_CHANGED", function()
			ns.RefreshConflicts()
		end)
	end
	-- Naowh's switches apply at once as well.
	---@type TFNaowhSettings?
	local naowh = NaowhForever and NaowhForever.QoLSettings
	if naowh then
		pcall(naowh.OnChange, function()
			ns.RefreshConflicts()
		end)
	end
	ready = true
	for _, fn in ipairs(pending) do
		ns.core.SafeCall("startup", fn)
	end
	pending = nil
end)
