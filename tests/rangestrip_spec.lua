-- Range strip (UI/RangeStrip.lua): each class's reaches from the client's own spell ranges, melee from the game's
-- own main-hand swing range, the band rule from the nearest reach that answers true, the dead zone only when a shown
-- reach has a minimum range, and a ticker while the strip shows. The file is compiled once, and a Load only gives it
-- a fresh environment.
local CHUNK = assert(loadfile("UI/RangeStrip.lua"))

-- C_Spell's name and range answers for the spells these checks use, in yards, before any talent. A check moves one
-- to prove the strip follows the client rather than a table of fixed distances.
local SPELL_NAMES = {
	[75] = "Auto Shot",
	[116] = "Frostbolt",
	[133] = "Fireball",
	[2136] = "Fire Blast",
}
local SPELL_RANGES = {
	[75] = { 8, 35 },
	[100] = { 8, 25 },
	[116] = { 0, 30 },
	[133] = { 0, 35 },
	[585] = { 0, 30 },
	[2136] = { 0, 20 },
	[2480] = { 8, 30 },
	[5176] = { 0, 30 },
	[5782] = { 0, 20 },
	[8042] = { 0, 20 },
	[20271] = { 0, 10 },
}

-- The client's own icon for the spells these checks use, as SpellMisc's SpellIconFileDataID names it. A spell with
-- no icon here is one the client has no tile for.
local SPELL_ICONS = {
	[75] = 132369,
	[116] = 135846,
	[133] = 135812,
	[2136] = 135807,
}

-- The main-hand weapon's icon, the file the game's own Attack button draws: a different one from any spell icon, so
-- a test can tell the weapon's tile from a spell's.
local SWORD, AXE = 135274, 132394

-- The widget stubs' methods, shared by every Load: a widget records its own points and shown state, while the
-- strip keeps the lists of textures and names made for it.
local Widget = {}
function Widget.Show(self)
	self.shown = true
end
function Widget.Hide(self)
	self.shown = false
end
function Widget.IsShown(self)
	return self.shown
end
function Widget.SetShown(self, shown)
	self.shown = shown
end
function Widget.ClearAllPoints(self)
	self.points = {}
end
function Widget.SetPoint(self, point, relative, relativePoint, x, y)
	table.insert(self.points, { point, relative, relativePoint, x, y })
end

local Texture = setmetatable({}, { __index = Widget })
function Texture.SetAtlas(self, atlas)
	self.atlas = atlas
end
function Texture.SetVertexColor(self, r, g, b, a)
	self.colour = { r, g, b, a }
end
function Texture.SetColorTexture(self, r, g, b, a)
	self.colour = { r, g, b, a }
end
function Texture.SetSize(self, width, height)
	self.width, self.height = width, height
end

local FontString = setmetatable({}, { __index = Widget })
function FontString.SetFontObject(self, object)
	self.fontObject = object
end
function FontString.SetJustifyH() end
function FontString.SetJustifyV(self, just)
	self.justifyV = just
end
function FontString.SetHeight() end
function FontString.SetWidth(self, width)
	self.width = width
end
function FontString.SetWordWrap(self, wrap)
	self.wordWrap = wrap
end
function FontString.SetText(self, value)
	self.string = value
	self.strip.textOrder = self.strip.textOrder + 1
	self.order = self.strip.textOrder
end
function FontString.SetTextColor(self, r, g, b)
	self.colour = { r, g, b }
end

local Strip = setmetatable({}, { __index = Widget })
function Strip.SetFrameStrata() end
function Strip.SetFrameLevel() end
function Strip.SetHeight(self, height)
	self.height = height
end
function Strip.SetWidth(self, width)
	self.width = width
end
function Strip.GetWidth(self)
	local right = self.points[2]
	return right and right[2].width or self.width
end
function Strip.SetScale(self, scale)
	self.scale = scale
end
function Strip.SetScript(self, script, fn)
	self.scripts[script] = fn
end
function Strip.CreateTexture(self)
	local texture = setmetatable({ shown = false, points = {} }, { __index = Texture })
	table.insert(self.textures, texture)
	return texture
end
function Strip.CreateFontString(self)
	local text = setmetatable({ shown = false, string = "", wordWrap = true, points = {}, strip = self }, {
		__index = FontString,
	})
	table.insert(self.fontStrings, text)
	return text
end

-- The game's swing timer frames, which the strip only reads and hooks.
local Timer = {}
function Timer.IsVisible(self)
	return self.shown
end
function Timer.GetNumPoints(self)
	return self.numPoints
end
function Timer.GetBottom(self)
	return self.bottom
end
function Timer.GetEffectiveScale(self)
	return self.scale
end
function Timer.GetWidth(self)
	return self.width
end
function Timer.HookScript(self, script, fn)
	self.scripts[script] = fn
end
-- The game's own timer knows whether it asked the client for its swing range check (SwingTimerMixin).
function Timer.IsRangeCheckEnabled(self)
	return self.rangeCheck == true
end

-- The game's cooldown viewer rows, which the strip only reads to keep clear of them.
local COOLDOWN_SYSTEM = 20
local Viewer = {}
function Viewer.IsVisible(self)
	return self.shown
end
function Viewer.GetEffectiveScale(self)
	return self.scale
end
function Viewer.GetLeft(self)
	return self.left
end
function Viewer.GetRight(self)
	return self.right
end
function Viewer.GetTop(self)
	return self.top
end
function Viewer.GetBottom(self)
	return self.bottom
end

-- A third argument loads with the client's swing timer frames absent, so the strip takes its fallback width.
local function Load(class, knownSpells, withoutTimers)
	-- Segment names default on, as the saved settings do; older cases predate the option.
	local features, initializers, handlers, db = {}, {}, {}, { rangeStripNames = true }
	local settingChanged = {}
	local conflict = false

	local tickers = {}
	local interactCalls = 0
	local interact, target = true, true
	local uiScale = 1
	knownSpells = knownSpells or {}
	-- The client says its melee attacks reach at every distance (#574), so their answers are always true here and
	-- the strip must take melee from the swing range instead.
	local answers = { [78] = true, [1752] = true, [2973] = true, [2974] = true, [1495] = true, [6603] = true }
	local swing = false
	-- The client answers a swing range only while a check is enabled for the swing type (C_SwingTimer.EnableRangeCheck),
	-- as the game's own timer enables it for itself; the harness starts with the game's timer not checking.
	local swingChecks = {}
	local enableCalls = {}
	local ranges = {}
	for spell, range in pairs(SPELL_RANGES) do
		ranges[spell] = { range[1], range[2] }
	end
	local item, itemClass, itemSubclass
	local mainHandTexture = SWORD

	local strip = setmetatable({
		shown = false,
		scripts = {},
		scale = 1,
		width = 240,
		points = {},
		textures = {},
		fontStrings = {},
		textOrder = 0,
	}, { __index = Strip })
	local mainHand = setmetatable(
		{ bottom = 300, shown = true, scale = 1, width = 240, numPoints = 1, scripts = {} },
		{ __index = Timer }
	)
	local ranged = setmetatable(
		{ bottom = 200, shown = true, scale = 1, width = 240, numPoints = 1, scripts = {} },
		{ __index = Timer }
	)

	-- The game's Essential cooldowns row, hidden until a case shows it under the fallback spot.
	local essential = setmetatable(
		{ system = COOLDOWN_SYSTEM, shown = false, scale = 1, left = 400, right = 600, top = 245, bottom = 200 },
		{ __index = Viewer }
	)

	local utility = setmetatable(
		{ system = COOLDOWN_SYSTEM, shown = false, scale = 1, left = 400, right = 600, top = 285, bottom = 255 },
		{ __index = Viewer }
	)

	-- The follow distance check (index 4, 28 yards): no answer unless a check sets one.
	local follow
	local function interactCheck(unit, index)
		assert(unit == "target", "the interact checks read the target")
		if index == 4 then
			return follow
		end
		assert(index == 3, "the duel distance is index 3")
		interactCalls = interactCalls + 1
		return interact
	end

	local ns = {
		L = setmetatable({}, {
			__index = function(_, key)
				return key
			end,
		}),
		Feature = function(feature)
			features[feature.key] = feature
		end,
		Init = function(fn)
			initializers[#initializers + 1] = fn
		end,
		On = function(event, fn)
			handlers[event] = fn
		end,
		Active = function(key)
			return not conflict and db[key]
		end,
		OnSettingChanged = function(key, fn)
			settingChanged[key] = fn
		end,
		Readable = function(value)
			return value
		end,
		-- UI/Art.lua is checked by tests/art_spec.lua: here a spell icon's file and square size are all that's read.
		Art = {
			Icon = function(texture, file, size)
				texture.file = file
				texture.width, texture.height = size, size
			end,
		},
		core = {
			SafeCall = function(_, fn, ...)
				return fn(...)
			end,
		},
	}

	local env = setmetatable({
		UnitClassBase = function()
			return class
		end,
		UnitCanAttack = function()
			return target
		end,
		CheckInteractDistance = interactCheck,
		Enum = {
			PlayerSwingType = { MainHand = 0, OffHand = 1, Ranged = 2 },
			EditModeSystem = { CooldownViewer = COOLDOWN_SYSTEM },
		},
		C_SwingTimer = {
			EnableRangeCheck = function(swingType, enable)
				assert(swingType == 0, "the strip only checks the main-hand swing")
				swingChecks[swingType] = enable
				enableCalls[#enableCalls + 1] = enable
			end,
			IsTargetWithinSwingRange = function(swingType)
				assert(swingType == 0, "melee reads the main-hand swing")
				if not (swingChecks[swingType] or mainHand.rangeCheck) then
					return nil
				end
				return swing
			end,
		},
		C_Spell = {
			IsSpellInRange = function(spell)
				-- "none" is the client giving no answer (nil), which a missing entry is not: that one is out of range.
				if answers[spell] == "none" then
					return nil
				end
				return answers[spell] == true
			end,
			GetSpellName = function(spell)
				return SPELL_NAMES[spell]
			end,
			GetSpellTexture = function(spell)
				return SPELL_ICONS[spell]
			end,
			GetSpellInfo = function(spell)
				local range = ranges[spell]
				if range then
					return { minRange = range[1], maxRange = range[2] }
				end
				return nil
			end,
		},
		IsPlayerSpell = function(spell)
			return knownSpells[spell] == true
		end,
		GetInventoryItemID = function()
			return item
		end,
		-- The main-hand slot's texture, which the game's Attack button draws: nil while the slot is empty.
		GetInventoryItemTexture = function(unit, slot)
			assert(unit == "player" and slot == 16, "Melee reads the player's main-hand slot")
			return mainHandTexture
		end,
		INVSLOT_MAINHAND = 16,
		INVSLOT_RANGED = 18,
		C_Item = {
			GetItemInfoInstant = function(id)
				if not id or not item then
					return nil
				end
				return id, "Weapon", "Ranged", "INVTYPE_RANGED", 0, itemClass, itemSubclass
			end,
		},
		C_Timer = {
			NewTicker = function(interval)
				local ticker = { interval = interval, cancelled = false }
				function ticker.Cancel()
					ticker.cancelled = true
				end
				table.insert(tickers, ticker)
				return ticker
			end,
		},
		SwingTimerMainHandFrame = not withoutTimers and mainHand or nil,
		SwingTimerRangedFrame = not withoutTimers and ranged or nil,
		GameFontNormal = "GameFontNormal",
		GameFontHighlightSmall = "GameFontHighlightSmall",
		UIParent = {
			GetEffectiveScale = function()
				return uiScale
			end,
			GetCenter = function()
				return 500, 400
			end,
		},
		EditModeManagerFrame = { registeredSystemFrames = { utility, essential } },
		CreateFrame = function()
			return strip
		end,
	}, { __index = _G })
	setfenv(CHUNK, env)("TweaksForever", ns)

	return {
		model = ns.RangeStrip,
		features = features,
		initializers = initializers,
		handlers = handlers,
		db = db,
		changed = function(key)
			settingChanged[key or "rangeStrip"]()
		end,
		setConflict = function(value)
			conflict = value
		end,
		strip = strip,
		uiParent = env.UIParent,
		textures = strip.textures,
		fontStrings = strip.fontStrings,
		mainHand = mainHand,
		ranged = ranged,
		essential = essential,
		utility = utility,
		enableCalls = enableCalls,
		tickers = tickers,
		interactCalls = function()
			return interactCalls
		end,
		setFollow = function(value)
			follow = value
		end,
		setInteract = function(value)
			interact = value
		end,
		setTarget = function(value)
			target = value
		end,
		setKnown = function(spell, value)
			knownSpells[spell] = value
		end,
		setRange = function(spell, minRange, maxRange)
			if minRange == nil or maxRange == nil then
				ranges[spell] = nil
			else
				ranges[spell] = { minRange, maxRange }
			end
		end,
		setSwing = function(value)
			swing = value
		end,
		setAnswer = function(spell, value)
			answers[spell] = value
		end,
		setRanged = function(id, subclass, classID)
			item, itemClass, itemSubclass = id, classID or 2, subclass
		end,
		setMainHand = function(texture)
			mainHandTexture = texture
		end,
		setUIScale = function(value)
			uiScale = value
		end,
	}
end

local function known(set)
	return function(spell)
		return set[spell] == true
	end
end

local function ids(reaches)
	local out = {}
	for _, reach in ipairs(reaches) do
		out[#out + 1] = table.concat(reach.spells, "+")
	end
	return table.concat(out, ",")
end

local function segments(harness)
	local out = {}
	for index = 2, #harness.fontStrings do
		local text = harness.fontStrings[index]
		if text.shown then
			out[#out + 1] = text
		end
	end
	table.sort(out, function(a, b)
		return (a.order or 0) < (b.order or 0)
	end)
	for index, text in ipairs(out) do
		out[index] = text.string
	end
	return out
end

local function joined(list)
	return table.concat(list, " | ")
end

-- The strip's shape: its width, the gap between segments, and an icon tile's own size and clear before the bar.
local WIDTH, SEGMENT_GAP, TILE, ICON_GAP = 240, 3, 17, 1
-- The segments without icons are 15 high, and the band label row under them is 20.
local PLAIN_SEGMENT, LABEL = 15, 20
-- The hunter's three segments, equal across the strip.
local SEGMENT_WIDTH = (WIDTH - 2 * SEGMENT_GAP) / 3

-- The nth shown segment's art, in the order the strip made it: background, fill, border, icon, its dimming and
-- the icon's frame.
local function art(harness, index)
	local first = (index - 1) * 6 + 1
	return {
		background = harness.textures[first],
		fill = harness.textures[first + 1],
		border = harness.textures[first + 2],
		icon = harness.textures[first + 3],
		dim = harness.textures[first + 4],
		iconFrame = harness.textures[first + 5],
	}
end

-- The hunter's harness answers the model's questions directly, before its frame is initialized: Auto Shot is a
-- reach and Raptor Strike a known melee spell.
local hunter = Load("HUNTER", { [75] = true, [2973] = true })
local M = hunter.model

-- The feature is off by default and lives on the Interface page, for every class.
local feature = hunter.features.rangeStrip
assert(feature.default == false and feature.category == "Interface", "off by default on the Interface page")
assert(feature.name == "Range strip", "named for every class")

-- Three options under it, all on by default: each segment's own icon, the band's name under the strip, and each
-- segment's name.
local icons, label = hunter.features.rangeStripIcons, hunter.features.rangeStripLabel
local names = hunter.features.rangeStripNames
assert(names and names.parent == "rangeStrip" and names.default == true, "segment names on by default, under the strip")
assert(icons and icons.parent == "rangeStrip" and icons.default == true, "icons on by default, under the strip")
assert(
	label and label.parent == "rangeStrip" and label.default == true,
	"the band label on by default, under the strip"
)

-- HUD Forever takes the strip (#802): the strip and each of its three options name it as a conflict.
for _, key in ipairs({ "rangeStrip", "rangeStripIcons", "rangeStripLabel", "rangeStripNames" }) do
	local named
	for _, entry in ipairs(hunter.features[key].conflicts or {}) do
		if entry.addon == "HUDForever" then
			named = entry
		end
	end
	assert(named and named.title == "HUD Forever", key .. " names HUD Forever")
end

-- Every class that fights at range has a reach of its own, from its reach spells or a shot in the ranged slot.
local CLASS_REACHES = {
	{ "WARRIOR", 100 },
	{ "ROGUE", 2480, true },
	{ "HUNTER", 75 },
	{ "DRUID", 5176 },
	{ "PALADIN", 20271 },
	{ "MAGE", 2136 },
	{ "PRIEST", 585 },
	{ "WARLOCK", 5782 },
	{ "SHAMAN", 8042 },
}
for _, shape in ipairs(CLASS_REACHES) do
	local class, spell, shot = shape[1], shape[2], shape[3]
	local reaches = M.Reaches(class, known({ [spell] = true }), shot and spell or nil)
	assert(ids(reaches) == tostring(spell), class .. " reaches with its spell")
end

-- Only spells the player has learned are reaches.
assert(ids(M.Reaches("MAGE", known({ [2136] = true }), nil)) == "2136", "only the known spell is a reach")

-- The ranged slot's item subclass names its shot; an armour item or an empty slot has none.
local SHOTS = { [2] = 2480, [3] = 7918, [18] = 7919, [16] = 2764 }
for subclass, shot in pairs(SHOTS) do
	assert(M.RangedWeapon(subclass) == shot, "subclass " .. subclass .. " names its shot")
end
assert(M.RangedWeapon(1) == nil and M.RangedWeapon(nil) == nil, "no shot for anything else")
hunter.setRanged(1000, 18, 2)
assert(M.EquippedRanged() == 7919, "a crossbow in the ranged slot")
hunter.setRanged(1000, 4, 4)
assert(M.EquippedRanged() == nil, "an armour item is no shot")
hunter.setRanged(nil)
assert(M.EquippedRanged() == nil, "an empty slot")

-- SpellRange reads the client's table and answers nothing for a spell it cannot describe.
local autoMin, autoMax = M.SpellRange(75)
assert(autoMin == 8 and autoMax == 35, "the client's Auto Shot range")
assert(M.SpellRange(999999) == nil, "no range for an unknown spell")

-- SpellTexture reads the client's icon for the segment it heads, and answers nothing for a spell it has no icon
-- for, so that segment keeps its whole width.
assert(M.SpellTexture(75) == SPELL_ICONS[75], "Auto Shot's own icon")
assert(M.SpellTexture(999999) == nil, "no icon for a spell the client does not know")

-- MainHandTexture reads the weapon in the main-hand slot, which heads Melee as the game's Attack button draws it.
-- An empty slot has no tile.
assert(M.MainHandTexture() == SWORD, "the main-hand weapon's icon heads Melee")
hunter.setMainHand(nil)
assert(M.MainHandTexture() == nil, "an empty main hand has no icon")
hunter.setMainHand(SWORD)

-- Melee reach is the game's own main-hand swing range, as its Main Hand timer reads it: true, false, or nil when the
-- client made no check. Raptor Strike and Attack answer true at every distance (#574) and decide nothing.
hunter.mainHand.rangeCheck = true
hunter.setSwing(true)
assert(M.Melee() == true, "in swing range is melee")
hunter.setSwing(false)
assert(M.Melee() == false, "out of swing range is not melee, whatever Raptor Strike says")
hunter.setSwing(nil)
assert(M.Melee() == nil, "no swing check decides nothing")
hunter.setSwing(true)

-- The client's own ranges decide order and merging: equal maxima are one segment named by the first spell in table
-- order, and a talent that extends one splits them.
local function maxima(map)
	return function(spell)
		local max = map[spell]
		if max then
			return 0, max
		end
	end
end

local priestKnown = known({ [585] = true, [8092] = true })
local mageKnown = known({ [2136] = true, [116] = true })
local merged = M.Reaches("PRIEST", priestKnown, nil, maxima({ [585] = 30, [8092] = 30 }))
assert(ids(merged) == "585+8092" and merged[1].spell == 585, "equal ranges are one segment, named by the first")
local split = M.Reaches("PRIEST", priestKnown, nil, maxima({ [585] = 30, [8092] = 36 }))
assert(ids(split) == "585,8092", "a talent that extends Mind Blast splits them")
assert(ids(M.Reaches("MAGE", mageKnown, nil, maxima({ [2136] = 20 }))) == "2136", "a spell with no range is left out")
assert(
	ids(M.Reaches("MAGE", mageKnown, nil, maxima({ [2136] = 20, [116] = 5 }))) == "2136",
	"a spell no further than melee is left out"
)

-- The band rule, by hand: melee wins, then the nearest reach that answers true, then the dead zone the 8-yard
-- check opens for a reach with a minimum, then Too far. A nil that could change the answer hides the band, and the
-- 8-yard check runs only when the other answers leave more than one band.
local function reach(key, min, max, check)
	return { key = key, min = min, max = max, check = check }
end

local function noInteract()
	error("the 8-yard check must not run")
end

local function interact(answer)
	return function()
		return answer
	end
end

do
	local fire = { reach("fireblast", 0, 20, true) }
	local charge = { reach("charge", 8, 25, false) }
	assert(table.concat(M.Bands(nil, fire, interact(true)), ",") == "melee,fireblast")
	assert(table.concat(M.Bands(nil, charge, interact(true)), ",") == "melee,dead")
	assert(table.concat(M.Bands(false, fire, noInteract), ",") == "fireblast")
	assert(table.concat(M.Bands(true, charge, noInteract), ",") == "melee")
	local contradictory = { reach("fireblast", 0, 20, true), reach("frostbolt", 0, 30, false) }
	assert(#M.Bands(false, contradictory, noInteract) == 0)
end

local function Band(melee, reaches, interactCheck, followCheck)
	local bands = M.Bands(melee, reaches, interactCheck, followCheck)
	return #bands == 1 and bands[1] or nil
end

assert(Band(true, { reach("autoshot", 8, 35, false) }, noInteract) == "melee", "melee wins")
assert(
	Band(
		false,
		{ reach("fireblast", 0, 20, false), reach("frostbolt", 0, 30, true), reach("fireball", 0, 35, true) },
		noInteract
	) == "frostbolt",
	"the nearest reach that answers true"
)
assert(
	Band(false, { reach("fireblast", 0, 20, nil), reach("frostbolt", 0, 30, true) }, interact(false)) == nil,
	"a nearer reach with no answer hides the band"
)
assert(
	Band(
		false,
		{ reach("fireblast", 0, 20, true), reach("frostbolt", 0, 30, nil), reach("fireball", 0, 35, true) },
		noInteract
	) == "fireblast",
	"a farther nil does not decide"
)

-- Model.Follow is the game's follow distance check (28 yards): nil when it cannot answer.
hunter.setFollow(false)
assert(M.Follow() == false, "past the follow distance")
hunter.setFollow(true)
assert(M.Follow() == true, "inside the follow distance")
hunter.setFollow(nil)
assert(M.Follow() == nil, "no follow answer")

local function follow(answer)
	return function()
		return answer
	end
end

-- Past the follow distance (28 yards) the target is beyond every reach shorter than that: Too far from a real answer,
-- where the interact check says nothing. A reach to 30 yards stays undecided until its own spell answers.
assert(
	Band(false, { reach("charge", 8, 25, false) }, interact(false), follow(false)) == "far",
	"past 28 yards, beyond Charge"
)
assert(
	Band(false, { reach("charge", 8, 25, false), reach("ranged", 8, 30, nil) }, interact(false), follow(false)) == nil,
	"28 to 30 yards may still be inside a shot's reach: undecided"
)
assert(
	Band(false, { reach("charge", 8, 25, false), reach("ranged", 8, 30, false) }, interact(false), follow(false))
		== "far",
	"the shot's own answer settles it: past 30 yards"
)
assert(
	Band(false, { reach("charge", 8, 25, false), reach("ranged", 8, 30, true) }, interact(false), follow(false))
		== "ranged",
	"the shot's own answer settles it: inside 30 yards"
)
assert(Band(false, { reach("charge", 8, 25, false) }, interact(false), follow(nil)) == nil, "no follow answer")
assert(Band(false, { reach("charge", 8, 25, false) }, interact(false), follow(true)) == nil, "inside 28 yards: unknown")

-- The dead zone needs a shown reach with a minimum range and the game's own 8-yard answer.
local warriorReaches = { reach("charge", 8, 25, false), reach("ranged", 8, 30, false) }
assert(Band(false, warriorReaches, interact(true)) == "dead", "a minimum range and a target inside 8 yards")
-- The interact check only bounds a target from above. A false answer is a centre distance of 9.9 yards or more, and
-- the reaches' own ranges are edge to edge, so it puts no floor under the target's distance: dead zone and Too far
-- both fit, and the strip names neither.
assert(Band(false, warriorReaches, interact(false)) == nil, "no interact answer to say inside, so no band")
assert(Band(false, { reach("judgement", 0, 10, false) }, noInteract) == "far", "no minimum range, so no dead zone")
assert(Band(false, warriorReaches, interact(nil)) == nil, "the 8-yard check answered nothing")
assert(Band(nil, { reach("charge", 8, 25, false) }, interact(true)) == nil, "melee unknown leaves the gap unclaimed")
-- Out of combat the swing range has no answer; the ranged bands still light, and a reach the target is beyond rules
-- melee out.
assert(Band(nil, { reach("autoshot", 8, 35, true) }, noInteract) == "autoshot", "Auto Shot lights with melee unknown")
assert(Band(nil, { reach("autoshot", 8, 35, false) }, interact(false)) == nil, "beyond Auto Shot or inside it: unknown")
assert(Band(nil, { reach("autoshot", 8, 35, false) }, interact(nil)) == nil, "no 8-yard answer, melee undecided")
assert(Band(nil, { reach("frostbolt", 0, 30, false) }, noInteract) == "far", "beyond a reach with no minimum")
assert(
	Band(nil, { reach("frostbolt", 0, 30, nil) }, interact(true)) == nil,
	"no reach answered false, so melee stays undecided"
)
-- The interact check reaches past 8 yards, so it alone cannot say an unanswered 8-yard minimum is out of reach.
assert(
	Band(false, { reach("feralcharge", 8, 25, false), reach("wrath", 0, 30, nil) }, interact(true)) == "wrath",
	"inside the interact check and out of melee, a spell reaching from 0 to 30 yards reaches"
)
assert(
	Band(false, { reach("charge", 8, 25, nil), reach("ranged", 8, 30, false) }, interact(true)) == "dead",
	"a false 8 to 30 reach inside the interact check puts the target inside 8 yards, inside Charge's minimum too"
)

assert(
	Band(false, { reach("autoshot", 8, 35, nil) }, interact(true)) == nil,
	"a single unanswered positive-minimum reach leaves the band unknown"
)
assert(
	Band(false, { reach("charge", 8, 25, nil), reach("autoshot", 8, 35, nil) }, interact(true)) == nil,
	"multiple unanswered positive-minimum reaches leave the band unknown"
)
assert(
	Band(false, { reach("charge", 8, 25, nil), reach("autoshot", 10, 35, nil) }, interact(true)) == nil,
	"different positive minima do not resolve unanswered reaches"
)
assert(
	Band(false, { reach("charge", 8, 25, false), reach("autoshot", 8, 35, nil) }, interact(true)) == "dead",
	"a false reach sharing the unanswered one's minimum puts the target inside both"
)

-- Answers no distance fits (Fire Blast in range, Frostbolt with the longer reach not) break the yard model, so the
-- band is hidden rather than guessed.
assert(
	Band(false, { reach("fireblast", 0, 20, true), reach("frostbolt", 0, 30, false) }, interact(nil)) == nil,
	"contradicting answers name no band"
)

-- The band rule over every reach set, every distance and every pattern of unanswered checks. The target stands at a
-- distance; melee reaches 5 yards, the interact check answers true inside the client's radius (8 or 9.9 here, the two
-- ends the strip allows for) measured between centres, which lie the two units' combat reaches (0, 3 or 10 yards
-- here) beyond the edge distance every other range uses, and each reach answers inside its own range. Any answer may
-- be missing (the swing check is off, a spell or the interact check may say nothing). The rule must never name a
-- wrong band, and must name the band whenever the answers leave only one band possible: a missing answer hides only
-- the bands it could change.
local function TrueBand(distance, reaches)
	if distance <= 5 then
		return "melee"
	end
	local nearest, inside
	for _, r in ipairs(reaches) do
		if distance >= r.min and distance <= r.max and (not nearest or r.max < nearest.max) then
			nearest = r
		end
		inside = inside or distance < r.min
	end
	if nearest then
		return nearest.key
	end
	return inside and "dead" or "far"
end

local function Within(distance, r)
	return distance >= r.min and distance <= r.max
end

-- Shapes the client gives a reach, one for each edge the solver compares: no minimum and a maximum at the duel
-- distance (10), at the follow distance's neighbour (30), an 8-yard minimum with a maximum before and past 28, and a
-- 10-yard minimum.
local SHAPES = { { 0, 10 }, { 0, 30 }, { 8, 25 }, { 8, 35 }, { 10, 35 } }
local reachSets = { {} }
for a = 1, #SHAPES do
	reachSets[#reachSets + 1] = { a }
	for b = a + 1, #SHAPES do
		reachSets[#reachSets + 1] = { a, b }
		for c = b + 1, #SHAPES do
			reachSets[#reachSets + 1] = { a, b, c }
		end
	end
end

local function Kept(mask, flag, value)
	if math.floor(mask / flag) % 2 == 0 then
		return value
	end
end

-- Each answer is one base-3 digit, including an explicit digit for nil.
local function AnswerDigit(answer)
	return answer == nil and 0 or (answer and 1 or 2)
end

local nearAnswer, farAnswer
local function CaseInteract()
	return nearAnswer
end
local function CaseFollow()
	return farAnswer
end

local function Failure(set, case, bands, reason)
	local answers = { tostring(case.melee), tostring(case.near), tostring(case.far) }
	for i = 1, #set do
		answers[#answers + 1] = tostring(case.checks[i])
	end
	return string.format(
		"reaches %s near %.1f yd (%s): got %s, %s",
		table.concat(set, ","),
		case.at,
		table.concat(answers, ","),
		table.concat(bands, ","),
		reason
	)
end

local result, possible, reported = {}, {}, {}
for _, set in ipairs(reachSets) do
	local reaches = {}
	for i, shape in ipairs(set) do
		reaches[i] = reach("r" .. shape, SHAPES[shape][1], SHAPES[shape][2], nil)
	end
	local n = #reaches
	-- This samples only each edge, the point between two edges and one past the last. That stands for every distance
	-- because nothing here changes between edges: each answer and TrueBand compare the distance only against 5, the
	-- interact radius and the reach edges, all of them in `edges`. A 0.01-yard walk from 0 to 60 yards gives the same
	-- 769 distinct answer sets with the same bands (PR #613).
	local edges = { 0, 5, 8, 9.9, 10, 28 }
	for _, r in ipairs(reaches) do
		edges[#edges + 1] = r.min
		edges[#edges + 1] = r.max
	end
	table.sort(edges)
	local samples = {}
	for i, edge in ipairs(edges) do
		samples[#samples + 1] = edge
		samples[#samples + 1] = edges[i + 1] and (edge + edges[i + 1]) / 2 or edge + 1
	end
	-- Each distinct set of answers once, with every band a target giving those answers can stand in.
	local cases, order, checks = {}, {}, {}
	local maskCount = 2 ^ (n + 3)
	local sampleAnswers = {}
	for sample, distance in ipairs(samples) do
		local answers = {
			melee = distance <= 5,
			insideInteract = distance < 10,
			far = distance <= 28,
			band = TrueBand(distance, reaches),
		}
		for i, r in ipairs(reaches) do
			answers[i] = Within(distance, r)
		end
		sampleAnswers[sample] = answers
		-- What the interact check can answer at this edge distance. Its radius lies from 8 to 9.9 yards and it measures
		-- between centres, 0 to 10 yards beyond the edge distance: true is possible only inside 9.9 yards (radius 9.9,
		-- no reach), and false always is (the largest reach pushes any distance past 9.9).
		local nears = distance < 9.9 and { true, false } or { false }
		for _, nearValue in ipairs(nears) do
			-- Bit 0 drops melee, bit 1 the interact check, bit 2 the follow check, bit i + 2 reach i.
			for mask = 0, maskCount - 1 do
				local melee, near = Kept(mask, 1, answers.melee), Kept(mask, 2, nearValue)
				-- The follow check is modelled as measuring the edge distance, which the strip assumes for it: measured
				-- between centres, a large target would answer false inside 28 yards of edge distance.
				local far = Kept(mask, 4, answers.far)
				local key = (AnswerDigit(melee) * 3 + AnswerDigit(near)) * 3 + AnswerDigit(far)
				local flag = 8
				for i = 1, n do
					checks[i] = Kept(mask, flag, answers[i])
					key = key * 3 + AnswerDigit(checks[i])
					flag = flag * 2
				end
				local case = cases[key]
				if not case then
					case = { melee = melee, near = near, far = far, checks = checks, bands = {}, at = distance }
					cases[key] = case
					order[#order + 1] = key
					checks = {}
				end
				case.bands[answers.band] = true
			end
		end
	end
	for _, key in ipairs(order) do
		local case = cases[key]
		for i = 1, n do
			reaches[i].check = case.checks[i]
		end
		-- A true interact answer puts the target inside 10 yards. A false one gives no bound on edge distance.
		local only, count = nil, 0
		for band in pairs(possible) do
			possible[band] = nil
		end
		for _, answers in ipairs(sampleAnswers) do
			local agrees = (case.melee == nil or case.melee == answers.melee)
				and (case.near ~= true or answers.insideInteract)
				and (case.far == nil or case.far == answers.far)
			for i = 1, n do
				agrees = agrees and (case.checks[i] == nil or case.checks[i] == answers[i])
			end
			if agrees then
				local band = answers.band
				if not possible[band] then
					possible[band], count, only = true, count + 1, band
				end
			end
		end
		nearAnswer, farAnswer = case.near, case.far
		local bands = M.Bands(case.melee, reaches, CaseInteract, CaseFollow, result)
		for band in pairs(reported) do
			reported[band] = nil
		end
		for _, band in ipairs(bands) do
			if not possible[band] then
				error(Failure(set, case, bands, "impossible band " .. band))
			end
			if reported[band] then
				error(Failure(set, case, bands, "duplicate band " .. band))
			end
			reported[band] = true
		end
		if #bands ~= count then
			error(Failure(set, case, bands, "expected " .. count .. " possible bands"))
		end
		for band in pairs(case.bands) do
			if not reported[band] then
				error(Failure(set, case, bands, "missing real band " .. band))
			end
		end
		assert((#bands == 1 and bands[1] == only) == (count == 1), "only a confirmed band is named")
	end
end

-- A hunter's strip: Melee, the Dead zone its Auto Shot minimum leaves, then Auto Shot.
hunter.initializers[1]()
for _, event in ipairs({
	"PLAYER_TARGET_CHANGED",
	"PLAYER_EQUIPMENT_CHANGED",
	"SPELLS_CHANGED",
	"CHARACTER_POINTS_CHANGED",
	"PLAYER_LEVEL_UP",
	"PLAYER_TALENT_UPDATE",
}) do
	assert(hunter.handlers[event], event .. " is handled")
end
assert(not hunter.strip.shown, "off at login")
assert(hunter.mainHand.scripts.OnShow and hunter.mainHand.scripts.OnHide and hunter.mainHand.scripts.OnSizeChanged)
assert(hunter.ranged.scripts.OnShow and hunter.ranged.scripts.OnHide and hunter.ranged.scripts.OnSizeChanged)

-- Off by default (#701), and a profile still holding the old default that earlier releases saved gets the new one.
assert(hunter.features.rangeStrip.default == false, "the range strip starts off")
assert(hunter.features.rangeStrip.formerDefault == true, "the saved old default is revised once")
hunter.db.rangeStrip = true
hunter.db.rangeStripIcons, hunter.db.rangeStripLabel, hunter.db.rangeStripNames = true, true, true
hunter.setSwing(true)
hunter.changed()
assert(hunter.strip.shown, "on, the strip shows")
-- The game stacks its timers, so the strip docks under the lowest one: the Ranged timer, whose bottom is lower.
assert(hunter.strip.points[1][2] == hunter.ranged, "docked under the timer lowest on screen")
assert(hunter.strip.points[1][3] == "BOTTOMLEFT" and hunter.strip.points[1][5] == -6, "6 below the timer")
assert(hunter.strip.points[2][3] == "BOTTOMRIGHT", "the strip takes the timer's width")
assert(joined(segments(hunter)) == "Melee | Dead zone | Auto Shot", "hunter's three segments")
assert(hunter.fontStrings[1].string == "Melee", "the band label")
-- The band label is its own row under the segments, so it stays clear of the timers above.
assert(
	hunter.fontStrings[1].points[1][1] == "BOTTOMLEFT" and hunter.fontStrings[1].points[1][2] == hunter.strip,
	"the band label sits under the segments"
)
-- Segment art is made in segment order: Melee, Dead zone, Auto Shot, six textures each.
assert(art(hunter, 1).fill.shown and not art(hunter, 2).fill.shown and not art(hunter, 3).fill.shown, "only Melee lit")
assert(
	#hunter.tickers == 1 and hunter.tickers[1].interval == 0.2,
	"a ticker runs while the strip shows, Melee included"
)
assert(hunter.interactCalls() == 0, "no 8-yard check while a reach answers")

-- Icons on: a spell segment leads with its spell's icon, a square tile of the segment's height, and its bar
-- starts 1 after the tile. Melee heads with the equipped weapon's icon, Auto Shot with its own, and Dead zone has
-- no attack, so it keeps its whole width.
assert(hunter.strip.height == LABEL + TILE, "the label row under the 17-high segments")
local meleeArt, deadArt, shotArt = art(hunter, 1), art(hunter, 2), art(hunter, 3)
assert(meleeArt.icon.shown and meleeArt.icon.file == SWORD, "Melee leads with the main-hand weapon's icon")
assert(
	meleeArt.icon.width == TILE and meleeArt.icon.height == TILE and meleeArt.icon.points[1][4] == 0,
	"a square tile at the segment's left"
)
assert(meleeArt.background.points[1][4] == TILE + ICON_GAP, "Melee's bar starts after its tile")
assert(shotArt.icon.shown and shotArt.icon.file == SPELL_ICONS[75], "Auto Shot leads with its own icon")
assert(
	not deadArt.icon.shown and deadArt.background.points[1][4] == SEGMENT_WIDTH + SEGMENT_GAP,
	"Dead zone keeps its width"
)
assert(not meleeArt.dim.shown and shotArt.dim.shown, "only the unlit segment's icon is dimmed")
assert(
	shotArt.background.points[2][4] - shotArt.background.points[1][4] == SEGMENT_WIDTH - TILE - ICON_GAP,
	"the bar takes the rest of the segment"
)
-- The segments sit at the strip's top, one tile high; the name is given the bar's height and both anchors, so the
-- glyphs centre on the bar.
assert(
	meleeArt.background.points[1][5] == 0 and meleeArt.background.points[2][5] == LABEL,
	"the segments take the strip's top, above the label row"
)
local meleeName = hunter.fontStrings[2]
assert(
	meleeName.points[1][1] == "TOPLEFT"
		and meleeName.points[1][2] == meleeArt.background
		and meleeName.points[1][4] == 3
		and meleeName.points[2][1] == "BOTTOMRIGHT"
		and meleeName.points[2][2] == meleeArt.background
		and meleeName.points[2][4] == -3,
	"the name spans its bar's height, 3 clear on either side"
)
assert(meleeName.justifyV == "MIDDLE", "the name is centred vertically on the bar")

-- The other shown timer is lowest now, and the strip follows it.
hunter.mainHand.bottom, hunter.ranged.bottom = 100, 400
hunter.changed()
assert(hunter.strip.points[1][2] == hunter.mainHand, "the lower timer takes the strip")

-- Auto Shot reaches: its band is named by the spell while the ticker keeps running.
hunter.setSwing(false)
hunter.setAnswer(75, true)
hunter.changed()
assert(hunter.fontStrings[1].string == "Auto Shot", "the reach that answers names the band")
assert(art(hunter, 3).fill.shown and not art(hunter, 1).fill.shown, "only the spell band is lit")
assert(#hunter.tickers == 1 and not hunter.tickers[1].cancelled, "the ticker keeps running in a spell band")
hunter.setSwing(true)
hunter.changed()
assert(
	hunter.fontStrings[1].string == "Melee" and not hunter.tickers[1].cancelled,
	"the ticker runs in Melee too, which no event reports"
)

-- Out of reach but inside 8 yards: the Dead zone. Beyond it: Too far. With no 8-yard answer: no label at all.
hunter.setSwing(false)
hunter.setAnswer(75, false)
hunter.setInteract(true)
hunter.changed()
assert(hunter.fontStrings[1].string == "Dead zone" and art(hunter, 2).fill.shown, "a target inside 8 yards")
-- Beyond the interact check the target may still be in the dead zone or Too far. Only the dead zone has a fill.
hunter.setInteract(false)
hunter.changed()
assert(not hunter.fontStrings[1].shown, "no label when the interact check says only that it is not inside 10 yards")
assert(not art(hunter, 1).fill.shown and not art(hunter, 3).fill.shown)
assert(art(hunter, 2).fill.shown and art(hunter, 2).fill.colour[4] == 0.35)
hunter.setInteract(nil)
hunter.changed()
assert(not hunter.fontStrings[1].shown, "no label when the 8-yard check answered nothing")

-- No attackable target hides the strip and stops the ticker.
hunter.setTarget(false)
hunter.changed()
assert(not hunter.strip.shown and hunter.tickers[1].cancelled, "no strip and no ticker without a target")

-- An attackable target still gets a strip when the timers have never been placed.
hunter.setTarget(true)
hunter.mainHand.shown, hunter.ranged.shown = false, false
hunter.mainHand.numPoints, hunter.ranged.numPoints = 0, 0
hunter.mainHand.bottom, hunter.ranged.bottom = 0, nil
hunter.changed()
assert(hunter.strip.shown, "the strip shows with hidden swing timers")
assert(hunter.strip.points[1][2] == hunter.uiParent, "hidden, unplaced timers use the screen fallback")
assert(hunter.strip.points[1][3] == "CENTER" and #hunter.strip.points == 1, "a single screen-relative anchor")
assert(hunter.strip:GetWidth() == 240, "the fallback takes a hidden timer's width (#698)")
local fallbackAnchor = hunter.strip.points[1]
hunter.mainHand.width = 280
hunter.mainHand.scripts.OnSizeChanged()
assert(hunter.strip:GetWidth() == 280, "the fallback tracks hidden timer resizes")
assert(hunter.strip.points[1] == fallbackAnchor, "a width-only resize keeps the fallback anchor")
hunter.mainHand.width = 240
hunter.mainHand.scripts.OnSizeChanged()

-- The fallback spot keeps clear of a cooldown row below it (#702): the strip's 37-high body (17 segments and the
-- 20-high label) would reach down to 213 from its top at 400 - 150 = 250, over a row whose top is at 245, so it sits
-- 6 above that row instead, its top at 245 + 6 + 37 = 288.
hunter.essential.shown = true
hunter.changed()
assert(hunter.strip.points[1][3] == "CENTER" and hunter.strip.points[1][5] == 288 - 400, "the strip clears the row")
hunter.utility.shown = true
hunter.changed()
assert(hunter.strip.points[1][5] == 328 - 400, "a second pass clears the row above the first")
hunter.utility.shown = false

-- In the row's own scale its top is half as high on screen, under the strip's bottom: the default spot stands.
hunter.essential.scale = 0.5
hunter.changed()
assert(hunter.strip.points[1][5] == -150, "a row below the strip leaves the fallback spot")
-- A row off to the side leaves it as well.
hunter.essential.scale, hunter.essential.left, hunter.essential.right = 1, 700, 900
hunter.changed()
assert(hunter.strip.points[1][5] == -150, "a row beside the strip leaves the fallback spot")
hunter.essential.left, hunter.essential.right, hunter.essential.shown = 400, 600, false
hunter.changed()
assert(hunter.strip.points[1][5] == -150, "a hidden row leaves the fallback spot")

-- A shown timer without a resolved position cannot displace the fallback.
hunter.mainHand.shown = true
hunter.changed()
assert(hunter.strip.points[1][2] == hunter.uiParent, "a shown but unplaced timer also uses the fallback")

-- A point without resolved geometry still uses the fallback.
hunter.mainHand.numPoints, hunter.mainHand.bottom = 1, nil
hunter.changed()
assert(hunter.strip.points[1][2] == hunter.uiParent, "an unresolved timer uses the fallback")

-- A placed timer at zero wins over a lower, hidden timer.
hunter.mainHand.bottom = 0
hunter.ranged.numPoints, hunter.ranged.bottom = 1, -20
hunter.changed()
assert(hunter.strip.points[1][2] == hunter.mainHand, "the shown, placed timer is the anchor")
hunter.mainHand.shown = false
hunter.changed()
assert(hunter.strip.points[1][2] == hunter.uiParent, "hiding the last placed timer restores the fallback")

-- With a timer again the strip takes its timer's scale and starts a fresh ticker.
hunter.ranged.shown = true
hunter.ranged.scale = 0.7
hunter.setUIScale(0.5)
hunter.setSwing(true)
hunter.changed()
assert(hunter.strip.shown and math.abs(hunter.strip.scale - 1.4) < 1e-9, "the strip takes its timer's scale")
assert(#hunter.tickers == 2 and not hunter.tickers[2].cancelled, "shown again, a new ticker starts")
hunter.ranged.shown = false
hunter.ranged.scripts.OnHide()
assert(
	hunter.strip.points[1][2] == hunter.uiParent and math.abs(hunter.strip.scale - hunter.mainHand.scale / 0.5) < 1e-9,
	"the fallback keeps a hidden timer's scale (#698)"
)
hunter.ranged.shown = true
hunter.ranged.scripts.OnShow()
assert(hunter.strip:GetWidth() == 240, "docking restores the timer width")

-- The band label off: no label and no 20-unit row, so the segments fill the strip and it still docks 6 below the
-- timer, while the tiles keep their height.
hunter.db.rangeStripLabel = false
hunter.changed("rangeStripLabel")
assert(not hunter.fontStrings[1].shown, "no band label")
assert(hunter.strip.height == TILE, "the label row is gone")
assert(art(hunter, 1).background.points[1][5] == 0, "the segments take the strip's top")
assert(hunter.strip.points[1][5] == -6, "still 6 below the timer")
hunter.db.rangeStripLabel = true
hunter.changed("rangeStripLabel")
assert(hunter.fontStrings[1].shown and hunter.strip.height == LABEL + TILE, "the label row comes back")

-- Icons off: 15-high segments with no tile, so each bar takes its whole segment, and changing the option lays the
-- strip out at once.
hunter.db.rangeStripIcons = false
hunter.changed("rangeStripIcons")
assert(not art(hunter, 1).icon.shown and not art(hunter, 3).icon.shown, "no tiles with icons off")
assert(hunter.strip.height == LABEL + PLAIN_SEGMENT, "15-high segments without icons")
assert(
	art(hunter, 1).background.points[1][4] == 0
		and art(hunter, 3).background.points[1][4] == 2 * (SEGMENT_WIDTH + SEGMENT_GAP),
	"each bar takes its whole segment"
)
hunter.db.rangeStripIcons = true
hunter.changed("rangeStripIcons")
assert(art(hunter, 1).icon.shown and art(hunter, 1).background.points[1][4] == TILE + ICON_GAP, "the tiles come back")

-- Bars only (#699): icons, band label and segment names all off leave no text and no tiles, at once.
local function anyText()
	for _, text in ipairs(hunter.fontStrings) do
		if text.shown then
			return true
		end
	end
	return false
end
assert(anyText(), "names and label show by default")
hunter.db.rangeStripIcons, hunter.db.rangeStripLabel, hunter.db.rangeStripNames = false, false, false
hunter.changed("rangeStripNames")
assert(not anyText(), "bars only: no segment names and no band label")
assert(not art(hunter, 1).icon.shown and art(hunter, 1).background.shown, "bars only: segments without tiles")
hunter.db.rangeStripIcons, hunter.db.rangeStripLabel, hunter.db.rangeStripNames = true, true, true
hunter.changed("rangeStripNames")
assert(anyText() and art(hunter, 1).icon.shown, "names, label and tiles come back")

-- A new main-hand weapon: PLAYER_EQUIPMENT_CHANGED re-reads the slot and lays the strip out again, so Melee's tile
-- carries the new weapon at once. An empty slot leaves Melee without a tile, taking its whole width as any segment
-- with no icon does.
hunter.setMainHand(AXE)
hunter.handlers.PLAYER_EQUIPMENT_CHANGED()
assert(art(hunter, 1).icon.shown and art(hunter, 1).icon.file == AXE, "the swapped weapon's icon heads Melee")
assert(art(hunter, 1).background.points[1][4] == TILE + ICON_GAP, "Melee's bar still starts after its tile")
hunter.setMainHand(nil)
hunter.handlers.PLAYER_EQUIPMENT_CHANGED()
assert(not art(hunter, 1).icon.shown, "unarmed, Melee has no tile")
assert(art(hunter, 1).background.points[1][4] == 0, "unarmed, Melee's bar takes its whole segment")
assert(art(hunter, 3).icon.shown, "Auto Shot keeps its own tile")
hunter.setMainHand(SWORD)
hunter.handlers.PLAYER_EQUIPMENT_CHANGED()
assert(art(hunter, 1).icon.file == SWORD, "the weapon is back")

hunter.setKnown(75, false)
hunter.handlers.SPELLS_CHANGED()
assert(not hunter.strip.shown, "no strip with nothing beyond Melee")
assert(hunter.tickers[2].cancelled, "hiding the strip stops the ticker")

-- The mage's reaches, near to far, and no gap: the game's own bands name the nearest reach.
local mage = Load("MAGE", { [2136] = true, [116] = true, [133] = true })
mage.initializers[1]()
mage.db.rangeStrip = true
mage.db.rangeStripIcons, mage.db.rangeStripLabel = true, true
-- Within 20 yards every reach answers true, as the client does.
mage.setAnswer(2136, true)
mage.setAnswer(116, true)
mage.setAnswer(133, true)
mage.changed()
assert(joined(segments(mage)) == "Melee | Fire Blast | Frostbolt | Fireball", "the mage's reaches near to far")
assert(mage.fontStrings[1].string == "Fire Blast", "the nearest reach names the band")

mage.setSwing(nil)
mage.handlers.PLAYER_TARGET_CHANGED()
for index = 1, 2 do
	local segment = art(mage, index)
	assert(segment.fill.shown and segment.fill.colour[4] == 0.35, "possible range has a faint fill")
	assert(not segment.dim.shown, "possible range has a bright icon")
	assert(mage.fontStrings[index + 1].colour[1] == 1, "possible range has bright text")
end
assert(not art(mage, 3).fill.shown and not art(mage, 4).fill.shown, "only possible ranges have fills")
assert(not mage.fontStrings[1].shown, "ambiguous range has no band label")
-- When every segment is possible, the strip has no highlight or label.
mage.setInteract(nil)
mage.setFollow(nil)
for _, spell in ipairs({ 2136, 116, 133 }) do
	mage.setAnswer(spell, "none")
end
mage.handlers.PLAYER_TARGET_CHANGED()
mage.strip.scripts.OnSizeChanged()
for index = 1, 4 do
	local segment = art(mage, index)
	assert(not segment.fill.shown and segment.dim.shown, "all possible ranges stay unlit")
	assert(mage.fontStrings[index + 1].colour[1] == 0.5, "unlit ranges have grey text")
end
assert(not mage.fontStrings[1].shown, "no answers leave the label hidden")
for _, spell in ipairs({ 2136, 116, 133 }) do
	mage.setAnswer(spell, true)
end
mage.setSwing(false)
mage.handlers.PLAYER_TARGET_CHANGED()
assert(not art(mage, 1).fill.shown and art(mage, 1).dim.shown, "melee is ruled out")
assert(art(mage, 2).fill.colour[4] == 1, "the confirmed band is fully lit again")
assert(mage.fontStrings[1].shown and mage.fontStrings[1].string == "Fire Blast", "the confirmed band is named")

-- Improved Fire Blast (+15 yards) moves Fire Blast past Frostbolt, level with Fireball: the two are one segment,
-- and CHARACTER_POINTS_CHANGED rebuilds the strip from the client's ranges and lays the narrower row out again.
mage.setRange(2136, 0, 35)
-- Between 30 and 35 yards: Frostbolt falls short, the talented Fire Blast and Fireball reach.
mage.setAnswer(116, false)
mage.handlers.CHARACTER_POINTS_CHANGED()
assert(joined(segments(mage)) == "Melee | Frostbolt | Fire Blast", "a talent reorders and merges the mage strip")
assert(mage.fontStrings[1].string == "Fire Blast", "the talented reach still names the band")
assert(
	mage.fontStrings[2].points[1][4] == 3 and mage.fontStrings[2].points[2][4] == -3,
	"the narrower row is laid out again, each name 3 clear inside its bar"
)

-- A spell the client has not loaded yet answers no name: the strip leaves that reach out, then reads it again on the
-- next update, so it comes back without waiting for another spell or talent event.
local fireBlast = SPELL_NAMES[2136]
SPELL_NAMES[2136] = nil
mage.handlers.SPELLS_CHANGED()
assert(not joined(segments(mage)):find("Fire Blast", 1, true), "an unloaded spell has no segment yet")
SPELL_NAMES[2136] = fireBlast
mage.handlers.PLAYER_TARGET_CHANGED()
assert(joined(segments(mage)):find("Fire Blast", 1, true), "the next update reads the loaded spell again")

-- A warrior with a target, out of combat and with the game's swing timers hidden, in every band. The client answers
-- the swing range only for a swing type with a check enabled; the game's own timer enables it only while it shows, so
-- the strip asks for its own while it shows and gives it back when it hides.
local warrior = Load("WARRIOR", { [100] = true, [20252] = true })
SPELL_NAMES[100], SPELL_NAMES[20252] = "Charge", "Intercept"
SPELL_ICONS[100], SPELL_ICONS[20252] = 132184, 132307
warrior.initializers[1]()
warrior.db.rangeStrip = true
warrior.db.rangeStripIcons, warrior.db.rangeStripLabel = true, true
warrior.mainHand.shown, warrior.ranged.shown = false, false
-- Charge and Intercept share one range: Melee | Dead zone | Charge.
warrior.setSwing(true)
warrior.changed()
assert(warrior.strip.shown, "out of combat, the strip shows with an attackable target")
assert(warrior.enableCalls[1] == true, "the strip enables the main-hand swing range check itself")
assert(warrior.fontStrings[1].string == "Melee", "in melee reach the swing answers")
local function bandOf(h)
	h.changed()
	return h.fontStrings[1].shown and h.fontStrings[1].string or nil
end
-- Melee false, Charge in range: its band.
warrior.setSwing(false)
warrior.setAnswer(100, true)
assert(bandOf(warrior) == "Charge", "8 to 25 yards: Charge reaches")
-- Melee false, Charge out, interact true: inside the minimum range.
warrior.setAnswer(100, false)
warrior.setInteract(true)
assert(bandOf(warrior) == "Dead zone", "5 to 8 yards: the dead zone")
-- Melee false, Charge out, interact false: Charge's minimum or beyond its maximum, and the game cannot say which.
warrior.setInteract(false)
assert(bandOf(warrior) == nil, "past 25 yards or inside 8 behind a large target: the strip cannot tell")
-- The follow check says past 28 yards: beyond Charge's 25, a real answer for Too far.
warrior.setFollow(false)
assert(bandOf(warrior) == "Too far", "past 28 yards: Too far, so the player sees Charge cannot reach")
warrior.setFollow(nil)
-- No Charge answer at all (the client gave none): nothing is named from it.
warrior.setAnswer(100, "none")
warrior.setInteract(true)
assert(bandOf(warrior) == nil, "no answer for Charge: no band")
-- Hiding gives the check back, once.
warrior.setTarget(false)
warrior.changed()
assert(not warrior.strip.shown and warrior.enableCalls[#warrior.enableCalls] == false, "the check is given back")
local calls = #warrior.enableCalls
warrior.changed()
assert(#warrior.enableCalls == calls, "hidden, nothing more is toggled")

-- The game's own timer checking the range already: the strip leaves it alone, and never turns it off.
local checked = Load("WARRIOR", { [100] = true })
checked.initializers[1]()
checked.db.rangeStrip = true
checked.mainHand.rangeCheck = true
checked.setSwing(false)
checked.setAnswer(100, true)
checked.changed()
assert(checked.strip.shown and #checked.enableCalls == 0, "the game's own check is left as it is")
checked.setTarget(false)
checked.changed()
assert(#checked.enableCalls == 0, "and is not turned off when the strip hides")

-- HUD Forever takes the strip (#802): loaded, the conflict stands it down, so even with the setting on it never
-- shows, starts no ticker and asks the client for no swing check.
local range = Load("HUNTER", { [75] = true })
range.setConflict(true)
range.initializers[1]()
range.db.rangeStrip = true
range.changed()
assert(not range.strip.shown, "the strip stays hidden while HUD Forever is loaded")
assert(#range.tickers == 0, "no ticker starts")
assert(#range.enableCalls == 0, "no swing check is enabled")
range.handlers.PLAYER_TARGET_CHANGED()
assert(not range.strip.shown, "target changes leave it hidden")

-- With no swing timer frame to take a width from, the strip falls back to the game's modern Edit Mode preset bar:
-- the Width slider's 213 minimum plus the 213 it stores at that preset, 426 (#805).
local alone = Load("HUNTER", { [75] = true }, true)
alone.initializers[1]()
alone.db.rangeStrip = true
alone.setAnswer(75, true)
alone.changed()
assert(alone.strip.shown, "a hunter's strip shows with no swing timer frame")
assert(alone.strip.points[1][2] == alone.uiParent, "with no timer it takes the screen fallback spot")
assert(alone.strip:GetWidth() == 426, "the fallback is the preset bar's 426, not the Width slider's 213")

print("rangestrip: ok")
