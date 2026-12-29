---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- Secret values. The client can hand an addon a value it may hold but not read: a unit's GUID or name in some
-- combat and instance states. Keep this file free of other addon state so the pattern copies across the Forever
-- addons as is.

-- FrameScriptDocumentation distinguishes holding a table from permission to index it.
-- Check access to the value itself before even inspecting its type.
local function Accessible(value)
	if canaccessvalue and not canaccessvalue(value) then
		return false
	end
	if canaccesstable and type(value) == "table" then
		return canaccesstable(value)
	end
	return true
end

---@generic T
---@param value T
---@return T?
function ns.Readable(value)
	if not Accessible(value) then
		return nil
	end
	return value
end

-- An event or chat filter can carry a public message with a private sender or line ID.
-- Keep nil arguments in place and leave the entire line to the client if any part is secret.
function ns.ReadableArgs(...)
	for index = 1, select("#", ...) do
		if not Accessible((select(index, ...))) then
			return false
		end
	end
	return true
end

function ns.ChatRestricted()
	return ns.Readable(C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Chat)) ~= false
end

-- Direct whisper events and message filters share the same chat permissions.
function ns.ReadableChat(...)
	return not ns.ChatRestricted() and ns.ReadableArgs(...)
end

-- Whether a tooltip may be read and drawn on: false for nil and for one the client marks forbidden (a secure
-- tooltip), which raises on any method call. Every tooltip hook checks it first (tools/lint_secret.py).
---@param frame? Frame
---@return boolean
function ns.Usable(frame)
	if not ns.Readable(frame) or not frame then
		return false
	end
	return not frame.IsForbidden or ns.Readable(frame:IsForbidden()) == false
end
