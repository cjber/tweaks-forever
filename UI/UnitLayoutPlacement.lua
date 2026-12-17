---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- Pure geometry for keeping unit frames apart (Prevent unit frame overlap, UI/UnitLayout.lua). A frame footprint is its
-- main rectangle plus any rectangles that stay attached to it (target of target, focus target).
-- Positions are UIParent-spaced left and bottom coordinates.

---@class ULRect
---@field left number
---@field bottom number
---@field width number
---@field height number

---@class ULItem
---@field key string
---@field frame Frame
---@field fixed? boolean
---@field main ULRect
---@field rects ULRect[]

---@class ULFootprint
---@field key string
---@field rects ULRect[]

---@class ULPlacement
---@field item ULItem
---@field left number
---@field bottom number

---@class ULPlacementModule
local Placement = {}

local EPS = 0.01

---@param a ULRect
---@param b ULRect
---@return boolean
local function Overlaps(a, b)
	local width = math.min(a.left + a.width, b.left + b.width) - math.max(a.left, b.left)
	local height = math.min(a.bottom + a.height, b.bottom + b.height) - math.max(a.bottom, b.bottom)
	return width > EPS and height > EPS
end

---@param rect ULRect
---@param dx number
---@param dy number
---@return ULRect
local function Shift(rect, dx, dy)
	return { left = rect.left + dx, bottom = rect.bottom + dy, width = rect.width, height = rect.height }
end

---@param item ULItem
---@param left number
---@param bottom number
---@param placed ULFootprint[]
---@param screenWidth number
---@param screenHeight number
---@return boolean
local function Fits(item, left, bottom, placed, screenWidth, screenHeight)
	local dx, dy = left - item.main.left, bottom - item.main.bottom
	for _, rect in ipairs(item.rects) do
		local moved = Shift(rect, dx, dy)
		if
			moved.left < -EPS
			or moved.bottom < -EPS
			or moved.left + moved.width > screenWidth + EPS
			or moved.bottom + moved.height > screenHeight + EPS
		then
			return false
		end
		for _, other in ipairs(placed) do
			for _, otherRect in ipairs(other.rects) do
				if Overlaps(moved, otherRect) then
					return false
				end
			end
		end
	end
	return true
end

---@param value number
---@param minimum number
---@param maximum number
---@return number
local function Clamp(value, minimum, maximum)
	if maximum < minimum then
		return minimum
	end
	return math.max(minimum, math.min(maximum, value))
end

---@param item ULItem
---@param placed ULFootprint[]
---@param screenWidth number
---@param screenHeight number
---@param gap number
---@return number, number
local function NearestSpot(item, placed, screenWidth, screenHeight, gap)
	local base = item.main
	if Fits(item, base.left, base.bottom, placed, screenWidth, screenHeight) then
		return base.left, base.bottom
	end

	-- Keeps the closest free spot to where the frame started, the first tried on a tie. Nothing is stored or sorted: a
	-- full screen is searched on every target change.
	local best, bestLeft, bestBottom
	local function Try(left, bottom)
		local distance = (left - base.left) ^ 2 + (bottom - base.bottom) ^ 2
		if (not best or distance < best) and Fits(item, left, bottom, placed, screenWidth, screenHeight) then
			best, bestLeft, bestBottom = distance, left, bottom
		end
	end

	-- Candidate spots sit alongside every rectangle already placed, with the gap, and at the frame's own clamped
	-- position, so a moved frame stays compact beside the others.
	local width, height = base.width, base.height
	for _, other in ipairs(placed) do
		for _, rect in ipairs(other.rects) do
			local right = rect.left + rect.width
			local top = rect.bottom + rect.height
			local yAligns = { rect.bottom, top - height, rect.bottom + (rect.height - height) / 2 }
			local xAligns = { rect.left, right - width, rect.left + (rect.width - width) / 2 }
			for _, y in ipairs(yAligns) do
				Try(right + gap, y)
				Try(rect.left - gap - width, y)
			end
			for _, x in ipairs(xAligns) do
				Try(x, top + gap)
				Try(x, rect.bottom - gap - height)
			end
		end
	end
	local maxLeft, maxBottom = math.max(0, screenWidth - width), math.max(0, screenHeight - height)
	Try(Clamp(base.left, 0, maxLeft), Clamp(base.bottom, 0, maxBottom))

	-- A crowded screen can need a spot no edge lines up with. Search the whole screen on a coarse grid, so a frame
	-- still lands somewhere free and on screen.
	if not best then
		local step = math.max(16, gap + 8)
		for x = 0, maxLeft, step do
			for y = 0, maxBottom, step do
				Try(x, y)
			end
		end
	end
	return bestLeft or base.left, bestBottom or base.bottom
end

-- Plan a spot for every item in priority order. Fixed items hold their place and every later item avoids them.
---@param items ULItem[]
---@param screenWidth number
---@param screenHeight number
---@param gap number
---@return ULPlacement[]
function Placement.Plan(items, screenWidth, screenHeight, gap)
	local placed = {}
	local result = {}
	for _, item in ipairs(items) do
		local left, bottom
		if item.fixed then
			left, bottom = item.main.left, item.main.bottom
		else
			left, bottom = NearestSpot(item, placed, screenWidth, screenHeight, gap)
		end
		result[#result + 1] = { item = item, left = left, bottom = bottom }
		local dx, dy = left - item.main.left, bottom - item.main.bottom
		local rects = {}
		for index, rect in ipairs(item.rects) do
			rects[index] = Shift(rect, dx, dy)
		end
		placed[#placed + 1] = { key = item.key, rects = rects }
	end
	return result
end

-- Whether two rectangles overlap, for specs and the layout report.
---@param a ULRect
---@param b ULRect
---@return boolean
function Placement.Overlaps(a, b)
	return Overlaps(a, b)
end

ns.UnitLayoutPlacement = Placement
