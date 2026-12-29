---@type string, TFNamespace
local _, ns = ...

if ns.broken then
	return
end

-- Only the standard TOC entry loads this file. The embedded core has no flavor field.
ns.isRetail = true

-- QuestMapFrame_UpdateQuestDetailsButtons and QuestObjectiveTrackerMixin:OnBlockHeaderClick.
function ns.QuestsSecured()
	local rule = Enum.GameRule.SecuredQuests
	return rule == nil or ns.Readable(C_GameRules.IsGameRuleActive(rule)) ~= false
end

function ns.ChatRestricted()
	return ns.Readable(C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Chat)) ~= false
end

-- SpellBookDocumentation, SpellBookItemInfo. Exclude flyouts, passives, future spells
-- and other specializations. A talent swap can change the book without a level change.
---@param harmfulOnly boolean
---@return integer[]
function ns.BookSpells(harmfulOnly)
	local ids, seen = {}, {}
	for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
		if line then
			for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
				local spell = C_SpellBook.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)
				local id = spell and spell.spellID
				if
					spell
					and id
					and not seen[id]
					and spell.itemType == Enum.SpellBookItemType.Spell
					and not spell.isPassive
					and not spell.isOffSpec
					and ns.Readable(C_SpellBook.IsSpellKnown(id))
					and (not harmfulOnly or ns.Readable(C_Spell.IsSpellHarmful(id)))
				then
					seen[id] = true
					ids[#ids + 1] = id
				end
			end
		end
	end
	return ids
end

-- Blizzard_Communities reads the guild as a club. Offline and mobile members
-- can have an old zone in the roster.
---@return fun(): string?, number?, string?, boolean?
function ns.GuildMembers()
	local club = not ns.ChatRestricted() and ns.Readable(C_Club.GetGuildClubId())
	local members = club and ns.Readable(C_Club.GetClubMembers(club))
	local index = 0
	return function()
		while club and members and index < #members do
			index = index + 1
			local id = ns.Readable(members[index])
			local info = id and ns.Readable(C_Club.GetMemberInfo(club, id))
			local name = info and ns.Readable(info.name)
			if info and name then
				local presence, state = ns.Readable(info.presence), Enum.ClubMemberPresence
				return name,
					ns.Readable(info.level),
					ns.Readable(info.zone),
					presence == state.Online or presence == state.Away or presence == state.Busy
			end
		end
	end
end
