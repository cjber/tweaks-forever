-- Registers the ForeverCore checkout with a scenario's client before login. A scenario's own addon requires it with
-- ## Dependencies, so the loader loads core first. The packaged addon embeds core, so nothing is registered there.
local Core = {}

---@param sim table the scenario's simulator
function Core.install(sim)
	sim:foreverCore()
end

return Core
