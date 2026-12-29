---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- Portrait only: the player frame keeps its portrait, name and level and drops its health and power bars. The Forever
-- client draws the player frame from Mainline's PlayerFrame.xml with Camelot's overrides, where the portrait rim and
-- the empty bar wells are one atlas: a mask clips that art, and the combat and rest flashes drawn over it, at the
-- rim's right edge, and the three bar areas fade to alpha 0, which Blizzard never sets on them. A vehicle that takes
-- over the player frame keeps its own bars.

local KEY = "portraitOnly"
-- This feature was the separate addon Portrait Only. While that addon is loaded it hides the bars itself, so this one
-- stands down.
local OLD_ADDON = { addon = "PortraitOnly", title = "Portrait Only" }

ns.Feature({
	key = KEY,
	category = "Interface",
	section = "Bars and alerts",
	name = "Portrait only player frame",
	tooltip = "Your player frame shows your portrait, name and level without its health and power bars. A vehicle "
		.. "still shows its own bars while you drive it.",
	default = false,
	conflicts = { OLD_ADDON },
})

-- PlayerFrame.xml anchors the health bar 85 units from the frame's left edge; the portrait rim ends before it.
local CLIP_RIGHT = 85

-- Each clipped texture and its mask, made the first time the bars hide, so a player who never turns this on gets
-- nothing added to the frame. A mask clips only textures of the frame it belongs to, hence one per frame.
---@type table<Texture, MaskTexture>?
local clips
local hidden = false
local hooked = false

---@return table<Texture, MaskTexture>
local function Clips()
	if clips then
		return clips
	end
	local art = PlayerFrame.PlayerFrameContainer
	local main = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
	---@param parent Frame
	---@return MaskTexture
	local function Clip(parent)
		local mask = parent:CreateMaskTexture()
		-- art-ok: a plain white mask, stretched to the box it clips to
		mask:SetTexture("Interface\\Buttons\\WHITE8X8", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetPoint("TOPLEFT", art, "TOPLEFT")
		mask:SetPoint("BOTTOMRIGHT", art, "BOTTOMLEFT", CLIP_RIGHT, 0)
		return mask
	end
	local artMask, mainMask = Clip(art), Clip(main)
	clips = {
		[art.FrameTexture] = artMask,
		[art.AlternatePowerFrameTexture] = artMask,
		[art.FrameFlash] = artMask,
		[main.StatusTexture] = mainMask,
	}
	return clips
end

-- Hides or shows the bars to match the setting and whether a vehicle has the frame. Only engine calls on Blizzard's
-- widgets (alpha and masks), which are allowed in combat and leave Blizzard's own code untouched.
local function Apply()
	local active = ns.Active(KEY)
	-- Blizzard swaps the frame's art as a vehicle takes it over and lets it go. The hooks go in the first time this is
	-- on, so with it off Tweaks leaves the player frame's code alone.
	if active and not hooked then
		hooked = true
		hooksecurefunc("PlayerFrame_ToPlayerArt", Apply)
		hooksecurefunc("PlayerFrame_ToVehicleArt", Apply)
	end
	if ns.isRetail and (not ns.Usable(PlayerFrame) or not ns.ReadableArgs(PlayerFrame.state)) then
		return
	end
	local hide = active and PlayerFrame.state ~= "vehicle"
	if hide == hidden then
		return
	end
	hidden = hide
	local main = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
	local alpha = hide and 0 or 1
	main.HealthBarsContainer:SetAlpha(alpha)
	main.ManaBarArea:SetAlpha(alpha)
	main.AlternatePowerBarArea:SetAlpha(alpha)
	for texture, mask in pairs(Clips()) do
		if hide then
			texture:AddMaskTexture(mask)
		else
			texture:RemoveMaskTexture(mask)
		end
	end
end

ns.Init(function()
	-- Portrait Only kept no settings: having it loaded was the choice. The first login that finds it switches this
	-- on, once, so the bars stay hidden after that addon is removed.
	if C_AddOns.IsAddOnLoaded(OLD_ADDON.addon) and not ns.db.portraitOnlyMigrated then
		ns.db[KEY] = true
		ns.db.portraitOnlyMigrated = true
	end
	ns.OnSettingChanged(KEY, Apply)
	Apply()
end)
