-- luacheck: read globals scenario ADDON
-- Portrait only player frame on Blizzard's real player frame: ticking the setting hides the bars and clips the frame
-- art at the portrait, a vehicle taking over the frame shows its own bars, and unticking puts everything back.
-- tests/portraitonly_spec.lua covers the old addon's carry-over and standing down for it.
scenario("Portrait only player frame hides the bars and steps aside for a vehicle", function(sim)
	dofile("tests/sim/forever_core.lua").install(sim)
	sim:loadBlizzard("Blizzard_UnitFrame")
	sim:login()
	local G = sim.G
	local frame = G.PlayerFrame
	local art = frame.PlayerFrameContainer
	local main = frame.PlayerFrameContent.PlayerFrameContentMain
	local bars = { main.HealthBarsContainer, main.ManaBarArea, main.AlternatePowerBarArea }
	local clipped = { art.FrameTexture, art.AlternatePowerFrameTexture, art.FrameFlash, main.StatusTexture }

	local function Expect(hidden, why)
		for _, bar in ipairs(bars) do
			assert(bar:GetAlpha() == (hidden and 0 or 1), why)
		end
		for _, texture in ipairs(clipped) do
			assert(texture:GetNumMaskTextures() == (hidden and 1 or 0), why)
		end
	end
	Expect(false, "off by default the player frame is untouched")

	-- The player ticks the box on the Tweaks Interface page, as its checkbox does.
	local setting = assert(G.Settings.GetSetting("TweaksForever_portraitOnly"), "the setting is registered")
	local function Tick(on)
		sim:input(function()
			setting:SetValue(on)
		end)
	end
	Tick(true)
	Expect(true, "ticking hides the bars and clips the art at the portrait")

	-- Blizzard swaps the frame's art as a vehicle takes the frame and lets it go.
	sim:input(function()
		G.PlayerFrame_ToVehicleArt(frame, "Natural")
	end)
	Expect(false, "a vehicle shows its own bars")
	sim:input(function()
		G.PlayerFrame_ToPlayerArt(frame)
	end)
	Expect(true, "leaving the vehicle hides the bars again")

	Tick(false)
	Expect(false, "unticking puts the bars back")
	sim:expectNoErrors(ADDON)
end)
