-- luacheck: read globals scenario ADDON
-- Core flow: opening a merchant repairs the player's gear and sells the items they marked as junk, with one chat line
-- for each; holding Shift as it opens does neither. Walked with the gamepad interface off and on.
local function Namespace(sim)
	local ns
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			ns = entry.ns
		end
	end
	return assert(ns, "Tweaks loaded")
end

for _, gamepad in ipairs({ false, true }) do
	local label = gamepad and "gamepad interface on" or "gamepad interface off"

	scenario("a merchant repairs and sells marked junk (" .. label .. ")", function(sim)
		dofile("tests/sim/forever_core.lua").install(sim)
		sim.world.items[2589] = { name = "Linen Cloth", sell = 13 }
		sim:login()
		sim:setGamepad(gamepad)
		local G = sim.G
		local ns = Namespace(sim)
		ns.db.markJunk = true
		ns.db.junk[2589] = true

		local repaired = 0
		G.CanMerchantRepair = function()
			return true
		end
		G.GetRepairAllCost = function()
			return 120, true
		end
		G.RepairAllItems = function()
			repaired = repaired + 1
		end
		local chat = {}
		G.print = function(text)
			chat[#chat + 1] = text
		end

		sim:putInBag(0, 1, 2589, 5)
		sim:openMerchant()
		sim:advance(3)
		assert(repaired == 1, "the merchant repair ran once, ran " .. repaired)
		assert(sim.world.bags[0][1] == nil, "the marked stack was sold")
		local text = table.concat(chat, "\n")
		assert(text:find("repaired for", 1, true), "a repair line in chat: " .. text)
		assert(text:find("Sold 1 junk stack", 1, true), "a sale line in chat: " .. text)
		sim:closeMerchant()
		sim:expectNoErrors(ADDON)
		if gamepad then
			sim:expectNoGamepadTaint(ADDON)
		end
	end)
end

scenario("holding Shift as a merchant opens skips the repair and the sale", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	sim.world.items[2589] = { name = "Linen Cloth", sell = 13 }
	sim:login()
	local G = sim.G
	local ns = Namespace(sim)
	ns.db.markJunk = true
	ns.db.junk[2589] = true
	local repaired = 0
	G.CanMerchantRepair = function()
		return true
	end
	G.GetRepairAllCost = function()
		return 120, true
	end
	G.RepairAllItems = function()
		repaired = repaired + 1
	end
	sim:putInBag(0, 1, 2589, 5)
	sim.modifiers.shift = true
	sim:openMerchant()
	sim:advance(3)
	sim.modifiers.shift = nil
	assert(repaired == 0, "no repair with Shift held")
	assert(sim.world.bags[0][1], "the marked stack stays with Shift held")
	sim:closeMerchant()
	sim:expectNoErrors(ADDON)
end)
