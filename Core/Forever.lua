---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

---@param index integer
---@param active boolean
---@return number?
function ns.GreetingLevel(index, active)
	if active then
		return GetActiveLevel(index)
	end
	return GetAvailableLevel(index)
end

---@return fun(): string?, number?, string?, boolean?
function ns.GuildMembers()
	local index, count = 0, GetNumGuildMembers and GetNumGuildMembers() or 0
	return function()
		while index < count do
			index = index + 1
			local name, _, _, level, _, zone, _, _, online = GetGuildRosterInfo(index)
			if name then
				return name, level, zone, online
			end
		end
	end
end
