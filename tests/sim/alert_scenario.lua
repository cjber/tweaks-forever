-- luacheck: read globals scenario ADDON
-- #816: an alert draws on a banner of our own, so the game's shared RaidWarningFrame stays untouched by our code.
-- After two secret boss emotes its line counts are secret, so an alert there errors in our execution, and an alert
-- there first taints its message counter for the emotes that follow.
local function Namespace(sim)
	local ns
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			ns = entry.ns
		end
	end
	return assert(ns, "Tweaks loaded")
end

-- The addon calls ns.Alert from its own features, so it runs in Tweaks' execution, as here.
local function Alert(sim, ns, message)
	sim.taint.dispatch(ADDON, ns.Alert, message)
end

-- Two secret boss emotes: with a third, the shared frame's own line limit arithmetic runs on the secret too, which
-- the simulator cannot follow inside Blizzard code.
local function SecretEmotes(sim)
	for i = 1, 2 do
		sim:event("RAID_BOSS_EMOTE", sim.secret.wrap("The dragon roars, wave " .. i .. "."))
	end
end

scenario("an alert after two secret boss emotes in combat shows on our banner, with no error", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	sim:login()
	local ns = Namespace(sim)
	local G = sim.G
	sim:enterCombat()
	SecretEmotes(sim)

	local before = {}
	for _, child in ipairs({ G.UIParent:GetChildren() }) do
		before[child] = true
	end
	Alert(sim, ns, "Rare nearby: Mother Fang.")
	sim:expectNoErrors(ADDON)

	local banner
	for _, child in ipairs({ G.UIParent:GetChildren() }) do
		if not before[child] then
			banner = child
		end
	end
	assert(banner, "the alert made a banner of its own")
	assert(banner:IsShown() and banner:GetActiveMessageCount() == 1, "the alert is shown")
	assert(banner:GetFirstMessage():GetText() == "Rare nearby: Mother Fang.", "the alert's text")

	sim:leaveCombat()
	sim:expectNoErrors(ADDON)
end)

scenario("an alert leaves the game's raid warnings clear before secret boss emotes", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	sim:login()
	local ns = Namespace(sim)
	local warning = sim.G.RaidWarningFrame

	Alert(sim, ns, "You are about to pull your target off the tank.")
	assert(not sim.taint.slotInfo(warning, "messageCounter"), "the game's message counter stays untainted")
	assert(warning:GetActiveMessageCount() == 0 and not warning:IsShown(), "no alert on the game's banner")

	sim:enterCombat()
	SecretEmotes(sim)
	sim:leaveCombat()
	sim:expectNoErrors(ADDON)
end)
