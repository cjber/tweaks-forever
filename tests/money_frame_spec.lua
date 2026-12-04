-- Blizzard's money frame does arithmetic on coin widths the client makes secret for tainted callers (#757). The
-- spellbook's training cost is therefore one plain tooltip line, and no shipped file may call the money frame.
local features = {}
local ns = {
	Feature = function(feature)
		features[feature.key] = feature
	end,
	Init = function() end,
}
local lines = {}
local env = setmetatable({
	GameTooltip = {
		SetOwner = function() end,
		SetSpellByID = function() end,
		Show = function() end,
	},
	GameTooltip_AddNormalLine = function(_, text)
		lines[#lines + 1] = text
	end,
	GameTooltip_AddColoredLine = function() end,
	GameTooltip_AddErrorLine = function() end,
	SPELLBOOK_AVAILABLE_AT = "Available at level %d",
	COSTS_LABEL = "Cost:",
	C_CurrencyInfo = {
		GetCoinTextureString = function(copper)
			return copper .. "c"
		end,
	},
	SetTooltipMoney = function()
		error("Blizzard's money frame runs from our code")
	end,
}, { __index = _G })
setfenv(assert(loadfile("UI/Spellbook.lua")), env)("TweaksForever", ns)
assert(features.trainableSpells)

-- An unlearned spell with a gold fee: the whole cost is our own normal line, never Blizzard's money frame.
local button = {
	GetParent = function()
		return { entry = { id = 8056, ready = false, spell = { level = 20, cost = 2200 } } }
	end,
}
ns.FutureSpells.ShowTooltip(button)
assert(#lines == 1 and lines[1] == "Cost: 2200c", "the cost line reads 'Cost: <coins>', got " .. tostring(lines[1]))

-- Every .lua the addon ships, as its TOC lists them.
local toc = assert(io.open("TweaksForever.toc"))
local shipped = {}
for line in toc:lines() do
	local file = line:match("^%s*([^#].-%.lua)%s*$")
	if file then
		shipped[#shipped + 1] = (file:gsub("\\", "/"))
	end
end
toc:close()
assert(#shipped > 50, "the TOC names the addon's Lua files")
for _, file in ipairs(shipped) do
	local source = assert(io.open(file))
	local text = source:read("*a")
	source:close()
	assert(
		not text:find("SetTooltipMoney", 1, true) and not text:find("MoneyFrame_", 1, true),
		file .. " calls Blizzard's money frame, whose width arithmetic is secret for tainted callers (#757)"
	)
end
print("money frame: the cost is a plain line and no shipped file calls Blizzard's money frame")
