-- Settings rows must reach their layouts only through Settings.RegisterInitializer, which inserts them from
-- Blizzard's secure attribute delegate. A row inserted from addon code (layout:AddInitializer, or
-- Settings.CreateCheckbox/CreateDropdown, which insert from the caller) taints the settings search, and a
-- restricted button in its results (Social's Discord Sign In) is then blocked and blamed on this addon. The
-- search also reads each row's parent link, so SetParentInitializer from addon code taints it the same way.
local registered = {}
-- [key] = the addon a feature needs and can't find.
local missing = {}
local panelScripts, refreshes, gamepad = {}, 0, false

local function Layout()
	return {
		AddInitializer = function()
			error("addon code inserted a row into a settings layout; use Settings.RegisterInitializer")
		end,
	}
end

local function Initializer(kind, setting)
	return {
		kind = kind,
		setting = setting,
		modify = {},
		AddModifyPredicate = function(self, predicate)
			table.insert(self.modify, predicate)
		end,
		Indent = function(self)
			self.indented = true
		end,
		AddEvaluateStateCVar = function(self, variable)
			self.evaluate = variable
		end,
		SetParentInitializer = function()
			error("addon code linked a row to its parent; the settings search reads that link")
		end,
	}
end

local function Category(name)
	return {
		name = name,
		GetID = function()
			return name
		end,
	}, Layout()
end
local opened
-- Calls to the client's own restricted settings opener.
local opens = 0
-- [function] = how many secure delegates the settings built around it. Blizzard data the secure row build reads is
-- written through one, never by our code directly (#433).
local delegated = {}

local env = setmetatable({
	Settings = {
		VarType = { Boolean = "boolean", String = "string", Number = "number" },
		RegisterVerticalLayoutCategory = function(name)
			return Category(name)
		end,
		RegisterVerticalLayoutSubcategory = function(_, name)
			return Category(name)
		end,
		RegisterAddOnSetting = function(category, variable, key, _, varType, name)
			return { category = category, variable = variable, key = key, varType = varType, name = name }
		end,
		RegisterProxySetting = function(category, variable, varType, name, defaultValue, getValue, setValue)
			return {
				category = category,
				variable = variable,
				varType = varType,
				name = name,
				defaultValue = defaultValue,
				getValue = getValue,
				setValue = setValue,
				proxy = true,
			}
		end,
		CreateCheckboxInitializer = function(setting, _, tooltip)
			assert(setting.varType == "boolean")
			local initializer = Initializer("checkbox", setting)
			initializer.tooltip = tooltip
			return initializer
		end,
		CreateDropdownInitializer = function(setting, options, tooltip)
			assert(setting.varType == "string" and options)
			local initializer = Initializer("dropdown", setting)
			initializer.tooltip = tooltip
			return initializer
		end,
		CreateSliderOptions = function(minValue, maxValue, step)
			local options = { min = minValue, max = maxValue, step = step }
			function options:SetLabelFormatter(_, formatter)
				self.formatter = formatter
				self.formatterSet = true
			end
			return options
		end,
		CreateSliderInitializer = function(setting, options, tooltip)
			assert(setting.varType == "number" and options)
			local initializer = Initializer("slider", setting)
			initializer.options = options
			initializer.tooltip = tooltip
			return initializer
		end,
		RegisterInitializer = function(category, initializer)
			registered[#registered + 1] = { category = category, initializer = initializer }
		end,
		RegisterAddOnCategory = function() end,
		-- The restricted route: the client refuses this call from addon code and blames the addon, so reaching it
		-- fails the spec (cjber/forever-core#333).
		OpenToCategory = function()
			error("the settings opened through Settings.OpenToCategory, which the client refuses from addon code")
		end,
	},
	-- The client's own restricted settings function, which ForeverCore's opener calls through its secure delegate.
	C_SettingsUtil = {
		OpenSettingsPanel = function(categoryID)
			opens = opens + 1
			opened = categoryID
		end,
	},
	CreateSecureDelegate = function(fn)
		delegated[fn] = (delegated[fn] or 0) + 1
		return function(...)
			return fn(...)
		end
	end,
	InCombatLockdown = function()
		return false
	end,
	CreateSettingsButtonInitializer = function(name, _, click, _, addSearchTags)
		assert(addSearchTags == false, "index buttons stay out of search")
		return { kind = "button", name = name, click = click }
	end,
	SettingsPanel = {
		HookScript = function(_, script, fn)
			panelScripts[script] = fn
		end,
	},
	InputUtil = {
		IsGamepadUIEnabled = function()
			return gamepad
		end,
	},
	MinimalSliderWithSteppersMixin = { Label = { Right = "Right" } },
	RED_FONT_COLOR = {
		WrapTextInColorCode = function(_, text)
			return text
		end,
	},
	SlashCmdList = {},
	strtrim = function(text)
		return (text:gsub("^%s+", ""):gsub("%s+$", ""))
	end,
}, { __index = _G })

local ns
ns = {
	db = {},
	features = {
		-- `needs` an addon, so its tooltip can carry a note and is read as it shows.
		{
			key = "repair",
			category = "Bags and vendors",
			section = "Vendors",
			name = "Repair",
			tooltip = "Repairs.",
			needs = { title = "QuestieDB", check = function() end },
		},
		{
			key = "guildRepair",
			category = "Bags and vendors",
			section = "Vendors",
			name = "Guild repair",
			parent = "repair",
		},
		{
			key = "gearMark",
			category = "Bags and vendors",
			section = "Gear groups",
			name = "Mark",
			tooltip = "Marks.",
			default = "border",
			options = { { "strip", "Strip" }, { "border", "Border" }, { "dots", "Dots" } },
		},
		{
			key = "iconSize",
			category = "Interface",
			section = "Small things",
			name = "Icon size",
			default = 100,
			slider = { min = 50, max = 200, step = 5 },
		},
	},
	Init = function(fn)
		fn()
	end,
	ConflictOf = function() end,
	RefreshConflicts = function()
		refreshes = refreshes + 1
	end,
	SettingVariable = function(key)
		return "TweaksForever_" .. key
	end,
	MissingOf = function(key)
		return missing[key]
	end,
	Active = function(key)
		return ns.db[key] ~= false
	end,
	ReportLines = function()
		return { "own line" }
	end,
}
local reported
ns.core = {
	SafeCall = function(_, fn, ...)
		return pcall(fn, ...)
	end,
	Report = {
		Text = function(lines)
			return "report: " .. lines[1]
		end,
		Show = function(text)
			reported = text
		end,
		Command = function(command)
			if command == "report" then
				local ok, lines = ns.core.SafeCall("report lines", ns.ReportLines)
				ns.core.Report.Show(ns.core.Report.Text(ok and lines or { "Report lines failed: " .. tostring(lines) }))
				return true
			end
			return false
		end,
	},
}
env.ForeverCore = {
	-- ForeverCore's heading row, registered through the client's secure delegate like every row.
	SettingsSections = {
		Register = function(category, name)
			env.Settings.RegisterInitializer(category, { kind = "heading", name = name })
		end,
	},
	-- The real ForeverCore wraps this client function in its secure delegate (Core/OpenSettings.lua); here the same
	-- delegate is made in place, so the call path stays the one UI/Settings.lua asks for.
	OpenSettingsPanel = function(categoryID, element)
		return env.C_SettingsUtil.OpenSettingsPanel(categoryID, element)
	end,
}
env.ForeverCore.OpenSettingsPanel = env.CreateSecureDelegate(env.ForeverCore.OpenSettingsPanel)
assert(loadfile("Locales/enUS.lua"))("TweaksForever", ns)
-- A packaged German client: features declare English, and the settings show the translation where there is one.
ns.L["Bags and vendors"], ns.L["Repair"], ns.L["Repairs."] = "Taschen", "Reparieren", "Repariert."
-- The settings page asks ForeverCore's opener, not Settings.OpenToCategory.
setfenv(assert(loadfile("UI/Settings.lua")), env)("TweaksForever", ns)

-- Rows per page, in order: each subpage's headings and settings, then the index's button to it. Pages and headings
-- no feature uses are left out, and there is no Forever addons page.
local kinds = {}
for index, entry in ipairs(registered) do
	kinds[index] = entry.initializer.kind .. "@" .. entry.category.name
end
assert(
	table.concat(kinds, " ")
		== "heading@Taschen checkbox@Taschen checkbox@Taschen heading@Taschen dropdown@Taschen button@Tweaks Forever "
			.. "heading@Interface slider@Interface button@Tweaks Forever",
	table.concat(kinds, " ")
)
local repair, guildRepair = registered[2].initializer, registered[3].initializer
for _, entry in ipairs(registered) do
	assert(entry.initializer.name ~= "Forever addons", "the Forever addons page is gone")
end

-- The index's Open buttons open their page through the client's own function, carried by one secure delegate.
-- Settings.OpenToCategory is Blizzard's Lua around the restricted call, which the client refuses from addon code
-- (cjber/forever-core#333).
do
	local buttons = 0
	for _, entry in ipairs(registered) do
		local initializer = entry.initializer
		if initializer.kind == "button" then
			buttons = buttons + 1
			local before = opens
			initializer.click()
			assert(opens == before + 1, initializer.name .. ": opened through the client's own opener")
			assert(opened == initializer.name, initializer.name .. ": on its own page")
		end
	end
	assert(buttons == 2, "the index has a button per page")
	assert(opens == buttons, "every page opens through the shared opener")
end

assert(repair.setting.name == "Reparieren" and repair.tooltip() == "Repariert.", "names and tooltips are translated")
assert(guildRepair.setting.name == "Guild repair", "a phrase with no translation stays English")
local function Modifiable(initializer)
	for _, predicate in ipairs(initializer.modify) do
		if not predicate() then
			return false
		end
	end
	return true
end
assert(Modifiable(repair) and not repair.indented, "conflict-free rows stay modifiable")
assert(guildRepair.indented and guildRepair.evaluate == "TweaksForever_repair", "a child row sits under its parent")
assert(
	delegated[guildRepair.Indent],
	"the row indents through a secure delegate, so Blizzard's row build reads no taint of ours (#433)"
)
assert(Modifiable(guildRepair), "a child row is modifiable while its parent is on")
ns.db.repair = false
assert(not Modifiable(guildRepair) and Modifiable(repair), "a child row greys out with its parent off")
ns.db.repair = nil
missing.repair = "QuestieDB"
assert(not Modifiable(repair), "a row missing an addon it needs is greyed out")
assert(repair.tooltip():find("Needs QuestieDB, which isn't loaded", 1, true), "and says so")
missing.repair = nil
assert(registered[5].initializer.setting.variable == "TweaksForever_gearMark")
-- A row with no conflict and no needed addon carries its text, not a function of ours: under the gamepad interface a
-- dropdown row's tooltip shows in the same call that pushes its footer bindings (#168).
assert(registered[5].initializer.tooltip == "Marks.", "a row that can't carry a note gets its text")
local size = registered[8].initializer
assert(
	size.setting.variable == "TweaksForever_iconSize" and size.setting.varType == "number",
	"a slider is a number setting"
)
assert(size.options.min == 50 and size.options.max == 200 and size.options.step == 5, "the slider takes its bounds")
assert(
	size.options.formatterSet and type(size.options.formatter) == "function",
	"without the gamepad UI the slider keeps its percentage label formatter"
)
assert(
	size.options.formatter(50) == "50%"
		and size.options.formatter(75.4) == "75%"
		and size.options.formatter(75.5) == "76%",
	"the percentage formatter rounds to the nearest whole number"
)
assert(
	delegated[env.Settings.CreateSliderOptions] and delegated[env.Settings.CreateSliderInitializer],
	"the slider's Blizzard row data is built through secure delegates (#433)"
)

-- /tweaks opens the settings; /tweaks report shows the report instead.
env.SlashCmdList.TWEAKSFOREVER("")
assert(opened == "Tweaks Forever" and reported == nil, "/tweaks opens the settings")
opened = nil
env.SlashCmdList.TWEAKSFOREVER("  Report ")
assert(reported == "report: own line" and opened == nil, "/tweaks report shows the report")
env.SlashCmdList.TWEAKSFOREVER("anything")
assert(opened == "Tweaks Forever", "anything else opens the settings")

-- /tweaks help prints its three lines and each starts with a command this addon registers.
local printed = {}
ns.Print = function(message)
	printed[#printed + 1] = message
end
env.SlashCmdList.TWEAKSFOREVER("help")
local commands = {}
for index = 1, 10 do
	local word = rawget(env, "SLASH_TWEAKSFOREVER" .. index)
	if type(word) == "string" then
		commands[word] = true
	end
end
assert(next(commands) ~= nil, "the addon registers slash commands")
assert(#printed == 3, "/tweaks help prints three lines, got " .. #printed)
for _, prefix in ipairs({ "/tweaks dungeon", "/tweaks report", "/tweaks issue" }) do
	local count = 0
	for _, line in ipairs(printed) do
		if line:sub(1, #prefix) == prefix then
			count = count + 1
		end
	end
	assert(count == 1, "one help line for " .. prefix .. ", got " .. count)
end
for _, line in ipairs(printed) do
	local word = line:match("^(%S+)")
	assert(word and commands[word], "help line starts with a registered command: " .. line)
end

ns.ReportLines = function()
	error("lines broke", 0)
end
env.SlashCmdList.TWEAKSFOREVER("report")
assert(reported == "report: Report lines failed: lines broke", "failing lines still open the report, saying so")
-- #168: opening the settings re-reads conflicts, except with the gamepad UI on.
assert(panelScripts.OnShow, "the settings panel's OnShow is hooked")
panelScripts.OnShow()
assert(refreshes == 1, "opening the settings re-reads conflicts")
gamepad = true
panelScripts.OnShow()
assert(refreshes == 1, "with the gamepad UI on, opening the settings skips the conflict check")
gamepad = false

-- With the gamepad interface on, a choice is a number proxy setting on a slider: opening a dropdown would run our
-- options and value code before the menu takes focus, and the binding set it removes in that same tainted call
-- blocks the action bar's protected one (#168). Without it, the choice stays the dropdown it was.
do
	local function Choice(entries)
		for _, entry in ipairs(entries) do
			local setting = entry.initializer.setting
			if setting and setting.variable == "TweaksForever_gearMark" then
				return entry.initializer
			end
		end
	end
	local desktop = Choice(registered)
	assert(desktop and desktop.kind == "dropdown", "without the gamepad UI a choice stays a dropdown")
	local before = registered
	registered = {}
	gamepad = true
	setfenv(assert(loadfile("UI/Settings.lua")), env)("TweaksForever", ns)
	gamepad = false
	local choice = Choice(registered)
	assert(choice and choice.kind == "slider", "with the gamepad UI on a choice is a slider")
	local child
	for _, entry in ipairs(registered) do
		local rowSetting = entry.initializer.setting
		if rowSetting and rowSetting.variable == "TweaksForever_guildRepair" then
			child = entry.initializer
		end
	end
	assert(
		child and child.indented and delegated[child.Indent],
		"with the gamepad UI on a nested row still indents through a secure delegate (#433)"
	)
	local numberSlider
	for _, entry in ipairs(registered) do
		local rowSetting = entry.initializer.setting
		if rowSetting and rowSetting.variable == "TweaksForever_iconSize" then
			numberSlider = entry.initializer
		end
	end
	assert(
		numberSlider and numberSlider.options.formatter == nil and numberSlider.options.formatterSet == nil,
		"with the gamepad UI on the number slider has no label formatter of ours (#433)"
	)
	local setting = choice.setting
	assert(setting.proxy and setting.varType == "number", "the choice is a number proxy setting")
	assert(setting.variable == "TweaksForever_gearMark" and setting.name == "Mark", "it keeps its variable and name")
	assert(setting.defaultValue == 2, "the default's index, not the string")
	assert(
		choice.options.min == 1 and choice.options.max == 3 and choice.options.step == 1,
		"one step per option, from 1 to the last"
	)
	-- The option names are text in the row's tooltip: a formatter of ours would run inside Blizzard's secure row
	-- build and taint the gamepad rows (#433). The names stay visible, in slider order; no number replaces them.
	assert(
		choice.options.formatter == nil and choice.options.formatterSet == nil,
		"the row build runs no label formatter of ours (#433)"
	)
	assert(type(choice.tooltip) == "string", "the choice's tooltip is text, not a function (#424)")
	assert(
		choice.tooltip:find("The choices, in order: Strip, Border, Dots.", 1, true),
		"the option names are in the tooltip, in slider order (#433)"
	)
	assert(
		delegated[env.Settings.CreateSliderOptions] and delegated[env.Settings.CreateSliderInitializer],
		"the choice's Blizzard row data is built through secure delegates (#433)"
	)
	ns.db.gearMark = "dots"
	assert(setting.getValue() == 3, "the saved string maps to its index")
	ns.db.gearMark = "not an option"
	assert(setting.getValue() == 2, "an unknown saved value maps to the default's index")
	setting.setValue(2.4)
	assert(ns.db.gearMark == "border", "the setter writes the option's string")
	ns.db.gearMark = nil
	registered = before
end

-- A spell choice is a character's spell ID. A slider position belongs only to the list shown with it.
do
	local choices = { { "", "Choose a spell" }, { "2120", "Flamestrike" } }
	local refresh, changed
	ns.isRetail, gamepad, registered = true, true, {}
	ns.OnSettingChanged = function(key, fn)
		assert(key == "groundAoeSpell")
		changed = fn
	end
	env.TweaksForeverCharDB = { groundAoeSpell = "2120" }
	env.SettingsPanel.IsShown = function()
		return false
	end
	env.Settings.CreateSettingInitializerData = function(setting, options, tooltip)
		return { setting = setting, options = options, tooltip = tooltip }
	end
	env.Settings.NotifyUpdate = function(variable)
		assert(variable == "TweaksForever_groundAoeSpell")
	end
	ns.features = {
		{
			key = "groundAoeSpell",
			category = "Interface",
			section = "Spells and training",
			name = "Spell",
			default = "",
			perCharacter = true,
			options = function()
				return choices
			end,
			watchOptions = function(fn)
				refresh = fn
			end,
		},
	}
	setfenv(assert(loadfile("UI/Settings.lua")), env)("TweaksForever", ns)
	local row = registered[2].initializer
	function row:GetTemplate()
		return self.kind
	end
	function row:Init(kind, data)
		assert(delegated[self.Init] and kind == self.kind and self.setting == data.setting)
		self.options, self.tooltip = data.options, data.tooltip
	end
	assert(row.setting.getValue() == 2)
	choices = { choices[1], { "10", "Blizzard" }, choices[2] }
	refresh()
	assert(row.options.max == 3 and row.tooltip:find("Blizzard, Flamestrike", 1, true), "updated spell range and names")
	assert(row.setting.getValue() == 3, "the same spell moved down one slot")
	row.setting.setValue(2)
	assert(env.TweaksForeverCharDB.groundAoeSpell == "10", "the slider stores the ID")
	choices = { choices[1], choices[3] }
	refresh()
	assert(row.setting.getValue() == 1 and row.options.max == 2, "a missing spell has no replacement")
	assert(not row.tooltip:find("Blizzard", 1, true))
	row.setting.setValue(3)
	assert(env.TweaksForeverCharDB.groundAoeSpell == "10", "a stale position cannot select a different spell")
	env.SettingsPanel.CheckIsSettingDefaults = function()
		return true
	end
	changed()
	assert(env.TweaksForeverCharDB.groundAoeSpell == "", "reset clears an unavailable spell")
end
print("settings: ok")
