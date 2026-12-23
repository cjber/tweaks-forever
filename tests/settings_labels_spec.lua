-- Settings labels (UI/Settings.lua): every feature's shipped enUS name, and any buttonName, fits the settings row.
-- The row's text is one line, cut with an ellipsis. Live captures cut a 178.7 wide label and show a 171.2 wide one
-- ("Coordinates on the world map") in full, so 172 is the limit. The client's SettingsListElementMixin indents a
-- child row by 15, leaving 157 for a row with a parent or a buttonName.
local WIDTHS = {}
local PAIRS = "  261 ! 426 \" 640 # 640 $ 556 % 738 & 852 ' 426 ( 322 ) 325 * 640 + 640 , 257 - 393 . 257"
	.. " / 430 : 257 ; 257 < 521 = 640 > 521 ? 532 @ 889 A 767 B 633 C 670 D 743 E 550 F 469 G 793 H 791"
	.. " I 304 J 290 K 657 L 552 M 1003 N 788 O 856 P 577 Q 855 R 633 S 580 T 538 U 752 V 655 W 1002 X 722"
	.. " Y 638 Z 654 a 545 b 588 c 521 d 624 e 582 f 333 g 619 h 589 i 256 j 254 k 528 l 252 m 926 n 593"
	.. " o 631 p 627 q 625 r 349 s 467 t 347 u 589 v 568 w 833 x 552 y 561 z 517 0 640 1 640 2 640 3 640"
	.. " 4 640 5 640 6 640 7 640 8 640 9 640"
for char, width in PAIRS:gmatch("(.) (%d+)") do
	WIDTHS[char] = tonumber(width)
end

-- Printable ASCII advance widths of Friz Quadrata per 1000 units, at 12px (GameFontNormal).
local function Width(label)
	local total = 0
	for index = 1, #label do
		local char = label:sub(index, index)
		local advance = WIDTHS[char]
		assert(advance, ("no Friz Quadrata width for %q in %q"):format(char, label))
		total = total + advance
	end
	return total * 12 / 1000
end
assert(math.abs(Width("Quest XP on the experience bar") - 178.7) < 0.1, "the old long label measures about 178.7")

-- Read the Lua files the TOC lists and collect each top-level ns.Feature({ ... }) declaration. The packager ships
-- CRLF line endings, and the package check runs this spec on its files.
local features = {}
for line in io.lines("TweaksForever.toc") do
	local path = not line:match("^#") and line:match("^(.-%.lua)%s*$")
	if path then
		local file = assert(io.open(path:gsub("\\", "/"), "r"))
		local text = "\n" .. file:read("*a"):gsub("\r\n", "\n")
		file:close()
		local declared, matched = 0, 0
		for _ in text:gmatch("ns%.Feature%(%s*{") do
			declared = declared + 1
		end
		for block in text:gmatch("\nns%.Feature%((%b{})%)") do
			matched = matched + 1
			local feature = { name = block:match('\n\tname = "(.-)",\n') }
			assert(feature.name, "feature without a full name in " .. line)
			if block:match("\n\tparent = ") then
				feature.parent = true
			end
			local hasButtonName = block:match("\n\tbuttonName%s*=")
			feature.buttonName = block:match('\n\tbuttonName = "(.-)",\n')
			if hasButtonName then
				assert(feature.buttonName, "feature buttonName without a full value in " .. line)
			end
			features[#features + 1] = feature
		end
		assert(
			declared == matched,
			("%s: %d ns.Feature declarations but %d blocks matched"):format(line, declared, matched)
		)
	end
end
assert(#features > 0)

local over = {}
local function Check(label, indented)
	local width = Width(label)
	local limit = 172 - (indented and 15 or 0)
	if width > limit then
		over[#over + 1] = ('"%s" is %.1f wide, over the %d limit'):format(label, width, limit)
	end
end
for _, feature in ipairs(features) do
	Check(feature.name, feature.parent)
	if feature.buttonName then
		Check(feature.buttonName, true)
	end
end
assert(#over == 0, table.concat(over, "\n"))
print("settings labels: every label fits: ok")
