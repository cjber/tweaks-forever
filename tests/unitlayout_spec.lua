-- UI/UnitLayoutPlacement.lua: frames that overlap or run off screen move to the nearest free spot with the gap, frames
-- that fit stay put, fixed frames hold their place, and frames with attached children move as one footprint.
-- UI/UnitLayout.lua: off by default, stands down for Unit Layout Forever, and carries its settings over once.
-- tests/sim/unit_layout_scenario.lua runs the layout itself on frames.
local function Load(file, ns, env)
	env = setmetatable(env or {}, { __index = _G })
	setfenv(assert(loadfile(file)), env)("TweaksForever", ns)
end

local geometry = {}
Load("UI/UnitLayoutPlacement.lua", geometry)
local P = assert(geometry.UnitLayoutPlacement)

local function rect(left, bottom, width, height)
	return { left = left, bottom = bottom, width = width, height = height }
end

local function item(key, main, options)
	options = options or {}
	local rects = { main }
	for _, extra in ipairs(options.extras or {}) do
		rects[#rects + 1] = extra
	end
	return { key = key, frame = {}, fixed = options.fixed, main = main, rects = rects }
end

local function placedRects(plan)
	local out = {}
	for index, spot in ipairs(plan) do
		local itemInPlan = spot.item
		local dx, dy = spot.left - itemInPlan.main.left, spot.bottom - itemInPlan.main.bottom
		local rects = {}
		for r, source in ipairs(itemInPlan.rects) do
			rects[r] = rect(source.left + dx, source.bottom + dy, source.width, source.height)
		end
		out[index] = { key = itemInPlan.key, rects = rects }
	end
	return out
end

local function assertApart(plan, label, gap, screenWidth, screenHeight)
	local footprints = placedRects(plan)
	for a = 1, #footprints do
		for b = a + 1, #footprints do
			for _, ra in ipairs(footprints[a].rects) do
				for _, rb in ipairs(footprints[b].rects) do
					assert(
						not P.Overlaps(ra, rb),
						label .. ": " .. footprints[a].key .. " overlaps " .. footprints[b].key
					)
				end
			end
		end
	end
	if gap then
		-- Each moved frame sits beside a placed frame with at least the gap between their main rectangles.
		for index, placement in ipairs(plan) do
			local main = footprints[index].rects[1]
			local moved = placement.item.main.left ~= placement.left or placement.item.main.bottom ~= placement.bottom
			if moved then
				local adjacent = false
				for other = 1, #footprints do
					if other ~= index then
						local m = footprints[other].rects[1]
						local dx = math.max(m.left - (main.left + main.width), main.left - (m.left + m.width))
						local dy = math.max(m.bottom - (main.bottom + main.height), main.bottom - (m.bottom + m.height))
						if math.abs(dx - gap) < 0.1 or math.abs(dy - gap) < 0.1 then
							adjacent = true
						end
					end
				end
				assert(adjacent, label .. ": moved frame " .. placement.item.key .. " is not gap-adjacent to anything")
			end
		end
	end
	for index, placement in ipairs(plan) do
		for _, r in ipairs(footprints[index].rects) do
			assert(
				r.left >= -0.1 and r.bottom >= -0.1,
				label .. ": " .. placement.item.key .. " runs off the left or bottom"
			)
			assert(
				r.left + r.width <= screenWidth + 0.1 and r.bottom + r.height <= screenHeight + 0.1,
				label .. ": " .. placement.item.key .. " runs off the right or top"
			)
		end
	end
end

-- Nothing overlaps: every frame keeps its place, without any move.
do
	local items = {
		item("player", rect(100, 200, 232, 100), { fixed = true }),
		item("target", rect(400, 200, 232, 100)),
		item("focus", rect(400, 320, 232, 100)),
	}
	local plan = P.Plan(items, 1366, 768, 8)
	for index, placement in ipairs(plan) do
		assert(placement.left == placement.item.main.left, "unmoved left " .. index)
		assert(placement.bottom == placement.item.main.bottom, "unmoved bottom " .. index)
	end
	assertApart(plan, "already apart", nil, 1366, 768)
end

-- A target frame barely overlapping the player moves to the nearest free spot beside it, with the gap.
do
	local items = {
		item("player", rect(100, 200, 232, 100), { fixed = true }),
		item("target", rect(330, 200, 232, 100)),
	}
	local plan = P.Plan(items, 1366, 768, 8)
	assert(plan[1].left == 100 and plan[1].bottom == 200, "the player frame stays put")
	assert(plan[2].left == 340, "target moves just right of the player: " .. tostring(plan[2].left))
	assert(plan[2].bottom == 200, "target stays level with the player")
	assertApart(plan, "near overlap", 8, 1366, 768)
end

-- A frame that runs off the screen comes back on screen.
do
	local plan = P.Plan({ item("focus", rect(1300, 100, 232, 100)) }, 1366, 768, 8)
	assert(plan[1].left == 1134, "focus is clamped to the right screen edge: " .. tostring(plan[1].left))
	assertApart(plan, "off screen", nil, 1366, 768)
end

-- Fixed frames never move, and every later overlapping frame finds a spot of its own.
do
	local items = {
		item("player", rect(100, 200, 232, 100), { fixed = true }),
		item("pet", rect(140, 150, 120, 49), { fixed = true }),
		item("target", rect(100, 200, 232, 100)),
		item("focus", rect(100, 200, 232, 100)),
		item("party", rect(100, 200, 120, 190)),
		item("boss", rect(100, 200, 180, 100)),
	}
	local plan = P.Plan(items, 1366, 768, 10)
	assert(plan[1].left == 100 and plan[1].bottom == 200, "player stays")
	assert(plan[2].left == 140 and plan[2].bottom == 150, "pet stays")
	assertApart(plan, "several overlaps", 10, 1366, 768)
end

-- A target of target attached to the target moves with it, and the whole footprint stays apart.
do
	local items = {
		item("player", rect(0, 0, 100, 100), { fixed = true }),
		item("target", rect(200, 0, 100, 100), { extras = { rect(90, 50, 40, 40) } }),
	}
	local plan = P.Plan(items, 500, 300, 8)
	assert(plan[2].left ~= 200 or plan[2].bottom ~= 0, "the target moves for its attached child")
	assertApart(plan, "attached child", nil, 500, 300)
end

-- One gap value changes where a moved frame lands.
do
	local function targetLeft(gap)
		local items = {
			item("player", rect(100, 200, 232, 100), { fixed = true }),
			item("target", rect(331, 200, 232, 100)),
		}
		return P.Plan(items, 1366, 768, gap)[2].left
	end
	assert(targetLeft(0) == 332, "gap 0 touches the player")
	assert(targetLeft(20) == 352, "gap 20 leaves 20 pixels")
	assert(targetLeft(40) == 372, "gap 40 leaves 40 pixels")
end

-- The feature: off by default, standing down for the old addon, and a one-time carry-over of its two settings.
local function Feature(old, db)
	local features, inits = {}, {}
	local ns = {
		db = db or {},
		L = setmetatable({}, {
			__index = function(_, key)
				return key
			end,
		}),
		UnitLayoutPlacement = P,
		Feature = function(feature)
			features[feature.key] = feature
		end,
		Init = function(fn)
			inits[#inits + 1] = fn
		end,
		Active = function()
			return false
		end,
		OnSettingChanged = function() end,
		On = function() end,
	}
	Load("UI/UnitLayout.lua", ns, {
		UnitLayoutForeverDB = old,
		EventRegistry = { RegisterCallback = function() end },
		InCombatLockdown = function()
			return false
		end,
	})
	for _, fn in ipairs(inits) do
		fn()
	end
	return features, ns.db
end

local features, db = Feature(nil)
local overlap, gap = features.preventOverlap, features.unitFrameGap
assert(overlap.default == false, "off until the player turns it on")
assert(overlap.conflicts[1].addon == "UnitLayoutForever", "stands down while the old addon is loaded")
assert(gap.parent == "preventOverlap" and gap.default == 8, "the gap hangs under the switch, 8 pixels")
assert(gap.slider.min == 0 and gap.slider.max == 40 and gap.slider.step == 1 and gap.slider.format == "%d px")
assert(db.unitLayoutMigrated == nil, "nothing changes without the old addon's save")

db = select(2, Feature({ enabled = true, gap = 20 }))
assert(db.preventOverlap == true and db.unitFrameGap == 20 and db.unitLayoutMigrated, "the old settings carry over")
db = select(2, Feature({ enabled = false }))
assert(db.preventOverlap == false and db.unitFrameGap == nil and db.unitLayoutMigrated, "its off switch carries over")
db = select(2, Feature({}, {}))
assert(db.preventOverlap == true, "a save without the flag counts as on, as the old addon read it")
db = select(
	2,
	Feature({ enabled = false, gap = 20 }, { preventOverlap = true, unitFrameGap = 12, unitLayoutMigrated = true })
)
assert(db.preventOverlap == true and db.unitFrameGap == 12, "carried over only once")
print("unitlayout: ok")
