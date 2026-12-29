-- luacheck: read globals scenario ADDON
local flavor = os.getenv("FOREVER_SIM_FLAVOR") or "retail"
local options = { flavor = flavor, addons = dofile("tests/forever_core.lua").addons() }
scenario(flavor .. " merchant defaults, Shift and marked sales", options, function(sim)
	local retail = sim.flavor == "retail"
	sim.world.items[70001] = { name = "Broken fang", quality = 0, sell = 8 }
	sim.world.items[70002] = { name = "Spare drink", quality = 1, sell = 10 }
	sim.world.items[70003] = { name = "Old tunic", quality = 0, itemEquipLoc = "INVTYPE_CHEST", sell = 15 }
	sim:login()
	local G = sim.G
	local ns
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			ns = entry.ns
		end
	end
	assert(ns and (ns.isRetail == true) == retail, "correct client loaded")
	local repairs = 0
	G.CanMerchantRepair = function()
		return true
	end
	G.GetRepairAllCost = function()
		return 120, true
	end
	G.RepairAllItems = function(guild)
		assert(not guild)
		repairs = repairs + 1
	end
	if retail then
		G.C_MerchantFrame.IsSellAllJunkEnabled = function()
			return true
		end
		G.C_MerchantFrame.SellAllJunkItems = function()
			error("bulk sale would include the tunic")
		end
		-- The simulator has no quest history or craft quality for these fixtures.
		G.C_Container.GetContainerItemQuestInfo = function()
			return { isQuestItem = false, isActive = false }
		end
		G.C_TradeSkillUI.GetItemCraftedQualityByItemInfo = function() end
		G.C_TradeSkillUI.GetItemReagentQualityByItemInfo = function() end
		G.C_Item.GetItemLearnTransmogSet = function() end
		G.C_Item.IsCosmeticItem = function()
			return false
		end

		sim:putInBag(0, 1, 70001, 1)
		sim:putInBag(0, 3, 70003, 1)
	end
	sim:putInBag(0, 2, 70002, 1)
	local function Visit()
		sim:openMerchant()
		sim:advance(3)
		sim:closeMerchant()
		sim:expectNoErrors(ADDON)
		return sim.world.bags[0]
	end
	if retail then
		local bag = Visit()
		assert(repairs == 0 and bag[1] and bag[2] and bag[3], "no automation by default")
	else
		assert(ns.db.repair and ns.db.sellJunk, "Forever defaults")
	end
	ns.db.repair, ns.db.sellJunk, ns.db.markJunk = true, true, true
	ns.db.junk[70002] = true
	sim.modifiers.shift = true
	local bag = Visit()
	assert(repairs == 0 and bag[2] and (not retail or bag[1] and bag[3]), "Shift skips this visit")
	sim.modifiers.shift = nil
	bag = Visit()
	assert(repairs == 1, "one repair")
	assert(not bag[2], "sell the marked stack")
	if retail then
		assert(not bag[1] and bag[3], "sell the grey stack and keep the tunic")
		ns.db.repairGuild = true
		local loaded = G.C_AddOns.IsAddOnLoaded
		G.C_AddOns.IsAddOnLoaded = function(addon)
			return addon == "Scrap" or loaded(addon)
		end
		G.Scrap = { sets = { guild = true } }
		ns.RefreshConflicts()
		assert(ns.Active("repair") and not ns.Active("repairGuild"), "only guild repairs conflict")
		local skipped = 0
		G.print = function(line)
			if line:find("repair skipped (", 1, true) then
				skipped = skipped + 1
			end
		end
		Visit()
		assert(repairs == 1 and skipped == 1, "a guild conflict skips repairs without spending personal gold")
	end
end)
