---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end
local L = ns.L
local KEY = "chatHistory"
local Chat = ns.Chat

ns.Feature({
	key = KEY,
	category = "Chat",
	section = "Messages",
	name = "Chat history after a reload",
	tooltip = "The last 200 lines of each chat window come back after a reload or logging out, above a Before your "
		.. "/reload line. Kept for this character only, and lines the game keeps secret are left out.",
	default = false,
	conflicts = {
		Chat.NATTER_FOREVER,
		{ addon = "Prat-3.0" },
		{ addon = "Chattynator" },
	},
})

---@class TFChatHistory
local Model = {}
ns.ChatHistory = Model

-- Two screens of chat, about what a player reads after a reload. Older lines make the saved variable grow without
-- showing anything a player would scroll back to.
local CAP = 200

-- [line ID] = when the client showed it, for the saved line's time. The client does not expose its own message
-- timestamp through GetMessageInfo.
---@type table<any, number>
local stamps = {}
local stamped = 0

-- BackFillMessage puts the divider in the message buffer. The atlas and colour identify it
-- even when the player saved the line in another language.
local DIVIDER_GREY = 0.5

function Model.Divider()
	-- art-ok: Blizzard_Communities draws its date line at 165 by 8 with three texels of padding
	return CreateAtlasMarkup("communities-chat-date-line", 165, 8, 0, 3)
end

local function IsDivider(mark, text, r, g, b)
	return r == DIVIDER_GREY and g == DIVIDER_GREY and b == DIVIDER_GREY and text:sub(1, #mark) == mark
end

-- The newest `CAP` lines, oldest first.
---@param lines TFChatHistoryLine[]
---@return TFChatHistoryLine[]
function Model.Keep(lines)
	if #lines <= CAP then
		return lines
	end
	local kept = {}
	for index = #lines - CAP + 1, #lines do
		kept[#kept + 1] = lines[index]
	end
	return kept
end

-- The lines a frame holds now, oldest first, skipping a line that is or contains a secret value and keeping its
-- colours and the time it arrived.
---@param frame ScrollingMessageFrame
---@return TFChatHistoryLine[]? nil when the frame cannot be captured
function Model.Read(frame)
	if ns.ChatRestricted() or not ns.Usable(frame) then
		return nil
	end
	if not (frame.GetNumMessages and frame.GetMessageInfo) then
		if ns.isRetail then
			return nil
		end
		return {}
	end
	local lines = {}
	local now = time and time() or 0
	local mark = Model.Divider() .. " "
	local function Capture(...)
		if not Chat.ReadableLine(...) then
			return
		end
		local text, r, g, b, _, _, _, _, args = ...
		if not IsDivider(mark, text, r, g, b) then
			local lineID = args and ns.Readable(args[11])
			lines[#lines + 1] = { text = text, r = r, g = g, b = b, time = lineID and stamps[lineID] or now }
		end
	end
	for index = 1, frame:GetNumMessages() do
		Capture(frame:GetMessageInfo(index))
	end
	return Model.Keep(lines)
end

-- Save the docked frames now. PLAYER_LOGOUT is the last point the frames still hold their lines, on /reload as well
-- as on logging out, and saved variables are written after it.
function Model.Save()
	if not ns.Active(KEY) then
		return
	end
	local db = TweaksForeverCharDB
	if type(db) ~= "table" then
		return
	end
	db.chatHistory = db.chatHistory or {}
	for _, frame in ipairs(Chat.Docked()) do
		local lines = Model.Read(frame)
		local name = lines and Chat.Name(frame)
		if name and lines then
			db.chatHistory[name] = #lines > 0 and lines or nil
		end
	end
	stamps, stamped = {}, 0
end

-- Replay the saved lines above what the client already printed. BackFillMessage puts each line above the frame's
-- current lines, so the divider goes in first and the saved lines after it, newest first: the oldest saved line ends
-- up at the top, then the newest saved line, then the divider, then the login and current-session lines below.
---@param frame ScrollingMessageFrame
---@param lines TFChatHistoryLine[]
function Model.Show(frame, lines)
	local mark = Model.Divider() .. " "
	local started = false
	for index = #lines, 1, -1 do
		local line = ns.Readable(lines[index])
		local text = line and ns.Readable(line.text)
		if
			type(text) == "string"
			and ns.ReadableArgs(line.r, line.g, line.b)
			and not IsDivider(mark, text, line.r, line.g, line.b)
		then
			if not started then
				frame:BackFillMessage(mark .. L["Before your /reload"], DIVIDER_GREY, DIVIDER_GREY, DIVIDER_GREY)
				started = true
			end
			frame:BackFillMessage(text, line.r, line.g, line.b)
		end
	end
end

local replayed = false

-- Once per login, after the client has built its chat frames, put each docked frame's saved lines back.
function Model.Replay()
	if replayed then
		return
	end
	replayed = true
	local db = type(TweaksForeverCharDB) == "table" and TweaksForeverCharDB.chatHistory
	if not ns.db[KEY] then
		if type(TweaksForeverCharDB) == "table" then
			TweaksForeverCharDB.chatHistory = nil
		end
		return
	end
	if not ns.Active(KEY) then
		return
	end
	if type(db) ~= "table" then
		return
	end
	for _, frame in ipairs(Chat.Docked()) do
		local name = Chat.Name(frame)
		local lines = name and db[name]
		if type(lines) == "table" and #lines > 0 then
			ns.core.SafeCall("chat history", Model.Show, frame, lines)
		end
	end
end

-- Note when a line arrived, keyed by the client's line ID. The callback changes nothing.
local function Stamp(_, _, ...)
	if not ns.Active(KEY) then
		return
	end
	local lineID = ns.Readable((select(11, ...)))
	if lineID and lineID ~= 0 then
		if stamped >= 2000 then
			stamps, stamped = {}, 0
		end
		stamps[lineID] = time and time() or GetTime()
		stamped = stamped + 1
	end
end

ns.On("PLAYER_LOGOUT", Model.Save)
ns.On("PLAYER_ENTERING_WORLD", function()
	if C_Timer and C_Timer.After then
		C_Timer.After(0, Model.Replay)
	else
		Model.Replay()
	end
end)
ns.OnSettingChanged(KEY, function()
	if not ns.db[KEY] and type(TweaksForeverCharDB) == "table" then
		TweaksForeverCharDB.chatHistory = nil
	end
end)

ns.Init(function()
	Chat.Filter(Chat.TEXT_EVENTS, Stamp)
end)
