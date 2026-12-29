-- Drive actual merchant handlers and their timers, including a stack that becomes protected between sales.
local secret = {}
local function No()
	return false
end
local function Yes()
	return true
end
local function Empty() end
local events, timers, db, sold, repairs, slots = {}, {}, { junk = {} }, {}, {}, {}
local conflict, messages = nil, {}
local ns = {
	isRetail = true,
	L = setmetatable({}, {
		__index = function(_, key)
			return key
		end,
	}),
	db = db,
	Feature = function(feature)
		db[feature.key] = feature.default
	end,
	Active = function(key)
		return db[key] and key ~= conflict
	end,
	On = function(name, handler)
		events[name] = events[name] or {}
		table.insert(events[name], handler)
	end,
	Init = function(fn)
		fn()
	end,
	ClickMode = Empty,
	ForgetItems = Empty,
	HookBagButtons = Empty,
	OnTooltip = Empty,
	ForEachBagButton = Empty,
	ConflictOf = No,
	PolestarOn = No,
	NaowhOn = No,
	Print = function(message)
		messages[#messages + 1] = message
	end,
}
local function Fire(event)
	for _, handler in ipairs(events[event]) do
		handler()
	end
end
local function Drain()
	while #timers > 0 do
		table.remove(timers, 1)()
	end
end
local state = { balance = 500, limit = -1, cost = 100, money = 200 }
local env = setmetatable({
	canaccessvalue = function(value)
		return value ~= secret
	end,
	CanMerchantRepair = Yes,
	CanGuildBankRepair = Yes,
	IsInGuild = Yes,
	GetGuildBankWithdrawMoney = function()
		return state.limit
	end,
	GetGuildBankMoney = function()
		return state.balance
	end,
	GetMoney = function()
		return state.money
	end,
	GetRepairAllCost = function()
		return state.cost, true
	end,
	RepairAllItems = function(guild)
		table.insert(repairs, guild and "guild" or "own")
	end,
	C_CurrencyInfo = { GetCoinTextureString = tostring },
	IsShiftKeyDown = No,
	InCombatLockdown = function()
		return state.combat
	end,
	InRepairMode = No,
	CursorHasItem = No,
	hooksecurefunc = Empty,
	EventRegistry = {
		RegisterCallback = function(_, event, fn)
			events[event] = { fn }
		end,
	},
	MerchantSellAllJunkButton = {
		HookScript = function(_, name, fn)
			events[name] = { fn }
		end,
		SetEnabled = Empty,
		Icon = { SetDesaturated = Empty },
	},
	MerchantFrame = { IsShown = Yes, selectedTab = 1 },
	C_MerchantFrame = {
		GetNumJunkItems = function()
			return 0
		end,
		IsSellAllJunkEnabled = Yes,
	},
	C_AddOns = { IsAddOnLoaded = No },
	C_Timer = {
		After = function(_, fn)
			table.insert(timers, fn)
		end,
	},
	Enum = { TooltipDataType = { Item = 0 }, ItemBind = { None = 0 } },
	NUM_TOTAL_EQUIPPED_BAG_SLOTS = 0,
	ItemLocation = {
		CreateFromBagAndSlot = function(_, _, slot)
			return slots[slot]
		end,
	},
	C_Container = {
		GetContainerItemInfo = function(_, slot)
			return slots[slot]
		end,
		GetContainerNumSlots = function()
			return state.count
		end,
		GetBackpackSellJunkDisabled = function()
			return state.excluded or false
		end,
		GetContainerItemEquipmentSetInfo = function(_, slot)
			return slots[slot].inSet or false
		end,
		GetContainerItemQuestInfo = function(_, slot)
			return { isActive = false, isQuestItem = slots[slot].quest or false }
		end,
		UseContainerItem = function(_, slot)
			table.insert(sold, slot)
			slots[slot] = nil
		end,
	},
	C_Item = {
		GetItemInfo = function(link)
			local row = slots[tonumber(link)]
			return nil,
				nil,
				nil,
				nil,
				nil,
				nil,
				nil,
				nil,
				row.equip or "INVTYPE_NON_EQUIP_IGNORE",
				nil,
				7,
				nil,
				nil,
				row.bind or 0,
				nil,
				nil,
				row.reagent or false
		end,
		IsCosmeticItem = function(link)
			return slots[tonumber(link)].cosmetic or false
		end,
		IsItemBindToAccount = function(link)
			return slots[tonumber(link)].account or false
		end,
		IsBoundToAccountUntilEquip = function(row)
			return row.warbound or false
		end,
		CanBeRefunded = function(row)
			return row.refund or false
		end,
		GetItemLearnTransmogSet = function(link)
			return slots[tonumber(link)].appearance
		end,
	},
	C_TradeSkillUI = {
		GetItemCraftedQualityByItemInfo = function(link)
			return slots[tonumber(link)].rank
		end,
		GetItemReagentQualityByItemInfo = function(link)
			return slots[tonumber(link)].tier
		end,
	},
}, { __index = _G })
for _, file in ipairs({ "Core/Secret.lua", "Bags/Vendor.lua", "Bags/Junk.lua" }) do
	setfenv(assert(loadfile(file)), env)("TweaksForever", ns)
end
local function Visit()
	Fire("MERCHANT_SHOW")
	Drain()
	Fire("MERCHANT_CLOSED")
end
assert(not db.repair and not db.repairGuild and not db.sellJunk)
db.repair, db.repairGuild = true, true
Visit()
assert(repairs[1] == "guild")
conflict = "repairGuild"
for _ = 1, 2 do
	messages = {}
	Fire("MERCHANT_SHOW")
	Fire("PLAYER_MONEY")
	Fire("MERCHANT_SHOW")
	Fire("MERCHANT_CLOSED")
	assert(#repairs == 1, "a guild repair conflict never authorises a personal repair")
	assert(#messages == 1 and messages[1] == "repair skipped (100).", "one skip receipt per visit")
end
conflict = nil
for _, case in ipairs({
	{ "balance", 99 },
	{ "limit", 99 },
	{ "balance", secret },
	{ "limit", secret },
	{ "cost", secret },
	{ "combat", true },
}) do
	local old = state[case[1]]
	state[case[1]] = case[2]
	messages = {}
	Visit()
	state[case[1]] = old
	assert(#repairs == 1, case[1] .. " must not charge personal funds")
	if case[1] == "balance" or case[1] == "limit" then
		assert(#messages == 1 and messages[1] == "repair skipped (100).")
	end
end
db.repairGuild = false
state.money = 10
Fire("MERCHANT_SHOW")
state.money = 110
Fire("PLAYER_MONEY")
Fire("MERCHANT_CLOSED")
assert(repairs[2] == "own")
db.repair, db.sellJunk, db.markJunk = false, true, true
local cases = {
	{ quality = 0 },
	{},
	{ quality = 0, equip = "INVTYPE_HEAD" },
	{ inSet = true },
	{ account = true },
	{ warbound = true },
	{ bind = 9 },
	{ isBound = true },
	{ appearance = 88 },
	{ cosmetic = true },
	{ cosmetic = secret },
	{ rank = 3 },
	{ tier = 1 },
	{ reagent = true },
	{ refund = true },
	{ quest = true },
	{ isLocked = true },
	{ hasNoValue = true },
	{ hasLoot = true },
	{ quality = secret },
	{ itemID = secret },
	{ rank = secret },
	{ inSet = secret },
	{},
}
state.count = #cases
for i, row in ipairs(cases) do
	local item = {
		quality = 1,
		itemID = i,
		stackCount = 1,
		hyperlink = tostring(i),
		isLocked = false,
		hasNoValue = false,
		isBound = false,
		hasLoot = false,
	}
	for key, value in pairs(row) do
		item[key] = value
	end
	slots[i], db.junk[i] = item, true
end
state.excluded = true
Visit()
assert(#sold == 0)
state.excluded = false
Fire("MERCHANT_SHOW")
table.remove(timers, 1)()
slots[2].warbound = true
Drain()
Fire("MERCHANT_CLOSED")
assert(#sold == 2 and sold[1] == 1 and sold[2] == state.count, "only eligible grey and marked stacks sold")
db.sellJunk = false
slots[2].warbound = false
Fire("MERCHANT_SHOW")
Drain()
Fire("OnClick")
assert(#sold == 2)
Fire("MerchantFrame.SellAllJunkButtonConfirmed")
Drain()
assert(#sold == 3 and sold[3] == 2, "manual sale waits for confirmation")
Fire("MERCHANT_CLOSED")
-- A Retail bow occupies both weapon slots when the paper doll has no separate ranged slot.
env.C_PaperDollInfo = { IsRangedSlotShown = No }
ns.Init = Empty
setfenv(assert(loadfile("Bags/Gear.lua")), env)("TweaksForever", ns)
local plan = ns.Gear.Plan({ 1, 2 }, function(id)
	return id == 1 and "INVTYPE_RANGED" or "INVTYPE_SHIELD"
end)
assert(#plan == 1 and plan[1].slot == 16 and plan[1].item == 1)
assert(not ns.Gear.Settling())
print("retail_bags: ok")
