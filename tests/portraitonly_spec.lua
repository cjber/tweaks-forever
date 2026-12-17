-- UI/PortraitOnly.lua against a stub of the player frame's parts it touches (PlayerFrame.xml, Mainline with Camelot's
-- overrides). tests/sim/portrait_only_scenario.lua runs it on Blizzard's real frame.
local function Area()
	return {
		alpha = 1,
		SetAlpha = function(self, alpha)
			self.alpha = alpha
		end,
	}
end

local function Texture()
	return {
		AddMaskTexture = function(self, mask)
			assert(self.mask == nil, "masked twice")
			self.mask = mask
		end,
		RemoveMaskTexture = function(self, mask)
			assert(self.mask == mask, "removed a mask it does not have")
			self.mask = nil
		end,
	}
end

local function Load(opts)
	opts = opts or {}
	local masks = 0
	local function CreateMaskTexture(parent)
		masks = masks + 1
		local mask = {
			SetTexture = function(self, ...)
				self.texture = { ... }
			end,
			SetPoint = function(self, point, ...)
				self[point] = { ... }
			end,
		}
		parent.clip = mask
		return mask
	end
	local main = {
		HealthBarsContainer = Area(),
		ManaBarArea = Area(),
		AlternatePowerBarArea = Area(),
		StatusTexture = Texture(),
		CreateMaskTexture = CreateMaskTexture,
	}
	local art = {
		FrameTexture = Texture(),
		AlternatePowerFrameTexture = Texture(),
		FrameFlash = Texture(),
		CreateMaskTexture = CreateMaskTexture,
	}
	local frame =
		{ state = opts.state, PlayerFrameContainer = art, PlayerFrameContent = { PlayerFrameContentMain = main } }
	local db = opts.db or {}
	local conflict = opts.conflict
	local features, inits, hooks = {}, {}, {}
	local changed
	local ns = {
		db = db,
		Feature = function(feature)
			features[feature.key] = feature
		end,
		Init = function(fn)
			inits[#inits + 1] = fn
		end,
		Active = function(key)
			return not not db[key] and not conflict
		end,
		OnSettingChanged = function(key, fn)
			assert(key == "portraitOnly")
			changed = fn
		end,
	}
	local env = setmetatable({
		PlayerFrame = frame,
		C_AddOns = {
			IsAddOnLoaded = function(name)
				return name == "PortraitOnly" and opts.oldAddon == true
			end,
		},
		hooksecurefunc = function(target, fn)
			assert(type(target) == "string", "only Blizzard's global functions are hooked")
			assert(not hooks[target], "hooked once")
			hooks[target] = fn
		end,
	}, { __index = _G })
	setfenv(assert(loadfile("UI/PortraitOnly.lua")), env)("TweaksForever", ns)
	for _, fn in ipairs(inits) do
		fn()
	end
	local t = { frame = frame, main = main, art = art, db = db, feature = features.portraitOnly }
	function t.masks()
		return masks
	end
	function t.hooked()
		return next(hooks) ~= nil
	end
	function t.toggle(on)
		db.portraitOnly = on
		changed()
	end
	function t.vehicle()
		frame.state = "vehicle"
		hooks.PlayerFrame_ToVehicleArt(frame)
	end
	function t.player()
		frame.state = "player"
		hooks.PlayerFrame_ToPlayerArt(frame)
	end
	return t
end

local function Bars(t, alpha, why)
	for _, area in ipairs({ t.main.HealthBarsContainer, t.main.ManaBarArea, t.main.AlternatePowerBarArea }) do
		assert(area.alpha == alpha, why)
	end
end

local function Clipped(t, on, why)
	local art, main = t.art, t.main
	for _, texture in ipairs({ art.FrameTexture, art.AlternatePowerFrameTexture, art.FrameFlash }) do
		assert((texture.mask == art.clip) == on and (texture.mask == nil) == not on, why)
	end
	assert((main.StatusTexture.mask == main.clip) == on and (main.StatusTexture.mask == nil) == not on, why)
end

-- Off by default, and nothing is added to the frame while it is off.
local t = Load({ state = "player" })
assert(t.feature.default == false, "off until the player turns it on")
assert(t.feature.conflicts[1].addon == "PortraitOnly", "stands down while the old addon is loaded")
Bars(t, 1, "off by default leaves the bars")
assert(t.masks() == 0, "no mask is made while the setting is off")
assert(not t.hooked(), "the player frame's code is not hooked while the setting is off")

-- Switching on hides the bars and clips the frame art, both flashes included, at the portrait's rim.
t.toggle(true)
Bars(t, 0, "switching on hides the bars")
Clipped(t, true, "switching on clips the frame art and flashes")
for _, mask in ipairs({ t.art.clip, t.main.clip }) do
	assert(mask.TOPLEFT[1] == t.art and mask.TOPLEFT[2] == "TOPLEFT")
	assert(mask.BOTTOMRIGHT[1] == t.art and mask.BOTTOMRIGHT[2] == "BOTTOMLEFT" and mask.BOTTOMRIGHT[3] == 85)
	assert(mask.texture[1] == "Interface\\Buttons\\WHITE8X8" and mask.texture[2] == "CLAMPTOBLACKADDITIVE")
end

-- A vehicle shows its own bars; leaving it hides the player's again. A repeated art swap changes nothing.
t.vehicle()
t.vehicle()
Bars(t, 1, "a vehicle shows its bars")
Clipped(t, false, "a vehicle's art is not clipped")
t.player()
t.player()
Bars(t, 0, "back from the vehicle the bars hide again")
Clipped(t, true, "back from the vehicle the art is clipped again")

-- Switching off puts everything back, and switching on again reuses the same masks.
t.toggle(false)
Bars(t, 1, "switching off restores the bars")
Clipped(t, false, "switching off removes the clip")
t.toggle(true)
assert(t.masks() == 2, "the two masks are made once")

-- A reload in a vehicle leaves the vehicle's bars until it is left.
t = Load({ state = "vehicle", db = { portraitOnly = true } })
Bars(t, 1, "a reload in a vehicle keeps its bars")
t.player()
Bars(t, 0, "leaving the vehicle hides the bars")

-- While the old addon is loaded, Tweaks stands down and leaves the frame to it.
t = Load({ state = "player", db = { portraitOnly = true }, conflict = true })
Bars(t, 1, "stands down for the old addon")
assert(t.masks() == 0)

-- Carrying Portrait Only over: having it loaded switches the setting on, once, so turning it off later sticks.
t = Load({ state = "player", oldAddon = true })
assert(t.db.portraitOnly == true and t.db.portraitOnlyMigrated == true, "the old addon's choice carries over")
local db = { portraitOnly = false, portraitOnlyMigrated = true }
Load({ state = "player", oldAddon = true, db = db })
assert(db.portraitOnly == false, "carried over only once")
t = Load({ state = "player" })
assert(t.db.portraitOnly == nil and t.db.portraitOnlyMigrated == nil, "nothing changes without the old addon")
print("portraitonly: ok")
