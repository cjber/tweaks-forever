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
	tooltip = "Saves up to 200 lines per docked chat window for this character, skipping lines the game keeps private. "
		.. "After a reload or login, the newest lines that fit appear above the divider.",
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

-- The save limit also applies to larger buffers. Standard chat windows have 128 slots including the divider.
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

-- Retail's ChatFrameUtil.RefreshMaskedChatFrame revisits these events when settings or docking change.
-- Battle.net names can also be masked on outgoing whispers.
local messageMasks = {
	CHAT_MSG_WHISPER = "whisperMessageMasking",
	CHAT_MSG_BN_WHISPER = "whisperMessageMasking",
	CHAT_MSG_PARTY = "groupMessageMasking",
	CHAT_MSG_PARTY_LEADER = "groupMessageMasking",
	CHAT_MSG_RAID = "groupMessageMasking",
	CHAT_MSG_RAID_LEADER = "groupMessageMasking",
	CHAT_MSG_RAID_WARNING = "groupMessageMasking",
}

-- RefreshMaskedChatFrame changes the displayed text but keeps the argument table. Only lines we
-- restored have a previously saved copy. Never take the hidden body from a live message's arguments.
local restored = setmetatable({}, { __mode = "k" })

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
	-- An empty event marks a known plain line. Older saves lack the field.
	local function Capture(...)
		if not Chat.ReadableLine(...) then
			return
		end
		local text, r, g, b, _, _, _, event, args = ...
		if IsDivider(mark, text, r, g, b) or (event ~= nil and type(event) ~= "string") then
			return
		end
		if restored[args] then
			lines[#lines + 1] = restored[args]
			return
		end
		local lineID = args and ns.Readable(args[11])
		local line = { text = text, r = r, g = g, b = b, time = lineID and stamps[lineID] or now }
		if ns.isRetail then
			line.event = event or ""
			-- GetMaskedMessageDisplayText exempts the local player's own group messages.
			if
				messageMasks[event] == "groupMessageMasking"
				and args
				and args[12]
				and args[12] == ns.Readable(UnitGUID("player"))
			then
				line.event = ""
			end
		end
		lines[#lines + 1] = line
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

-- Saved text can contain links, names and message text in one string. Hide the entire line when any
-- applicable mask is on. A line without a source event could be either a whisper or a group message.
local function Masked(frame, event)
	local function Enabled(setting)
		return ns.Readable(ChatFrameUtil.IsMaskingEnabled(setting, frame)) ~= false
	end
	if not event and (Enabled("whisperMessageMasking") or Enabled("groupMessageMasking")) then
		return true
	end
	if messageMasks[event] and Enabled(messageMasks[event]) then
		return true
	end
	if not event or event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM" then
		return Enabled("battleTagNameMasking") or Enabled("realIDNameMasking") or Enabled("playerBattleTagNameMasking")
	end
	return false
end

local function Backfill(frame, line)
	local event = line.event
	if not ns.isRetail or (event and not messageMasks[event] and event ~= "CHAT_MSG_BN_WHISPER_INFORM") then
		frame:BackFillMessage(line.text, line.r, line.g, line.b)
		return
	end
	-- RefreshMaskedChatFrame calls the formatter with the destination frame. Use its Battle.net refresh
	-- path for unclassified lines too, retaining their stricter policy across subsequent reloads.
	local function Format(_, _, destination)
		if not ns.Usable(destination) or Masked(destination, event) then
			return "*****"
		end
		return line.text
	end
	local text = Format(nil, true, frame)
	local args = { text }
	restored[args] = line
	frame:BackFillMessage(text, line.r, line.g, line.b, nil, nil, nil, event or "CHAT_MSG_BN_WHISPER", args, Format)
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
		local text = type(line) == "table" and ns.Readable(line.text)
		if
			type(text) == "string"
			and ns.ReadableArgs(line.r, line.g, line.b, line.event, line.time)
			and (line.event == nil or type(line.event) == "string")
			and not IsDivider(mark, text, line.r, line.g, line.b)
		then
			if not started then
				frame:BackFillMessage(mark .. L["Before your /reload"], DIVIDER_GREY, DIVIDER_GREY, DIVIDER_GREY)
				started = true
			end
			Backfill(frame, line)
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
