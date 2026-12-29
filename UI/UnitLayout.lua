---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- Prevent unit frame overlap: keeps the game's unit frames from overlapping. The player and pet frames hold their
-- place; when any other unit frame overlaps one already placed, or runs off the screen, it moves to the nearest free
-- spot beside it with the saved gap. Frames that do not conflict are left alone. Everything is read and placed out of
-- combat only. Only anchors are changed (ClearAllPoints and SetPoint on the frames), never Blizzard's methods or
-- fields, and nothing runs between events: a layout pass happens on the game's own layout events, and does nothing
-- while off.

local L = ns.L

local KEY = "preventOverlap"
local GAP = "unitFrameGap"
local DEFAULT_GAP = 8
-- This feature was the separate addon Unit Layout Forever. While that addon is loaded it lays the frames out itself,
-- so this one stands down.
local OLD_ADDON = { addon = "UnitLayoutForever", title = "Unit Layout Forever" }

ns.Feature({
	key = KEY,
	category = "Interface",
	section = "Bars and alerts",
	name = "Prevent unit frame overlap",
	tooltip = "Moves overlapping unit frames apart with a small gap. "
		.. "The player and pet frames stay where the game puts them.",
	default = false,
	conflicts = { OLD_ADDON },
})

ns.Feature({
	key = GAP,
	category = "Interface",
	section = "Bars and alerts",
	name = "Gap",
	tooltip = "Space in pixels left between frames that overlap, from 0 to 40.",
	default = DEFAULT_GAP,
	parent = KEY,
	slider = { min = 0, max = 40, step = 1, format = L["%d px"] },
})

local EPS = 0.05

-- Original anchor points for each frame this session has moved, with the points it was moved to. Blizzard keeps its
-- Edit Mode anchors in the client; restoring them gives the next layout pass the same starting positions the game
-- would use.
---@type table<Frame, { original: any[], applied: any[] }>
local moved = {}
local editing = false

---@param frame Frame
---@return any[]
local function Points(frame)
	if ns.isRetail and not ns.Usable(frame) then
		return {}
	end
	local points = {}
	for index = 1, frame:GetNumPoints() do
		local point, relativeTo, relativePoint, x, y = frame:GetPoint(index)
		if ns.isRetail and not ns.ReadableArgs(point, relativeTo, relativePoint, x, y) then
			return {}
		end
		points[index] = { point, relativeTo, relativePoint, x, y }
	end
	return points
end

---@param a any[]
---@param b any[]
---@return boolean
local function SamePoints(a, b)
	if #a ~= #b then
		return false
	end
	for index = 1, #a do
		for field = 1, 5 do
			if a[index][field] ~= b[index][field] then
				return false
			end
		end
	end
	return true
end

-- Puts a frame we moved back on its own anchors, unless something else has moved it since.
---@param frame Frame
local function Restore(frame)
	local record = moved[frame]
	moved[frame] = nil
	local current = Points(frame)
	if not record or (ns.isRetail and #current == 0) or not SamePoints(current, record.applied) then
		return
	end
	frame:ClearAllPoints()
	for _, point in ipairs(record.original) do
		frame:SetPoint(point[1], point[2], point[3], point[4], point[5])
	end
end

local function RestoreAll()
	for frame in pairs(moved) do
		Restore(frame)
	end
end

---@param frame Frame
---@return ULRect?
local function FrameRect(frame)
	if type(frame) ~= "table" and type(frame) ~= "userdata" then
		return nil
	end
	if ns.isRetail and not ns.Usable(frame) then
		return nil
	end
	local ok, left, bottom, width, height = pcall(frame.GetScaledRect, frame)
	if ns.isRetail and not ns.ReadableArgs(left, bottom, width, height) then
		return nil
	end
	if not ok or type(left) ~= "number" or type(bottom) ~= "number" or width <= 0 or height <= 0 then
		return nil
	end
	return { left = left, bottom = bottom, width = width, height = height }
end

---@param items ULItem[]
---@param key string
---@param frame Frame?
---@param options { fixed?: boolean, child?: Frame? }?
local function Add(items, key, frame, options)
	if not frame then
		return
	end
	local main = FrameRect(frame)
	if not main then
		return
	end
	local rects = { main }
	local child = options and options.child
	if child then
		local extra = FrameRect(child)
		if extra then
			rects[#rects + 1] = extra
		end
	end
	items[#items + 1] = {
		key = key,
		frame = frame,
		fixed = options and options.fixed,
		main = main,
		rects = rects,
	}
end

-- The game's unit frames in priority order: fixed anchors first, then the frames that move out of their way. Every
-- anchored frame is planned, shown or not, so a frame that appears later already has a spot clear of the others.
---@return ULItem[]
local function Items()
	local items = {}
	Add(items, "player", PlayerFrame, { fixed = true })
	Add(items, "pet", PetFrame, { fixed = true })
	Add(items, "target", TargetFrame, { child = TargetFrameToT })
	Add(items, "focus", FocusFrame, { child = FocusFrameToT })
	Add(items, "party", PartyFrame)
	Add(items, "boss", BossTargetFrameContainer)
	return items
end

---@param frame Frame
---@param left number
---@param bottom number
---@param uiLeft number
---@param uiBottom number
local function Place(frame, left, bottom, uiLeft, uiBottom)
	-- SetPoint offsets are in the frame's own scaled units: a frame at scale 2 moves twice as far as its offset.
	local scale = frame:GetEffectiveScale()
	if scale <= 0 then
		scale = 1
	end
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (left - uiLeft) / scale, (bottom - uiBottom) / scale)
end

-- Re-plan the unit frames now, or as soon as combat or Edit Mode lets it run. With the feature off, the frames this
-- session moved go back to the game's anchors and nothing more happens.
local function Update()
	if editing or InCombatLockdown() then
		return
	end
	local active = ns.Active(KEY)
	if not active and next(moved) == nil then
		return
	end
	RestoreAll()
	if not active then
		return
	end
	local items = Items()
	if #items == 0 then
		return
	end
	local uiLeft, uiBottom = 0, 0
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	local scaledLeft, scaledBottom, scaledWidth, scaledHeight = UIParent:GetScaledRect()
	if type(scaledWidth) == "number" and type(scaledHeight) == "number" then
		uiLeft, uiBottom = scaledLeft or 0, scaledBottom or 0
		width, height = scaledWidth, scaledHeight
	end
	local gap = math.max(0, math.min(40, tonumber(ns.db[GAP]) or DEFAULT_GAP))
	local plan = ns.UnitLayoutPlacement.Plan(items, width, height, gap)
	for _, placement in ipairs(plan) do
		local item = placement.item
		local dx = placement.left - item.main.left
		local dy = placement.bottom - item.main.bottom
		if not item.fixed and (math.abs(dx) > EPS or math.abs(dy) > EPS) then
			local frame = item.frame
			local original = Points(frame)
			if not ns.isRetail or #original > 0 then
				Place(frame, placement.left, placement.bottom, uiLeft, uiBottom)
				moved[frame] = { original = original, applied = Points(frame) }
			end
		end
	end
end

ns.Init(function()
	-- Unit Layout Forever's saved settings load only while it is installed. The first login that finds them carries its
	-- two choices over, once, so they still hold after that addon is removed.
	local old = UnitLayoutForeverDB
	if type(old) == "table" and not ns.db.unitLayoutMigrated then
		ns.db[KEY] = old.enabled ~= false
		if type(old.gap) == "number" then
			ns.db[GAP] = old.gap
		end
		ns.db.unitLayoutMigrated = true
	end
	ns.OnSettingChanged(KEY, Update)
	ns.OnSettingChanged(GAP, Update)
	Update()
end)

for _, event in ipairs({
	"PLAYER_ENTERING_WORLD",
	"DISPLAY_SIZE_CHANGED",
	"UI_SCALE_CHANGED",
	"GROUP_ROSTER_UPDATE",
	"PLAYER_TARGET_CHANGED",
	"PLAYER_FOCUS_CHANGED",
	"INSTANCE_ENCOUNTER_ENGAGE_UNIT",
	"PLAYER_REGEN_ENABLED",
	"EDIT_MODE_LAYOUTS_UPDATED",
}) do
	ns.On(event, Update)
end

-- Edit Mode starts from the game's own anchors, and the layout runs again when it closes.
EventRegistry:RegisterCallback("EditMode.Enter", function()
	editing = true
	if not InCombatLockdown() then
		RestoreAll()
	end
end)
EventRegistry:RegisterCallback("EditMode.Exit", function()
	editing = false
	Update()
end)
