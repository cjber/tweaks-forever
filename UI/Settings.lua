---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L

-- Options → AddOns → Tweaks Forever: a short index page, then a stock subpage per category, each under a few
-- headings so no page grows tall. A feature another addon already handles, or one missing an addon it needs, is
-- greyed out, its tooltip naming that addon.
-- Every row goes in through Settings.RegisterInitializer, which inserts it from Blizzard's secure delegate.
-- Settings.CreateCheckbox/CreateDropdown and layout:AddInitializer insert from our code instead, and the
-- settings search reads every layout, so that tainted it: a restricted button in the results (Social's
-- Discord Sign In) was then blocked and blamed on us.
-- Feature files declare their category, name, tooltip and option labels in English; they are translated here, where
-- they are shown (tools/phrases.py lists them for translators).

-- Blizzard's row data, built in secure execution. CreateSecureDelegate wraps a client function so a call from our
-- code runs as the client, not as the addon: without it, what we hand Blizzard to read in its secure row build
-- carries our taint, and the gamepad navigation fields the build then writes taint the binding stack when the panel
-- closes (#433). The delegate is absent on some Forever builds (cjber/adventure-guide-forever#592); there the direct
-- call is all there is, as in ForeverCore's OpenSettings.
local delegates = setmetatable({}, { __mode = "k" })
---@param fn function
---@return function
local function Secure(fn)
	if type(CreateSecureDelegate) ~= "function" then
		return fn
	end
	local delegate = delegates[fn]
	if not delegate then
		delegate = CreateSecureDelegate(fn)
		delegates[fn] = delegate
	end
	return delegate
end

-- A feature's choices can be fixed or depend on what the character has learned.
---@param feature TFFeature
---@return [string, string][]
local function Options(feature)
	local options = feature.options
	if type(options) == "function" then
		return options()
	end
	return options --[[@as [string, string][] ]]
end

-- A row that can never carry a note gets its text, not a function. Under the gamepad interface the cursor shows a
-- row's tooltip and then, in the same call, a dropdown or slider row pushes its footer bindings, so a tooltip function
-- of ours there taints the binding stack the gamepad action bar reads before a protected call (#168). With the
-- gamepad interface on every row gets its text, read here as it registers; otherwise only a feature with a conflict
-- or a needed addon keeps a function, read as it shows; tests/sim/gamepad_settings_scenario.lua.
--
-- A on a dropdown row runs the menu generator, and so our options function and the setting's value, before the menu
-- opens; the menu then takes the gamepad focus and SmartNavigation's binding set comes off the input stack in that
-- same tainted call, so the action bar's next protected call is blocked and blamed on us (#168). With the gamepad
-- interface on, a feature with options is a slider instead, which never opens a menu; the mouse and keyboard keep the
-- dropdown.
--
-- The choice slider has no label formatter of ours. A formatter runs inside Blizzard's secure row build, and a
-- function of ours there taints the row's gamepad fields the same way (#433). The option names go in the row's
-- tooltip instead, in slider order, which the cursor shows; players still see Modern, Retail and the rest, never
-- just a number.
---@param feature TFFeature
---@param options? [string, string][]
---@return string|fun(): string?|nil
local function Tooltip(feature, options)
	local text = feature.tooltip and L[feature.tooltip]
	local gamepad = InputUtil.IsGamepadUIEnabled()
	if options then
		local labels = {}
		for _, option in ipairs(options) do
			labels[#labels + 1] = L[option[2]]
		end
		local choices = L["The choices, in order: %s."]:format(table.concat(labels, ", "))
		text = text and text .. "\n\n" .. choices or choices
	end
	local function Note()
		local conflict, missing = ns.ConflictOf(feature.key), ns.MissingOf(feature.key)
		if not conflict and not missing then
			return text
		end
		local note = RED_FONT_COLOR:WrapTextInColorCode(
			conflict and L["%s already does this, so it is off here."]:format(conflict)
				or L["Needs %s, which isn't loaded, so it is off here."]:format(missing)
		)
		return text and text .. "\n\n" .. note or note
	end
	if gamepad or #(feature.conflicts or {}) == 0 and not feature.needs then
		return Note()
	end
	return Note
end

-- A Retail spell list can shrink to one entry. Omit the rate then so MinimalSlider
-- uses its default step count instead of dividing by zero.
local function ChoiceRange(count)
	return Secure(Settings.CreateSliderOptions)(1, count, (count > 1 or not ns.isRetail) and 1 or nil)
end

-- Rebuild the registered row through the same secure delegates used at login. A visible slider
-- reads its limits only at Init. Release it first so clamping the old index cannot save a new spell.
local function RefreshSlider(initializer, feature, setting, options)
	local range = ChoiceRange(#options)
	local data = Secure(Settings.CreateSettingInitializerData)(setting, range, Tooltip(feature, options))
	Secure(initializer.Init)(initializer, initializer:GetTemplate(), data)
	if feature.parent then
		Secure(initializer.Indent)(initializer)
	end
	if SettingsPanel:IsShown() then
		local panel = SettingsPanel --[[@as SettingsPanelMixin]]
		local row = panel:GetSettingsList().ScrollBox:FindFrame(initializer)
		if row then
			Secure(initializer.Resetter)(initializer, row)
			Secure(initializer.InitFrame)(initializer, row)
		end
	end
end

-- Indent a row under a feature and grey it out while that feature is off. Not SetParentInitializer: the settings
-- search reads that link from every row, so ours tainted it and Social's Discord Sign In in the results was blocked.
-- Indent writes data.indent, which Blizzard's secure row build reads, so it runs as the client (#433).
---@param initializer any
---@param key string
local function Nest(initializer, key)
	Secure(initializer.Indent)(initializer)
	if not InputUtil.IsGamepadUIEnabled() then
		initializer:AddModifyPredicate(function()
			return ns.Active(key)
		end)
		initializer:AddEvaluateStateCVar(ns.SettingVariable(key))
	end
end

---@param category SettingsCategoryMixin
---@param feature TFFeature
local function AddSetting(category, feature)
	-- A row that is just a button: a link to one of the game's own settings pages, with no switch of ours.
	if feature.buttonOnly then
		Settings.RegisterInitializer(
			category,
			Secure(CreateSettingsButtonInitializer)(
				L[feature.name],
				L[feature.buttonText or "Open"],
				feature.button,
				Tooltip(feature),
				false
			)
		)
		return
	end
	local options, slider = feature.options and Options(feature), feature.slider
	local gamepadOptions = options and InputUtil.IsGamepadUIEnabled()
	-- A per-character choice lives in the character's saved table; the rest are account-wide.
	local store = feature.perCharacter and TweaksForeverCharDB or ns.db
	-- A watched list uses one snapshot for the labels, slider range and both directions of the ID lookup.
	local function Choices()
		if feature.watchOptions then
			return options
		end
		return Options(feature)
	end
	local function IndexOf(value)
		for index, option in ipairs(Choices()) do
			if option[1] == value then
				return index
			end
		end
	end
	local setting
	if gamepadOptions or feature.watchOptions then
		local default = gamepadOptions and (IndexOf(feature.default) or 1) or feature.default
		setting = Settings.RegisterProxySetting(
			category,
			ns.SettingVariable(feature.key),
			gamepadOptions and Settings.VarType.Number or Settings.VarType.String,
			L[feature.name],
			default,
			function()
				local value = store[feature.key]
				local index = IndexOf(value)
				return index and (gamepadOptions and index or value) or default
			end,
			function(value)
				local current = Choices()
				local index = gamepadOptions and math.floor((value or 1) + 0.5) or IndexOf(value)
				if not feature.watchOptions then
					index = math.max(1, math.min(#current, index))
				end
				local option = index and current[index]
				if option then
					store[feature.key] = option[1]
				end
			end
		)
	else
		setting = Settings.RegisterAddOnSetting(
			category,
			ns.SettingVariable(feature.key),
			feature.key,
			store,
			options and Settings.VarType.String or slider and Settings.VarType.Number or Settings.VarType.Boolean,
			L[feature.name],
			feature.default
		)
	end
	local initializer
	if gamepadOptions then
		-- The D-pad steps the same list the dropdown's arrows did. The option names are in the row's tooltip
		-- (Tooltip above): a label formatter of ours would run inside Blizzard's row build (#433).
		local range = ChoiceRange(#options)
		initializer = Secure(Settings.CreateSliderInitializer)(setting, range, Tooltip(feature, options))
	elseif options then
		initializer = Secure(Settings.CreateDropdownInitializer)(setting, function()
			local container = Settings.CreateControlTextContainer()
			for _, option in ipairs(Choices()) do
				container:Add(option[1], L[option[2]])
			end
			return container:GetData()
		end, Tooltip(feature))
	elseif slider then
		-- A number the player drags, in the stock slider style, shown in the feature's format (a percentage unless it
		-- names another). Under the gamepad interface a formatter of ours would run inside Blizzard's row build (#433),
		-- so there the client's own label shows the number; the mouse and keyboard keep the format.
		local sliderOptions = Secure(Settings.CreateSliderOptions)(slider.min, slider.max, slider.step or 1)
		if not InputUtil.IsGamepadUIEnabled() then
			Secure(sliderOptions.SetLabelFormatter)(
				sliderOptions,
				MinimalSliderWithSteppersMixin.Label.Right,
				function(value)
					return string.format(slider.format or "%d%%", math.floor(value + 0.5))
				end
			)
		end
		initializer = Secure(Settings.CreateSliderInitializer)(setting, sliderOptions, Tooltip(feature))
	else
		initializer = Secure(Settings.CreateCheckboxInitializer)(setting, nil, Tooltip(feature))
	end
	if not InputUtil.IsGamepadUIEnabled() then
		initializer:AddModifyPredicate(function()
			return not ns.ConflictOf(feature.key) and not ns.MissingOf(feature.key)
		end)
	end
	if feature.parent then
		Nest(initializer, feature.parent)
	end
	Settings.RegisterInitializer(category, initializer)
	if feature.watchOptions then
		-- A missing spell already displays the default. ApplyValue skips the setter in that case.
		ns.OnSettingChanged(feature.key, function()
			local panel = SettingsPanel --[[@as SettingsPanelMixin]]
			if panel:CheckIsSettingDefaults() then
				store[feature.key] = feature.default
			end
		end)
		feature.watchOptions(function()
			options = Options(feature)
			if gamepadOptions then
				RefreshSlider(initializer, feature, setting, options)
			end
			Settings.NotifyUpdate(ns.SettingVariable(feature.key))
		end)
	end
	-- A button opening a panel the feature needs, indented under it and greyed while it is off.
	if feature.button then
		local button = Secure(CreateSettingsButtonInitializer)(
			L[feature.buttonName],
			L[feature.buttonText or "Open"],
			feature.button,
			nil,
			false
		)
		Nest(button, feature.key)
		Settings.RegisterInitializer(category, button)
	end
end

-- The pages and the headings on each, in the order players see them, most used first. A feature names its page
-- (`category`) and heading (`section`) in English; a missing pair fails the settings spec.
local LAYOUT = {
	{ "Automation", { "Dialogue and loot", "Groups and duels", "Summons and deaths", "Fishing" } },
	{ "Bags and vendors", { "Vendors", "Bags", "Gear groups" } },
	{ "Quests and maps", { "Quests", "Quest markers", "World map" } },
	{
		"Interface",
		{ "Tooltips and nameplates", "Bars and alerts", "Spells and training", "Group Finder", "Small things" },
	},
	{ "Chat", { "Names and links", "Messages", "Whispers" } },
}

ns.Init(function()
	local category = Settings.RegisterVerticalLayoutCategory("Tweaks Forever")
	local byPage = {}
	for _, feature in ipairs(ns.features) do
		byPage[feature.category] = byPage[feature.category] or {}
		byPage[feature.category][feature.section] = byPage[feature.category][feature.section] or {}
		table.insert(byPage[feature.category][feature.section], feature)
	end
	for _, page in ipairs(LAYOUT) do
		local sections = byPage[page[1]]
		if sections then
			local subcategory = Settings.RegisterVerticalLayoutSubcategory(category, L[page[1]])
			for _, section in ipairs(page[2]) do
				local features = sections[section]
				if features then
					-- A heading is ForeverCore's, registered through the same secure delegate as the rows.
					ForeverCore.SettingsSections.Register(
						subcategory,
						ns.isRetail and section == "Spells and training" and L["Spells"] or L[section]
					)
					for _, feature in ipairs(features) do
						AddSetting(subcategory, feature)
					end
				end
			end
			-- The index is buttons that open each subpage; search finds the settings themselves instead. Pages open
			-- through the shared secure opener: Settings.OpenToCategory is Blizzard's own Lua around a restricted
			-- client call, which the client refuses when addon code makes it (cjber/forever-core#333).
			Settings.RegisterInitializer(
				category,
				Secure(CreateSettingsButtonInitializer)(L[page[1]], L["Open"], function()
					ForeverCore.OpenSettingsPanel(subcategory:GetID())
				end, nil, false)
			)
		end
	end
	Settings.RegisterAddOnCategory(category)
	-- Another addon's settings may have changed since login. Not with the gamepad UI on (#168): its navigation
	-- pushes and pops input bindings as this panel and its rows show and hide, and a blocked
	-- SetPreferredGamepadInteractTarget has been reported after backing out of the AddOns settings. Skipping the
	-- conflict check, and everything hooked on it, keeps most of our code out of that path; conflicts are still read
	-- at login and as addons load. The rows' own tooltips and predicates still run, as every addon's do.
	SettingsPanel:HookScript("OnShow", function()
		if not InputUtil.IsGamepadUIEnabled() then
			ns.RefreshConflicts()
		end
	end)

	local function Open()
		ForeverCore.OpenSettingsPanel(category:GetID())
	end
	SLASH_TWEAKSFOREVER1 = "/tweaks"
	SLASH_TWEAKSFOREVER2 = "/tweaksforever"
	-- `/tweaks report` shows the report to copy into a bug report, `/tweaks dungeon` the At the Dungeon list (the
	-- settings while it is off); anything else opens the settings.
	local function Slash(message)
		local command = strtrim(message or ""):lower()
		if ns.core.Report.Command(command) then
			return
		elseif command == "dungeon" then
			if not ns.AtTheDungeonPanel.Show() then
				Open()
			end
		elseif command == "help" then
			ns.Print(L["/tweaks dungeon - show who is at the dungeon from your last Group Finder search"])
			ns.Print(L["/tweaks report - show a report to copy into a bug report"])
			ns.Print(L["/tweaks issue - report a bug or request a feature with a ready-made GitHub issue link"])
		else
			Open()
		end
	end
	SlashCmdList.TWEAKSFOREVER = function(message)
		ns.core.SafeCall("slash command", Slash, message)
	end
	-- The minimap's addon compartment calls this by name (## AddonCompartmentFunc).
	TweaksForever_OnAddonCompartmentClick = Open
end)
