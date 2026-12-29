-- luacheck: read globals scenario ADDON
-- Core flow: Ctrl+Right-click a bag item opens the gear group panel, a group is ticked for the item, and the group's
-- Equip button puts its items on. Walked with the gamepad interface off and on.
local function Namespace(sim)
	local ns
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			ns = entry.ns
		end
	end
	return assert(ns, "Tweaks loaded")
end

-- The shown row of the gear panel whose text is `text`.
local function Row(panel, text)
	local found
	local function Walk(frame)
		for _, child in ipairs({ frame:GetChildren() }) do
			local label = child.GetText and child:GetText() or (child.Text and child.Text:GetText())
			if child:IsShown() and label and label:find(text, 1, true) and child.GetObjectType then
				found = found or child
			end
			Walk(child)
		end
	end
	Walk(panel)
	return found
end

for _, gamepad in ipairs({ false, true }) do
	local label = gamepad and "gamepad interface on" or "gamepad interface off"

	local function walk(sim)
		sim.world.items[6000] = { name = "Healer's Helm", quality = 2, itemEquipLoc = "INVTYPE_HEAD" }
		sim.world.items[6001] = { name = "Healer's Robe", quality = 2, itemEquipLoc = "INVTYPE_CHEST" }
		sim:login()
		local G = sim.G
		local ns = Namespace(sim)
		G.TweaksForeverCharDB.groups.Healing = {}

		-- No bag action is bound to a modifier click; with none named, the client says whether any modifier is held.
		G.IsModifiedClick = function(action)
			return action == nil and (sim.modifiers.ctrl or sim.modifiers.alt or sim.modifiers.shift) or false
		end
		local equipped = {}
		G.C_Item.EquipItemByName = function(item, slot)
			equipped[slot] = item
		end
		sim:putInBag(0, 1, 6000, 1)
		sim:putInBag(0, 2, 6001, 1)
		-- The client's right-click handler asks whether the mail and trade windows are open; those are not booted.
		for _, name in ipairs({ "MailFrame", "TradeFrame" }) do
			G.CreateFrame("Frame", name, G.UIParent):Hide()
		end
		-- The player's own way in: the backpack key, which has the client generate the bag's buttons.
		for _ = 1, 2 do
			if not G.ContainerFrame1:IsShown() then
				sim:input(function()
					G.ToggleBackpack()
				end)
				sim:advance(0.1)
			end
		end
		-- The bag is open first, then the player switches interface: the backpack key does nothing here with it on.
		sim:setGamepad(gamepad)
		local buttons = {}
		for _, button in ns.BagItems(G.ContainerFrame1) do
			buttons[button:GetID()] = button
		end
		assert(buttons[1] and buttons[2], "the bag shows both items")

		sim.modifiers.ctrl = true
		for slot = 1, 2 do
			sim:click(buttons[slot], "RightButton")
			local panel = assert(G.TweaksForeverGearPanel, "Ctrl+Right-click opens the gear group panel")
			assert(panel:IsShown(), "the panel is shown for slot " .. slot)
			local tick = assert(Row(panel, "Healing"), "the panel lists the Healing group")
			sim:click(tick)
		end
		sim.modifiers.ctrl = nil
		local group = G.TweaksForeverCharDB.groups.Healing
		assert(group[6000] and group[6001], "both items are in the group")

		local equip = assert(Row(G.TweaksForeverGearPanel, "Equip Healing"), "the panel offers to equip the group")
		sim:click(equip)
		assert(equipped[1] == 6000 and equipped[5] == 6001, "the group is put on")
		assert(not G.TweaksForeverGearPanel:IsShown(), "the panel closes")
		sim:expectNoErrors(ADDON)
		if gamepad then
			sim:expectNoGamepadTaint(ADDON)
		end
	end
	local selected = os.getenv("FOREVER_SIM_FLAVOR")
	for _, flavor in ipairs(selected and { selected } or { "forever", "retail" }) do
		scenario(
			flavor .. " " .. ("Ctrl+Right-click groups bag gear and equips the group (" .. label .. ")"),
			{ flavor = flavor, addons = dofile("tests/forever_core.lua").addons() },
			walk
		)
	end
end
