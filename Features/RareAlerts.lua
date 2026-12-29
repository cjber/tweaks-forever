---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L

local KEY = "rareAlerts"

ns.Feature({
	key = KEY,
	category = "Interface",
	section = "Bars and alerts",
	name = "Rare alerts",
	tooltip = "A warning at the top of the screen and a sound when a rare creature's nameplate or map marker appears "
		.. "near you. Not in combat, and once per rare for ten minutes. Press the key bound under Key Bindings > "
		.. "AddOns to set a waypoint to it.",
	default = false,
	conflicts = {
		{
			addon = "RareScanner",
			when = function()
				local profile = RareScannerDB and RareScannerDB.profile
				return profile and profile.general and profile.general.scanRares ~= false
			end,
		},
		{
			addon = "SilverDragon",
			when = function()
				local profile = SilverDragon3DB and SilverDragon3DB.profile
				return profile and (profile.scan or 0) > 0
			end,
		},
		{ addon = "NovaRares", title = "Nova Rares" },
		{ polestar = "rares.alerts" },
	},
})

-- The same rare (by GUID) alerts again only after this long, in seconds.
local QUIET = 600
local RARE = { rare = true, rareelite = true }
-- The game has no sound for a rare as such. This is its own map marker (vignette) chime,
-- sound/interface/ui_vignette_mapping_01.ogg (sound kit 37881 in retail's SoundKitEntry); Forever's client ships the
-- file without that kit, so it is played by file.
local SOUND = 893809
-- The map markers the game gives a rare creature.
local VIGNETTE_ATLAS = { VignetteKill = true, VignetteKillElite = true }

-- [GUID] = when it last alerted; entries past the quiet time are dropped as it grows.
---@type table<string, number>
local alerted = {}
local count = 0

---@class TFRarePlace
---@field map integer
---@field x number
---@field y number
---@field name string
---@field vignette string? its map marker, read again on a key press while the marker is still up

-- Where the latest rare was when it alerted, for the key binding.
---@type TFRarePlace?
local lastPlace

-- Whether `guid` should alert now, recording it when so. An unreadable GUID never alerts.
---@param guid any
---@param now number
---@return boolean
local function Fresh(guid, now)
	if type(guid) ~= "string" then
		return false
	end
	local last = alerted[guid]
	if last and now - last < QUIET then
		return false
	end
	if not last then
		count = count + 1
		if count > 100 then
			for other, at in pairs(alerted) do
				if now - at >= QUIET then
					alerted[other], count = nil, count - 1
				end
			end
		end
	end
	alerted[guid] = now
	return true
end

---@param name any
---@return boolean
local function Named(name)
	return type(name) == "string" and name ~= ""
end

-- Rares found within this many seconds of a chime (after a fight, in one marker update, or plates a frame apart)
-- each get their alert but no chime of their own, so the sound never stacks.
local CHIME_GAP = 2
-- When the sound last played.
---@type number?
local chimed

-- The marker the game shows for `guid`, if any: a rare seen by its nameplate may also have one.
---@param guid string
---@return string?
local function MarkerOf(guid)
	for _, id in ipairs(C_VignetteInfo and ns.Readable(C_VignetteInfo.GetVignettes()) or {}) do
		local info = ns.Readable(id) and ns.Readable(C_VignetteInfo.GetVignetteInfo(id))
		if info and ns.Readable(info.objectGUID) == guid then
			return ns.Readable(id)
		end
	end
end

-- Where the rare is on the player's map: its marker's position, else the player's own, since a rare with no marker
-- was seen by its nameplate and so is close. Nil inside an instance, where neither is given.
---@param vignette string?
---@return integer? map
---@return Vector2DMixin? position
local function Position(vignette)
	local map = ns.Readable(C_Map.GetBestMapForUnit("player"))
	if not map then
		return
	end
	local position = vignette and ns.Readable(C_VignetteInfo.GetVignettePosition(vignette, map))
	return map, position or ns.Readable(C_Map.GetPlayerMapPosition(map, "player"))
end

-- Where the rare is now: its marker's position while the marker is up and living, else where it last was.
---@param place TFRarePlace
---@return number x
---@return number y
local function Live(place)
	local info = place.vignette and ns.Readable(C_VignetteInfo.GetVignetteInfo(place.vignette))
	if info and (not ns.isRetail or ns.ReadableArgs(info.isDead)) and not info.isDead then
		local position = ns.Readable(C_VignetteInfo.GetVignettePosition(place.vignette, place.map))
		if position and ns.Readable(position.x) and ns.Readable(position.y) then
			return position.x, position.y
		end
	end
	return place.x, place.y
end

-- Sets a waypoint to `place` (Shortest Path Forever's journey when it takes it), at the marker's current position
-- while it is still up.
---@param place TFRarePlace?
local function Waypoint(place)
	if not place then
		ns.Alert(L["No rare has been found nearby yet."])
		return
	end
	place.x, place.y = Live(place)
	ns.Navigate(place.map, place.x, place.y, place.name)
end

---@class TFRareAlerts
local Model = {}
ns.RareAlerts = Model

-- The most recent rare alert as fresh values, at the marker's current position while it is still up.
---@return { name: string, map: integer, x: number, y: number }?
function Model.Last()
	local place = lastPlace
	if not place then
		return nil
	end
	local x, y = Live(place)
	return { name = place.name, map = place.map, x = x, y = y }
end

-- The names a scan found, shown together once it ends; nil outside a scan, when each rare shows at once.
---@type string[]?
local found

---@param names string[]
local function Show(names)
	ns.Alert(L["Rare nearby: %s."]:format(table.concat(names, ", ")))
end

-- Runs `scan`, then shows every rare it found in one line: the banner has room for four messages, so five rares
-- after a fight shown one by one would push the first off before it was read.
---@param scan fun()
local function Batch(scan)
	if found then
		return scan()
	end
	found = {}
	local ok, err = pcall(scan)
	local names = found
	found = nil
	if #names > 0 then
		Show(names)
	end
	if not ok then
		error(err, 0)
	end
end

---@param guid string
---@param name string
---@param vignette string?
---@param now number
local function Alert(guid, name, vignette, now)
	vignette = vignette or MarkerOf(guid)
	local map, position = Position(vignette)
	if map and position and ns.Readable(position.x) and ns.Readable(position.y) then
		lastPlace = { map = map, x = position.x, y = position.y, name = name, vignette = vignette }
	end
	if found then
		found[#found + 1] = name
	else
		Show({ name })
	end
	-- Tell API.Subscribe's `rare` channel, once per alert.
	ns.APIChanged("rare")
	if not chimed or now - chimed >= CHIME_GAP then
		-- A sound the client refuses to play leaves the next rare free to try.
		if PlaySoundFile(SOUND, "Master") ~= false then
			chimed = now
		end
	end
end

local function Ready()
	return ns.Active(KEY) and ns.Readable(UnitAffectingCombat("player")) == false
end

-- A nameplate whose creature the game classes as rare; its GUID and name may be secret, and then it is skipped.
---@param unit string
local function CheckUnit(unit)
	if not Ready() or not RARE[ns.Readable(UnitClassification(unit)) or ""] then
		return
	end
	local guid, name = ns.Readable(UnitGUID(unit)), ns.Readable(UnitName(unit)) -- multi-value: Readable keeps the name
	local now = GetTime()
	if Named(name) and Fresh(guid, now) then
		Alert(guid, name, nil, now)
	end
end

-- One map marker: a living rare's, shown on the minimap (so near you), with a readable name and GUID.
---@param id string
local function CheckVignette(id)
	local info = ns.Readable(id) and ns.Readable(C_VignetteInfo.GetVignetteInfo(id))
	if
		not info
		or (ns.isRetail and not ns.ReadableArgs(info.isDead, info.onMinimap, info.atlasName))
		or info.isDead
		or info.onMinimap == false
		or not VIGNETTE_ATLAS[info.atlasName or ""]
	then
		return
	end
	local guid, name = ns.Readable(info.objectGUID), ns.Readable(info.name)
	local now = GetTime()
	if Named(name) and Fresh(guid, now) then
		Alert(guid, name, ns.Readable(id), now)
	end
end

local function CheckVignettes()
	if not Ready() or not C_VignetteInfo then
		return
	end
	for _, id in ipairs(ns.Readable(C_VignetteInfo.GetVignettes()) or {}) do
		CheckVignette(id)
	end
end

-- After a fight, what appeared during it: the nameplates up now and the markers.
local function AfterCombat()
	if not ns.Active(KEY) then
		return
	end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit
		if not ns.isRetail or ns.Usable(plate) then
			unit = ns.Readable(plate.namePlateUnitToken)
				or (ns.Usable(plate.UnitFrame) and ns.Readable(plate.UnitFrame.unit))
		end
		if unit then
			CheckUnit(unit)
		end
	end
	CheckVignettes()
end

---@param event WowEvent
---@return boolean
local function Valid(event)
	return not not (C_EventUtils and C_EventUtils.IsEventValid(event))
end

ns.On("NAME_PLATE_UNIT_ADDED", CheckUnit)
ns.On("PLAYER_REGEN_ENABLED", function()
	Batch(AfterCombat)
end)
-- Nameplates and markers that appeared while the world loaded, before the settings did (#202): a nameplate is
-- announced only once, so look again as soon as the settings are read.
ns.Init(function()
	Batch(AfterCombat)
end)
-- Only where the client has map markers; registering an event it doesn't know raises.
if C_VignetteInfo then
	if Valid("VIGNETTES_UPDATED") then
		ns.On("VIGNETTES_UPDATED", function()
			Batch(CheckVignettes)
		end)
	end
	if Valid("VIGNETTE_MINIMAP_UPDATED") then
		ns.On("VIGNETTE_MINIMAP_UPDATED", function(id, onMinimap)
			if onMinimap and Ready() then
				CheckVignette(id)
			end
		end)
	end
end

-- The key binding (Bindings.xml) clicks this button of our own, so a gamepad button can be bound to it too.
local BUTTON = "TweaksForeverRareWaypointButton"
_G["BINDING_NAME_CLICK " .. BUTTON .. ":LeftButton"] = L["Set a waypoint to the last rare found"]
CreateFrame("Button", BUTTON):SetScript("OnClick", function()
	ns.core.SafeCall("rare waypoint", Waypoint, lastPlace)
end)
