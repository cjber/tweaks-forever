-- luacheck: read globals scenario ADDON
-- Every checkbox on Edit Mode's Windows tab shows its window's preview, on both clients.
local core = dofile("tests/forever_core.lua")

local function Descendants(frame, found)
	for _, child in ipairs({ frame:GetChildren() }) do
		found[#found + 1] = child
		Descendants(child, found)
	end
	return found
end

local function Inside(frame, ancestor)
	while frame and frame ~= ancestor do
		frame = frame:GetParent()
	end
	return frame ~= nil
end

local function walk(sim)
	sim:login()
	local G = sim.G
	-- The simulator does not apply a template's parentArray to a frame made in Lua; the client does.
	local create = G.CreateFrame
	G.CreateFrame = function(kind, name, parent, template, ...)
		local frame = create(kind, name, parent, template, ...)
		if template == "PanelTabButtonTemplate" then
			parent.Tabs = parent.Tabs or {}
			if parent.Tabs[#parent.Tabs] ~= frame then
				parent.Tabs[#parent.Tabs + 1] = frame
			end
		end
		return frame
	end
	G.C_AddOns.LoadAddOn("Blizzard_EditMode")
	G.C_AddOns.LoadAddOn("Blizzard_Professions")
	-- The client's own readings before these first open.
	G.GameMenuFrame:SetHeight(1.000033259)
	if sim.flavor == "retail" then
		G.ProfessionsFrame:SetWidth(1.000000119)
	end
	sim:input(function()
		G.ShowUIPanel(G.EditModeManagerFrame)
	end)
	sim:advance(0.2)
	assert(G.EditModeManagerFrame:IsShown(), "Edit Mode is open")
	local tab
	for _, frame in ipairs(Descendants(G.UIParent, {})) do
		if frame:IsObjectType("Button") and frame:GetText() == "Windows" and frame:IsVisible() then
			tab = frame
		end
	end
	assert(tab, "Edit Mode has a Windows tab")
	sim:click(tab)
	local boxes = {}
	for _, frame in ipairs(Descendants(G.UIParent, {})) do
		if frame:IsObjectType("CheckButton") and frame:IsVisible() and not Inside(frame, G.EditModeManagerFrame) then
			local scroll = frame:GetParent():GetParent():GetParent()
			if scroll and scroll:IsObjectType("ScrollFrame") and frame:GetParent().SetLabelText then
				boxes[#boxes + 1] = frame
			end
		end
	end
	assert(#boxes > 5, "the Windows tab lists its windows: " .. #boxes)
	local function Previews()
		local shown = 0
		for _, frame in ipairs({ G.UIParent:GetChildren() }) do
			if frame.Selection and not frame.system and frame:IsVisible() then
				assert(frame:GetWidth() > 100 and frame:GetHeight() > 100, "a preview is large enough to grab")
				shown = shown + 1
			end
		end
		return shown
	end
	local before = Previews()
	for index, box in ipairs(boxes) do
		assert(box:GetParent().Label:GetWidth() <= 156, "box " .. index .. " keeps its name to its column")
		sim:click(box)
		sim:expectNoErrors(ADDON)
		assert(Previews() == before + 1, "box " .. index .. " shows its window's preview")
		sim:click(box)
		assert(Previews() == before, "and hides it again")
	end
	sim:expectNoErrors(ADDON)
end

scenario("Edit Mode's Windows tab previews every window", { addons = core.addons() }, walk)
scenario("on Retail too", { flavor = "retail", addons = core.addons() }, walk)
