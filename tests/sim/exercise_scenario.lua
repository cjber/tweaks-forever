-- luacheck: read globals scenario ADDON
-- The runner's own exercise with ForeverCore loaded, so the addon's UI builds: the TOC depends on it, and without
-- the checkout every file stops at its dependency guard. Declaring the scenario replaces the runner's automatic one,
-- so it passes the same addon list to walk only this addon's widgets. The packed addon runs on its embedded copy.
-- The player frame is always loaded in the client but skipped by the sim's boot; Portrait only player frame hooks it.
scenario(
	"every surface, in and out of combat and across a reload",
	{ addons = dofile("tests/forever_core.lua").addons() },
	function(sim)
		sim:loadBlizzard("Blizzard_UnitFrame")
		sim:exercise({ addons = { ADDON } })
	end
)
