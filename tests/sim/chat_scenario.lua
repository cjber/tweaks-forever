-- luacheck: read globals scenario ADDON
local options = { addons = dofile("tests/forever_core.lua").addons() }

-- ChatInfoDocumentation gives these chat events the same payload.
local function MessageArgs(text, partner, lineID, guid)
	return text, partner, "", "", "", "", 0, 0, "", 0, lineID, guid, 0, false, false, false, false, { userID = 0 }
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
		assert(frame:GetNumMessages() == session + 1, "every saved message and one divider on reload " .. session)
		for index = 1, session do
			local text = frame:GetMessageInfo(index)
			assert(text == "session " .. index, "line " .. index .. " is " .. tostring(text))
		end
		assert(frame:GetMessageInfo(session + 1):find("Before your /reload", 1, true), "divider follows history")
		sim:expectNoErrors(ADDON)
	end
end)

scenario("chat history restores 127 messages and one divider on a full frame", options, function(sim)
	sim:loadBlizzard("Blizzard_ChatFrameBase")
	sim:login({ savedVariables = { TweaksForeverDB = { chatHistory = true } } })
	local frame = sim.G.ChatFrame1
	assert(frame:GetMaxLines() == 128, "the client's chat frame holds 128 lines")
	for index = 1, 150 do
		frame:AddMessage("line " .. index, 1, 1, 1)
	end
	sim:event("PLAYER_LOGOUT")
	sim:expectNoErrors(ADDON)
	sim = sim:reload()
	frame = sim.G.ChatFrame1
	assert(frame:GetNumMessages() == 128, "127 saved messages and one divider fill the frame")
	for index = 1, 127 do
		local expected = 150 - 127 + index
		assert(frame:GetMessageInfo(index) == "line " .. expected, "expected line " .. expected)
	end
	assert(frame:GetMessageInfo(128):find("Before your /reload", 1, true), "the divider follows the 127 messages")
	sim:expectNoErrors(ADDON)
end)

scenario("chat item icons appear before loot links", options, function(sim)
	sim:loadBlizzard("Blizzard_ChatFrameBase")
	sim:login()
	local G, frame = sim.G, sim.G.ChatFrame1
	sim.world.items[2589] = { name = "Linen Cloth", icon = 12345 }
	local link = "|Hitem:2589|h[Linen Cloth]|h"
	local loot = "You receive loot: " .. link
	frame:MessageEventHandler("CHAT_MSG_LOOT", MessageArgs(loot, "Reader", 1, "Player-1"))
	assert(frame:GetMessageInfo(1) == loot, "loot stays unchanged while icons are off")
	G.TweaksForeverDB.chatItemIcons = true
	frame:MessageEventHandler("CHAT_MSG_LOOT", MessageArgs(loot, "Reader", 2, "Player-1"))
	local text = frame:GetMessageInfo(2)
	assert(text:find("|T12345:", 1, true) and text:find("|t " .. link, 1, true), "loot icon before the intact link")
end)

-- The simulator uses a Forever CVar list. Register Retail's settings and deliver the client's update event.
local function Setting(sim, key, value)
	sim.G.RegisterCVar(key, "0")
	assert(sim.G.SetCVar(key, value))
	sim:event("CVAR_UPDATE", key, value)
end

local retail = { flavor = "retail", addons = options.addons }
scenario("chat history follows Retail Streamer Mode at replay and on changes", retail, function(sim)
	sim:loadBlizzard("Blizzard_ChatFrameBase")
	sim:login({ savedVariables = { TweaksForeverDB = { chatHistory = true } } })
	-- The native stub returns an empty string. These bodies contain no icon or group expressions.
	local function PlainText(text)
		return text
	end
	sim.impl["C_ChatInfo.ReplaceIconAndGroupExpressions"] = PlainText
	local frame = sim.G.ChatFrame1
	frame:MessageEventHandler("CHAT_MSG_WHISPER", MessageArgs("testbody", "Reader", 1, "Player-1-1234"))
	frame:MessageEventHandler("CHAT_MSG_PARTY", MessageArgs("groupbody", "Reader", 2, "Player-1-1234"))
	frame:MessageEventHandler("CHAT_MSG_WHISPER_INFORM", MessageArgs("myreply", "Reader", 3, "Player-1-1234"))
	sim:event("PLAYER_LOGOUT")
	sim:expectNoErrors(ADDON)
	sim = sim:reload()
	sim.impl["C_ChatInfo.ReplaceIconAndGroupExpressions"] = PlainText
	frame = sim.G.ChatFrame1
	local function Contains(index, text)
		return frame:GetMessageInfo(index):find(text, 1, true)
	end
	assert(Contains(1, "testbody") and Contains(2, "groupbody"), "readable history comes back")
	frame:MessageEventHandler("CHAT_MSG_WHISPER", MessageArgs("testbody", "Reader", 4, "Player-1-1234"))
	Setting(sim, "streamerModeDockedChat", "0")
	Setting(sim, "whisperMessageMasking", "1")
	Setting(sim, "streamerNameMasking", "1")
	Setting(sim, "streamerMode", "1")
	assert(Contains(5, "********") and not Contains(5, "testbody"), "the live whisper is masked")
	assert(not Contains(1, "testbody"), "the restored whisper is masked")
	assert(Contains(2, "groupbody") and Contains(3, "myreply"), "group chat and replies stay readable")
	Setting(sim, "groupMessageMasking", "1")
	assert(not Contains(2, "groupbody"), "the restored group message is masked")
	Setting(sim, "streamerModeDockedChat", "1")
	assert(Contains(1, "testbody") and Contains(2, "groupbody"), "the docked chat exemption applies")
	Setting(sim, "streamerModeDockedChat", "0")
	assert(not Contains(1, "testbody"), "the docked whisper is masked again")
	sim:event("PLAYER_LOGOUT")
	local saved = sim.G.TweaksForeverCharDB.chatHistory.ChatFrame1
	assert(saved[1].text:find("testbody", 1, true), "a mask does not overwrite previously saved text")
	assert(not saved[4].text:find("testbody", 1, true), "a live masked whisper saves no hidden body")
	local history
	for _, entry in ipairs(sim.loader.addons) do
		if entry.name == ADDON then
			history = entry.ns.ChatHistory
		end
	end
	frame:Clear()
	history.Show(frame, { { text = "unknown" }, saved[1], { text = "account", event = "CHAT_MSG_BN_WHISPER_INFORM" } })
	assert(not Contains(1, "unknown") and not Contains(2, "testbody"), "masking applies at replay too")
	assert(Contains(3, "account"), "outgoing Battle.net names have a separate setting")
	Setting(sim, "realIDNameMasking", "1")
	assert(not Contains(3, "account"), "a Battle.net name can be masked after replay")
	Setting(sim, "streamerMode", "0")
	assert(Contains(1, "unknown") and Contains(2, "testbody") and Contains(3, "account"), "unmask saved lines")
	sim:expectNoErrors(ADDON)
end)

local function OpenWhisper(sim)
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
	return frame, G[frame:GetName() .. "Tab"]
end

scenario("chat tabs count only whispers delivered to their partner", options, function(sim)
	local frame, tab = OpenWhisper(sim)
	local function Receive(sender, id)
		frame:MessageEventHandler("CHAT_MSG_WHISPER", MessageArgs("hello", sender, id, "Player-" .. id))
	end
	Receive("Thrall", 1)
	assert(tab:GetText() == "Thrall (1)", "a matching whisper counts")
	Receive("Jaina", 2)
	assert(frame:GetNumMessages() == 1, "the client only delivered Thrall's whisper")
	assert(tab:GetText() == "Thrall (1)", "another partner's whisper did not count")
	local G, dock = sim.G, sim.G.GENERAL_CHAT_DOCK
	G.ChatFrameUtil.SetLastActiveWindow(G.ChatFrame1.editBox)
	local button = G.CreateFrame("Button", nil, dock.overflowButton.list, "DockManagerOverflowListButtonTemplate")
	button.chatFrame = frame
	G.FCFDockOverflowListButton_OnClick(button, "LeftButton")
	assert(tab:GetText() == "Thrall", "the overflow list clears the count")
	local other = G.FCF_OpenTemporaryWindow("WHISPER", "Jaina")
	dock:SelectNextWindow()
	assert(G.FCFDock_GetSelectedWindow(dock) == other, "gamepad navigation moved to the next whisper")
	Receive("Thrall", 3)
	assert(tab:GetText() == "Thrall (1)", "another unread whisper counts")
	dock:SelectPrevWindow()
	assert(tab:GetText() == "Thrall", "gamepad navigation clears the count")
end)

scenario("chat tabs recover unread counts after Retail masking and restrictions", retail, function(sim)
	local G, restricted = sim.G, false
	G.C_RestrictedActions.IsAddOnRestrictionActive = function(kind)
		assert(kind == G.Enum.AddOnRestrictionType.Chat)
		return restricted
	end
	local frame, tab = OpenWhisper(sim)
	frame:MessageEventHandler("CHAT_MSG_WHISPER", MessageArgs("hello", "Thrall", 1, "Player-1"))
	assert(tab:GetText() == "Thrall (1)", "the whisper counted")
	G.ChatFrameUtil.RefreshMaskedChatFrame(frame)
	sim:advance(0.1)
	assert(tab:GetText() == "Thrall (1)", "a masking refresh keeps the count")
	restricted = true
	G.FCF_SetWindowName(frame, "Updated")
	sim:advance(0.1)
	assert(tab:GetText() == "Updated", "no tab write while restricted")
	restricted = false
	sim:event(
		"ADDON_RESTRICTION_STATE_CHANGED",
		G.Enum.AddOnRestrictionType.Chat,
		G.Enum.AddOnRestrictionState.Inactive
	)
	assert(tab:GetText() == "Updated (1)", "a skipped render uses the new name when chat opens")
	-- ChatFrameMixin removes the whisper and system groups through a persistence native the sim lacks.
	G.RemoveChatWindowMessages = function(id, group)
		assert(id == frame:GetID() and (group == "WHISPER" or group == G.ChatTypeGroupInverted.CHAT_MSG_SYSTEM))
	end
	restricted = true
	G.FCF_SetTemporaryWindowType(frame, "WHISPER", "Jaina")
	restricted = false
	sim:advance(0.1)
	assert(tab:GetText() == "Jaina", "a pending rename cannot restore a previous partner's count")
	frame:MessageEventHandler("CHAT_MSG_WHISPER", MessageArgs("hello", "Jaina", 2, "Player-2"))
	assert(tab:GetText() == "Jaina (1)", "the new partner starts with one unread message")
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
		sim:event(event, MessageArgs(text, "Thrall", 1, guid))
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
