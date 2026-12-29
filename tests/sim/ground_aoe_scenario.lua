-- luacheck: read globals scenario ADDON
-- Aim and cast at the cursor: ticking the setting puts the learned spell on the secure button, holding the key aims
-- with the camera and releasing casts and returns the camera, the key works in combat while a spell change waits for
-- combat to end, and unticking clears the button. An old Ground AoE Forever save turns the feature on and moves its
-- key and spell over, once.
local function Namespace(sim)
	local ns
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			ns = entry.ns
		end
	end
	return assert(ns, "Tweaks Forever loaded")
end

local function StubClient(sim, learned)
	local G = sim.G
	sim.camera = { saved = {}, view = nil, mouselook = false, started = 0, stopped = 0 }
	G.SaveView = function(index)
		sim.camera.saved[#sim.camera.saved + 1] = index
	end
	G.SetView = function(index)
		sim.camera.view = index
	end
	G.IsMouselooking = function()
		return sim.camera.mouselook
	end
	G.MouselookStart = function()
		sim.camera.mouselook = true
		sim.camera.started = sim.camera.started + 1
	end
	G.MouselookStop = function()
		sim.camera.mouselook = false
		sim.camera.stopped = sim.camera.stopped + 1
	end
	local names = { [10] = "Blizzard", [2120] = "Flamestrike", [5740] = "Rain of Fire", [1543] = "Flare" }
	G.C_Spell.GetSpellInfo = function(id)
		return names[id] and { name = names[id], spellID = id } or nil
	end
	local function Known(id)
		return learned[id] == true
	end
	if sim.flavor == "retail" then
		G.C_SpellBook.GetNumSpellBookSkillLines = function()
			return 1
		end
		G.C_SpellBook.GetSpellBookSkillLineInfo = function()
			return { itemIndexOffset = 0, numSpellBookItems = 3 }
		end
		G.C_SpellBook.GetSpellBookItemInfo = function(slot)
			return { spellID = ({ 10, 2120, 1543 })[slot], itemType = G.Enum.SpellBookItemType.Spell }
		end
	end
	G.C_SpellBook.IsSpellKnown = Known
	G.C_SpellBook.IsSpellKnownOrInSpellBook = Known
end

local function Press(sim, button, down)
	sim:input(function()
		button:GetScript("PreClick")(button, "LeftButton", down)
		button:GetScript("PostClick")(button, "LeftButton", down)
	end)
	sim:advance(0.05)
end

local function walk(sim)
	local learned = { [10] = true, [2120] = true }
	StubClient(sim, learned)
	sim:login()
	local G, ns = sim.G, Namespace(sim)
	local button = assert(G.TweaksForeverGroundAoeButton, "the secure cast button exists")
	assert(button:GetAttribute("type") == "macro" and button:GetAttribute("useOnKeyDown") == false)
	assert(
		G["BINDING_NAME_CLICK TweaksForeverGroundAoeButton:LeftButton"] == "Aim and cast spell",
		"the key has a name in Key Bindings"
	)
	assert(ns.db.groundAoe == false, "off by default")
	if sim.flavor == "retail" then
		assert(G.TweaksForeverCharDB.groundAoeSpell == "", "the player chooses a spell")
		G.TweaksForeverCharDB.groundAoeSpell = "10"
	else
		assert(G.TweaksForeverCharDB.groundAoeSpell == "10", "the first learned spell is chosen")
	end
	assert(button:GetAttribute("macrotext") == nil, "no macro while the feature is off")
	Press(sim, button, true)
	assert(not ns.GroundAoe.IsAiming() and sim.camera.started == 0, "off, the key does nothing")
	Press(sim, button, false)

	-- The player ticks the box on the Tweaks Interface page.
	local setting = assert(G.Settings.GetSetting("TweaksForever_groundAoe"), "the setting is registered")
	sim:input(function()
		setting:SetValue(true)
	end)
	assert(button:GetAttribute("macrotext") == "/stopmacro [channeling]\n/cast [@cursor] Blizzard")
	assert(sim.cvars.CursorFreelookCentering == "0")

	Press(sim, button, true)
	assert(ns.GroundAoe.IsAiming(), "holding the key aims")
	assert(sim.camera.saved[1] == 5, "the current view is saved in preset 5")
	assert(sim.cvars.CursorCenteredYPos == "0.5" and sim.cvars.CursorStickyCentering == "1", "the cursor centres")
	assert(sim.cvars.CursorFreelookCentering == "0", "centring is off during the mouse look")
	assert(sim.cvars.cameraYawMoveSpeed == "180.000000" and sim.cvars.cameraPitchMoveSpeed == "90.000000")
	assert(sim.camera.mouselook and sim.camera.started == 2 and sim.camera.stopped == 1, "bounce then look")
	Press(sim, button, false)
	assert(not ns.GroundAoe.IsAiming(), "releasing ends the aim")
	assert(sim.cvars.CursorCenteredYPos == "0.6" and sim.cvars.CursorStickyCentering == "0")
	assert(not sim.camera.mouselook and sim.camera.stopped == 2, "mouse look stops")
	assert(sim.camera.view == 5, "the saved view returns")

	-- In combat the key still aims and casts, and a spell learned and chosen there waits for combat to end.
	local before = button:GetAttribute("macrotext")
	sim:enterCombat()
	learned[1543] = true
	G.TweaksForeverCharDB.groundAoeSpell = "1543"
	sim:event("SPELLS_CHANGED")
	sim:advance(0.05)
	assert(button:GetAttribute("macrotext") == before, "a combat change waits for combat to end")
	Press(sim, button, true)
	Press(sim, button, false)
	assert(sim.camera.view == 5 and not sim.camera.mouselook and not ns.GroundAoe.IsAiming(), "aimed in combat")
	assert(sim.cvars.CursorCenteredYPos == "0.6" and sim.cvars.CursorFreelookCentering == "0")
	sim:leaveCombat()
	assert(button:GetAttribute("macrotext") == "/stopmacro [channeling]\n/cast [@cursor] Flare")

	sim:input(function()
		setting:SetValue(false)
	end)
	assert(button:GetAttribute("macrotext") == nil, "unticking clears the button")
	sim:expectNoErrors(ADDON)
end
local selected = os.getenv("FOREVER_SIM_FLAVOR")
for _, flavor in ipairs(selected and { selected } or { "forever", "retail" }) do
	scenario(
		flavor .. " " .. "hold to aim, release to cast, and the camera returns, in and out of combat",
		{ flavor = flavor, addons = dofile("tests/forever_core.lua").addons() },
		walk
	)
end

scenario("Ground AoE Forever's spell and key carry over once", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	StubClient(sim, { [10] = true, [1543] = true })
	local G = sim.G
	local bindings = { F = "CLICK GroundAoeForeverCastButton:LeftButton", H = "OTHER" }
	local saves = 0
	G.GetBindingKey = function(action)
		for key, bound in pairs(bindings) do
			if bound == action then
				return key
			end
		end
	end
	G.SetBinding = function(key, action)
		bindings[key] = action
	end
	G.SaveBindings = function()
		saves = saves + 1
	end
	-- Whichever character logs in has this entry: ForeverCore, which names the character, loads at login.
	local characters = setmetatable({}, {
		__index = function()
			return { spellID = 1543 }
		end,
	})
	G.GroundAoeForeverDB = { characters = characters }
	sim:login()
	local ns = Namespace(sim)
	local button = assert(G.TweaksForeverGroundAoeButton)
	assert(ns.db.groundAoe == true and ns.db.groundAoeMigrated == true, "the old save turns the feature on")
	assert(G.TweaksForeverCharDB.groundAoeSpell == "1543", "the spell carries over")
	assert(bindings.F == "CLICK TweaksForeverGroundAoeButton:LeftButton" and bindings.H == "OTHER", "the key moves")
	assert(saves == 1, "the bindings are saved")
	assert(button:GetAttribute("macrotext") == "/stopmacro [channeling]\n/cast [@cursor] Flare")

	-- A later login keeps the player's own choices.
	ns.db.groundAoe = false
	sim = sim:reload()
	ns = Namespace(sim)
	assert(ns.db.groundAoe == false and saves == 1, "carried over once")
	sim:expectNoErrors(ADDON)
end)

local function SpellRow(sim, learned)
	local G = sim.G
	StubClient(sim, learned)
	sim.impl["C_SettingsUtil.OpenSettingsPanel"] = function(categoryID, scrollTo)
		G.SettingsPanel:OpenToCategory(categoryID, scrollTo)
	end
	sim:login({ savedVariables = { TweaksForeverDB = { groundAoe = true } } })
	local page
	for _, category in ipairs(G.SettingsPanel:GetAllCategories()) do
		for _, sub in ipairs(category:GetName() == "Tweaks Forever" and category:GetSubcategories() or {}) do
			page = sub:GetName() == "Interface" and sub or page
		end
	end
	sim:input(function()
		G.ForeverCore.OpenSettingsPanel(assert(page, "the Interface page").ID)
	end)
	sim:advance(0.2)
	local box = G.SettingsPanel:GetSettingsList().ScrollBox
	for index = 1, box:GetDataProvider():GetSize() do
		sim:input(function()
			box:ScrollToElementDataIndex(index, nil, nil, true)
		end)
		sim:advance(0.05)
		local row = box:FindFrame(box:GetDataProvider():Find(index))
		if row and row.Text and row.Text:GetText() == "Spell" then
			return row
		end
	end
	error("missing Spell row")
end

if not selected or selected == "retail" then
	for _, gamepad in ipairs({ false, true }) do
		local label = gamepad and "slider" or "dropdown"
		local options = { flavor = "retail", addons = dofile("tests/forever_core.lua").addons() }
		scenario("retail spell " .. label .. " follows the active spellbook", options, function(sim)
			sim:setGamepad(gamepad)
			local learned = { [2120] = true }
			local row = SpellRow(sim, learned)
			local G = sim.G
			local char = G.TweaksForeverCharDB
			local setting = G.Settings.GetSetting("TweaksForever_groundAoeSpell")
			local button = G.TweaksForeverGroundAoeButton
			local function Check(max, index, name)
				sim:advance(0.05)
				sim:expectNoErrors(ADDON)
				if gamepad then
					local slider = row.SliderWithSteppers.Slider
					assert(select(2, slider:GetMinMaxValues()) == max, "visible slider range")
					assert(slider:GetValue() == index, "visible spell index")
					assert(row:GetElementData():GetTooltip():find(name, 1, true), "current tooltip")
				else
					assert(row.Control.Dropdown.Text:GetText() == name, "current dropdown selection")
				end
			end
			sim:input(function()
				if gamepad then
					row.SliderWithSteppers:OnStepperClicked(true)
				else
					setting:SetValue("2120")
				end
			end)
			Check(2, 2, "Flamestrike")
			learned[10] = true
			sim:event("PLAYER_TALENT_UPDATE")
			Check(3, 3, "Flamestrike")
			assert(char.groundAoeSpell == "2120", "inserting an earlier spell keeps the chosen ID")
			learned[2120] = nil
			sim:event("PLAYER_SPECIALIZATION_CHANGED", "player")
			Check(2, 1, "Choose a spell")
			assert(not button:GetAttribute("macrotext"), "no replacement cast")
			assert(char.groundAoeSpell == "2120", "a temporary absence keeps the choice")
			learned[10] = nil
			sim:event("SPELLS_CHANGED")
			Check(1, 1, "None learned yet")
			learned[2120] = true
			sim:event("SPELLS_CHANGED")
			Check(2, 2, "Flamestrike")
			assert(button:GetAttribute("macrotext"):find("Flamestrike", 1, true))
			learned[2120] = nil
			sim:event("SPELLS_CHANGED")
			sim:input(function()
				G.SettingsPanel:SetCurrentCategorySettingsToDefaults()
			end)
			sim:expectNoErrors(ADDON)
			assert(char.groundAoeSpell == "", "reset clears a spell even when it is unavailable")
		end)
	end
end

scenario("with no ground spell learned, the Spell row's text fits its dropdown in every language", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	local text = SpellRow(sim, {}).Control.Dropdown.Text
	assert(text and text:GetText() == "None learned yet", "the Spell row says no spell is learned")
	assert(not text:IsTruncated(), "the English text fits")
	for _, code in ipairs({ "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW" }) do
		local ns = { L = {} }
		local chunk = assert(loadfile("Locales/" .. code .. ".lua"))
		-- The packaged locale is wrapped by the embed step, whose wrapper reads the globals.
		setfenv(
			chunk,
			setmetatable({
				GetLocale = function()
					return code
				end,
			}, { __index = _G })
		)(ADDON, ns)
		text:SetText(assert(ns.L["None learned yet"], code))
		assert(not text:IsTruncated(), code .. " does not fit: " .. text:GetText())
	end
	sim:expectNoErrors(ADDON)
end)
