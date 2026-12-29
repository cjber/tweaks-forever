-- luacheck: read globals scenario ADDON
local options =
	{ flavor = os.getenv("FOREVER_SIM_FLAVOR") or "retail", addons = dofile("tests/forever_core.lua").addons() }
scenario(options.flavor .. " marks the highest total sale value without claiming the reward", options, function(sim)
	sim.world.items[2589] = { name = "Linen Cloth", sell = 13 }
	sim.world.items[2592] = { name = "Wool Cloth", sell = 33 }
	sim:login()
	sim.G.GetQuestReward = function()
		error("no reward should be claimed")
	end
	sim:openQuestReward(1, { choices = { 2592, { 2589, 3 } } })
	local rewards = sim.G.QuestInfoRewardsFrame
	assert(sim.G.QuestFrameRewardPanel:IsVisible(), "the quest reward panel is visible")
	local choices = {}
	for _, button in ipairs(rewards.RewardButtons) do
		if button:IsVisible() and button.type == "choice" then
			choices[#choices + 1] = button
		end
	end
	assert(#choices == 2, "both quest choices are visible")

	local marked = {}
	for _, child in ipairs({ rewards:GetChildren() }) do
		if child:IsVisible() then
			for _, region in ipairs({ child:GetRegions() }) do
				if
					region:GetObjectType() == "Texture"
					and region:IsVisible()
					and region:GetTexture() == "Interface\\MoneyFrame\\UI-GoldIcon"
				then
					local _, anchor = child:GetPoint()
					marked[#marked + 1] = anchor
				end
			end
		end
	end
	assert(#marked == 1 and marked[1] == choices[2].Icon, "only the higher-value reward has a visible gold coin")

	sim:closeQuestReward()
	sim:expectNoErrors(ADDON)
end)
