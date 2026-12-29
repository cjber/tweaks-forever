---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L

ns.Feature({
	key = "repair",
	category = "Bags and vendors",
	section = "Vendors",
	name = "Repair automatically",
	tooltip = "At any merchant who repairs, with the cost shown in chat. If you are short, it repairs once what "
		.. "you sell there covers the cost. Hold Shift while a merchant opens to skip it there.",
	default = not ns.isRetail,
	conflicts = {
		{
			addon = "Leatrix_Plus",
			when = function()
				return LeaPlusDB and LeaPlusDB.AutoRepairGear == "On"
			end,
		},
		{
			addon = "Scrap",
			when = function()
				return type(Scrap) == "table" and Scrap.sets and Scrap.sets.repair == true
			end,
		},
		{
			addon = "TitanRepair",
			title = "Titan Panel",
			when = function()
				return TitanGetVar and TitanGetVar("Repair", "AutoRepair") == true
			end,
		},
		{ polestar = "qol.autoRepair" },
		{ naowh = "autoRepair" },
	},
})

ns.Feature({
	key = "repairGuild",
	category = "Bags and vendors",
	section = "Vendors",
	name = "Repair with guild funds",
	tooltip = "When your guild lets you repair from its bank and your withdrawal limit covers the cost. Otherwise "
		.. "the repair comes out of your own money.",
	retailTooltip = "Use only guild funds. Skip repairs if the bank balance or your allowance is too low.",
	default = not ns.isRetail,
	parent = "repair",
	conflicts = {
		{
			addon = "Leatrix_Plus",
			when = function()
				return LeaPlusDB and LeaPlusDB.AutoRepairGear == "On" and LeaPlusDB.AutoRepairGuildFunds == "On"
			end,
		},
		{
			addon = "Scrap",
			when = function()
				return type(Scrap) == "table" and Scrap.sets and Scrap.sets.guild == true
			end,
		},
		{
			addon = "TitanRepair",
			title = "Titan Panel",
			when = function()
				return TitanGetVar and TitanGetVar("Repair", "UseGuildBank") == true
			end,
		},
	},
})

-- Personal and guild balances may be unavailable. Never treat missing data as permission to spend.
local function Read(value)
	if ns.isRetail then
		return ns.Readable(value)
	end
	return value
end

-- Whether the guild bank will cover `cost` (a withdraw limit of -1 is unlimited).
local function GuildCovers(cost)
	if not (ns.Active("repairGuild") and Read(IsInGuild()) and CanGuildBankRepair and Read(CanGuildBankRepair())) then
		return false
	end
	local limit = Read(GetGuildBankWithdrawMoney())
	if ns.isRetail then
		-- MerchantFrame.xml shows that the game can charge the shortfall to the player.
		local balance = ns.Readable(GetGuildBankMoney())
		if not limit or not balance or balance < cost then
			return false
		end
	end
	return limit == -1 or limit >= cost
end

-- Set while a merchant is open and the repair is still waiting for money: junk sold here can pay for it.
local owed = false
local skipped = false

local function Skip(cost)
	skipped = ns.isRetail
	ns.Print(L["repair skipped (%s)."]:format(C_CurrencyInfo.GetCoinTextureString(cost)))
end

-- Repair everything if the guild or your money covers it. `quiet` leaves a shortfall unannounced, for retries.
---@param quiet boolean?
local function Repair(quiet)
	if not (ns.Active("repair") and Read(CanMerchantRepair())) then
		return
	end
	owed = false
	if ns.isRetail and (InCombatLockdown() or not MerchantFrame:IsShown()) then
		return
	end
	local cost, canRepair = GetRepairAllCost()
	cost = Read(cost)
	if not Read(canRepair) or not cost or cost <= 0 then
		return
	end
	if GuildCovers(cost) then
		RepairAllItems(true)
		ns.Print(L["repaired for %s from guild funds."]:format(C_CurrencyInfo.GetCoinTextureString(cost)))
	elseif ns.isRetail and ns.db.repairGuild then
		-- A conflict can prevent guild repairs without giving us permission to spend personal gold.
		Skip(cost)
	elseif (Read(GetMoney()) or 0) >= cost then
		RepairAllItems()
		ns.Print(L["repaired for %s."]:format(C_CurrencyInfo.GetCoinTextureString(cost)))
	else
		owed = true
		if not quiet then
			ns.Print(L["not enough money to repair (%s)."]:format(C_CurrencyInfo.GetCoinTextureString(cost)))
		end
	end
end

-- Shift held as the merchant opens skips the repair for this visit, saying so when there was one to do.
ns.On("MERCHANT_SHOW", function()
	if skipped then
		return
	end
	owed = false
	if not IsShiftKeyDown() then
		Repair()
		return
	end
	local cost, canRepair = GetRepairAllCost()
	cost = Read(cost)
	if cost and ns.Active("repair") and Read(CanMerchantRepair()) and Read(canRepair) and cost > 0 then
		Skip(cost)
	end
end)

-- Selling junk (ours, the game's or another addon's) starts after the repair, so try again as the money comes in.
ns.On("PLAYER_MONEY", function()
	if owed then
		Repair(true)
	end
end)

ns.On("MERCHANT_CLOSED", function()
	owed, skipped = false, false
end)
