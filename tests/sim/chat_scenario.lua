-- luacheck: read globals scenario ADDON
local options = { addons = dofile("tests/forever_core.lua").addons() }

-- ChatInfoDocumentation gives incoming and outgoing whispers the same payload.
local function WhisperArgs(text, partner, lineID, guid)
	return text, partner, "", "", "", "", 0, 0, "", 0, lineID, guid, 0, false, false, false, false, {}
end

scenario("chat history has one divider across reloads", options, function(sim)
	sim:loadBlizzard("Blizzard_ChatFrameBase")
	sim:login({ savedVariables = { TweaksForeverDB = { chatHistory = true } } })
	for session = 1, 2 do
		sim.G.ChatFrame1:AddMessage("session " .. session, 1, 1, 1)
		sim:event("PLAYER_LOGOUT")
		sim:expectNoErrors(ADDON)
		sim = sim:reload()
		local frame = sim.G.ChatFrame1
		local dividers = 0
		for index = 1, frame:GetNumMessages() do
			if frame:GetMessageInfo(index):find("Before your /reload", 1, true) then
				dividers = dividers + 1
			end
		end
		assert(dividers == 1, "reload " .. session .. " has " .. dividers .. " dividers")
		for index = 1, session do
			local text = frame:GetMessageInfo(index)
			assert(text == "session " .. index, "line " .. index .. " is " .. tostring(text))
		end
		assert(frame:GetMessageInfo(session + 1):find("Before your /reload", 1, true), "divider follows history")
		sim:expectNoErrors(ADDON)
	end
end)

scenario("chat tabs count only whispers delivered to their partner", options, function(sim)
	sim:loadBlizzard("Blizzard_ChatFrameBase")
	sim:login({ savedVariables = { TweaksForeverDB = { chatWhisperUnread = true } } })
	local G = sim.G
	-- The simulator lacks the natives that persist font size, message groups and dock order.
	G.SetChatWindowSize = function(_, size)
		assert(type(size) == "number")
	end
	G.AddChatWindowMessages = function(_, group)
		assert(group == "WHISPER")
	end
	G.SetChatWindowDocked = function(_, index)
		assert(type(index) == "number")
	end
	local frame = G.FCF_OpenTemporaryWindow("WHISPER", "Thrall")
	local tab = G[frame:GetName() .. "Tab"]
	local function Receive(sender, id)
		frame:MessageEventHandler("CHAT_MSG_WHISPER", WhisperArgs("hello", sender, id, "Player-" .. id))
	end
	Receive("Thrall", 1)
	assert(tab:GetText() == "Thrall (1)", "a matching whisper counts")
	Receive("Jaina", 2)
	assert(frame:GetNumMessages() == 1, "the client only delivered Thrall's whisper")
	assert(tab:GetText() == "Thrall (1)", "another partner's whisper did not count")
end)

scenario("chat events count only readable whispers outside restrictions", options, function(sim)
	local G = sim.G
	local restricted = false
	G.C_RestrictedActions.IsAddOnRestrictionActive = function(kind)
		assert(kind == G.Enum.AddOnRestrictionType.Chat)
		return restricted
	end
	sim:login({ savedVariables = { TweaksForeverDB = { chatPlayerCard = true } } })
	local function Whisper(event, text, guid)
		sim:event(event, WhisperArgs(text, "Thrall", 1, guid))
	end
	Whisper("CHAT_MSG_WHISPER", "hello", "Player-1")
	local record = assert(G.TweaksForeverCharDB.chatPlayers.thrall)
	assert(record.whispers == 1, "the player card counts an incoming whisper once")
	Whisper("CHAT_MSG_WHISPER", G.secretwrap("private"), "Player-1")
	Whisper("CHAT_MSG_WHISPER_INFORM", "reply", G.secretwrap("Player-1"))
	assert(record.whispers == 1, "secret whisper arguments stay out of the player record")
	restricted = true
	Whisper("CHAT_MSG_WHISPER", "public", "Player-1")
	Whisper("CHAT_MSG_WHISPER_INFORM", "reply", "Player-1")
	assert(record.whispers == 1, "restricted chat stays out of the player record")
	restricted = false
	Whisper("CHAT_MSG_WHISPER_INFORM", "reply", "Player-1")
	assert(record.whispers == 2, "counting resumes with the next readable reply")
end)
