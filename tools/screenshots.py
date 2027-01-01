"""Render the README screenshots from the client's own UI art.

    python3 tools/screenshots.py

Needs Pillow and the wowmock library (env FOREVER_CORE, default sibling forever-core checkout). Assets
are fetched from wago.tools once and cached under ~/.cache/wowmock/<build>/.
"""

import functools
import math
import os
import re
import sys
from dataclasses import replace
from pathlib import Path

from PIL import Image, ImageChops, ImageEnhance, ImageFilter  # Pillow comes from the uv dev group

FOREVER_CORE = Path(os.environ.get("FOREVER_CORE", Path(__file__).resolve().parents[2] / "forever-core")).expanduser()
WOWMOCK = FOREVER_CORE / "tools" / "wowmock"
if not (WOWMOCK / "wowmock.py").is_file():
    sys.exit(f"wowmock.py not found in {WOWMOCK}; set FOREVER_CORE to the forever-core checkout")
sys.path.insert(0, str(WOWMOCK))

# wowmock resolves from $FOREVER_CORE/tools/wowmock at runtime (sys.path above), so ty cannot see it.
from wowmock import (  # ty: ignore[import-not-found]
    ARIALN,
    FONTS,
    FRIZQT,
    NORMAL,
    TOOLTIP_LINE_GAP,
    TOOLTIP_PADDING,
    Font,
    TooltipLine,
    Ui,
    atlas_markup,
    basic_panel,
    close_button,
    colored,
    container_frame,
    dialog_border,
    draw_nine_slice,
    draw_overlay,
    edit_mode_checkbox,
    edit_mode_selection,
    item_tooltip_lines,
    map_art,
    map_art_id,
    map_overlays,
    minimal_scrollbar,
    minimal_slider,
    panel_tabs,
    scene,
    tooltip,
    ui_panel_button,
    unique_corners_layout,
    world_map_frame,
    wrap_text,
)

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "screenshots"
PLAYER_LEVEL = 22
MARGIN = 28

# Bags/Gear.lua PALETTE, taken in turn as the groups were created.
GROUPS = {
    "DPS": (243 / 255, 139 / 255, 168 / 255),
    "Levelling": (148 / 255, 226 / 255, 213 / 255),
    "Tank": (180 / 255, 190 / 255, 254 / 255),
}
HOVERED = 4
# Backpack slots in order: (itemID, stack count, groups).
BAG = [
    (6948, None, ()),  # Hearthstone
    (2194, None, ("Tank",)),  # Diamond Hammer
    (4818, None, ("DPS",)),  # Executioner's Sword
    (7956, None, ("Levelling",)),  # Bronze Warhammer
    (281927, None, ("DPS", "Levelling")),  # Boulderheart Band
    (4821, None, ("Tank",)),  # Bear Buckler
    (2870, None, ("DPS",)),  # Shining Silver Breastplate
    (4800, None, ("Tank",)),  # Mighty Chain Pants
    (3481, None, ("Tank",)),  # Silvered Bronze Shoulders
    (3482, None, ("Levelling",)),  # Silvered Bronze Boots
    (2589, 17, ()),  # Linen Cloth
    (2592, 8, ()),  # Wool Cloth
    (118, 5, ()),  # Minor Healing Potion
    (2581, 12, ()),  # Heavy Linen Bandage
    (159, 9, ()),  # Refreshing Spring Water
    (None, None, ()),
]
MONEY = 3 * 10000 + 47 * 100 + 12


def strip(canvas, x, y, index):
    """Bags/Gear.lua's Strip: a dark backing and one segment per group, along the slot's bottom edge."""
    groups = BAG[index][2]
    if not groups:
        return
    size = 37
    canvas.fill(x + 2, y + size - 2 - 5, size - 4, 5, (0, 0, 0, 0.8))
    width = (size - 6) / len(groups)
    for i, name in enumerate(groups):
        canvas.fill(x + 3 + i * width, y + size - 3 - 3, width, 3, GROUPS[name])


def backpack(ui):
    return container_frame(
        ui, "Backpack", 133633, [(item, count) for item, count, _ in BAG], MONEY, hover=HOVERED, artwork=strip
    )


def gear(ui):
    item = ui.item(BAG[HOVERED][0])
    names = ", ".join(colored(name, GROUPS[name]) for name in BAG[HOVERED][2])
    tip = tooltip(ui, item_tooltip_lines(ui, item, PLAYER_LEVEL) + [TooltipLine("Gear: " + names, NORMAL)])
    bag, rects = backpack(ui)
    slot_x, slot_y, _, _ = rects["slots"][HOVERED]
    # A bag on the right half of the screen puts the tooltip's BOTTOMRIGHT on the button's TOPLEFT
    # (ContainerFrameItemButton_CalculateItemTooltipAnchors).
    scene(ui, [(bag, 0, 0), (tip, slot_x - tip.width, slot_y - tip.height)], MARGIN).save(OUT / "gear.png")


def menu(ui):
    item_id, _, groups = BAG[HOVERED]
    panel, x, y = basic_panel(ui, "Gear groups", 380, 520)
    panel.text(x, y + 38, ui.item(item_id).name, FONTS["GameFontNormal"], NORMAL, justify="CENTER", width=380)
    row_y = y + 68
    for name in sorted(GROUPS):
        panel.draw(ui.texture("interface/buttons/ui-checkbox-up.blp"), x + 24, row_y, 24, 24)
        if name in groups:
            panel.draw(ui.texture("interface/buttons/ui-checkbox-check.blp"), x + 24, row_y, 24, 24)
        panel.text(x + 51, row_y + 6, colored(name, GROUPS[name]), FONTS["GameFontHighlight"])
        row_y += 28
    labels = ["New group..."] + ["Equip " + name for name in groups]
    labels += ["Colour: " + colored(name, GROUPS[name]) for name in groups]
    for label in labels:
        ui_panel_button(panel, x + 24, row_y, 300, 24, label)
        row_y += 28
    bag, rects = backpack(ui)
    slot_x, slot_y, _, slot_h = rects["slots"][HOVERED]
    scene(ui, [(bag, 0, 0), (panel, slot_x - x, slot_y + slot_h + 4 - y)], MARGIN).save(OUT / "menu.png")


REDRIDGE = 1433
# A level 22 character who has walked in from Lakeshire but not yet ridden east past Alther's Mill.
EXPLORED = {"Three Corners", "Lakeridge Highway", "Lake Everstill", "Lakeshire", "Redridge Canyons", "Alther's Mill"}
# Map/Exploration.lua: the unexplored overlays' vertex colour.
REVEAL_TINT = (0.55, 0.65, 0.85, 0.8)


def addon_overlays(art):
    """Map/Exploration.lua's areas for one map art, decoded from the addon's own Data/Overlays.lua (layer 1 only)."""
    source = (ROOT / "Data" / "Overlays.lua").read_text()
    entry = re.search(rf"\[{art}\] = ((?:\"[^\"]*\"\s*(?:\.\.\s*)?)+)", source)
    if not entry:
        sys.exit(f"Data/Overlays.lua has no entry for map art {art}")
    encoded = "".join(re.findall(r'"([^"]*)"', entry.group(1)))
    areas = []
    for record in filter(None, encoded.split(";")):
        layer, x, y, width, height, *files = (int(v) for v in record.split(","))
        if layer == 1:
            areas.append((x, y, width, height, files))
    return areas


# Map/Coordinates.lua (on by default): a 320x16 bar at the scroll container's BOTTOM (0, 6), its GameFontHighlightSmall
# text centred, reading Model.Line. The player stands in Lakeshire; on a continent map that point goes through
# UiMapAssignment, as C_Map.GetPlayerMapPosition does.
COORDS_BAR = (320, 16, 6)
COORDS_FONT = FONTS["GameFontHighlightSmall"]
LAKESHIRE = (REDRIDGE, 0.270, 0.452)


def coords_format(point):
    """Model.Format: a 0-1 point as the map's own coordinates, or None off the map (and at exactly 0, 0)."""
    if not point or not all(0 <= v <= 1 for v in point) or point == (0, 0):
        return None
    return f"{point[0] * 100:.1f}, {point[1] * 100:.1f}"


def coords_line(here=None, there=None):
    """Model.Line: whichever of the player's and cursor's positions there are."""
    here, there = coords_format(here), coords_format(there)
    if here and there:
        return f"Player: {here}    Cursor: {there}"
    if here:
        return f"Player: {here}"
    return f"Cursor: {there}" if there else ""


def draw_coords(frame, rects, here=None, there=None):
    cx, cy, cw, ch = rects["container"]
    width, height, offset = COORDS_BAR
    top = cy + ch - offset - height + (height - COORDS_FONT.height) / 2
    frame.text(cx + (cw - width) / 2, top, coords_line(here, there), COORDS_FONT, justify="CENTER", width=width)


@functools.cache
def map_bounds(ui, ui_map):
    """A map's world rectangle (x0, y0, x1, y1) from its first UiMapAssignment row."""
    for row in ui.table("UiMapAssignment").values():
        if row["UiMapID"] == str(ui_map) and row["OrderIndex"] == "0":
            return float(row["Region_0"]), float(row["Region_1"]), float(row["Region_3"]), float(row["Region_4"])
    raise KeyError(f"no UiMapAssignment row for map {ui_map}")


def on_map(ui, child, zone, x, y):
    """A 0-1 point on `zone` as a 0-1 point on its continent `child`, through both maps' UiMapAssignment rows."""
    x0, y0, x1, y1 = map_bounds(ui, zone)
    world_x, world_y = x1 - y * (x1 - x0), y1 - x * (y1 - y0)
    x0, y0, x1, y1 = map_bounds(ui, child)
    return (y1 - world_y) / (y1 - y0), (x1 - world_x) / (x1 - x0)


def exploration(ui):
    """The world map on Redridge with Reveal unexplored areas on: Blizzard's explored overlays at full colour
    over the addon's tinted unexplored ones, which sit a sublevel below them (ARTWORK -1)."""
    art = map_art(ui, REDRIDGE)
    areas = ui.table("AreaTable")
    overlays = ui.table("WorldMapOverlay")
    explored = set()
    for overlay in map_overlays(ui, REDRIDGE):
        row = overlays[str(overlay.id)]
        names = {areas[row[f"AreaID_{i}"]]["AreaName_lang"] for i in range(4) if row[f"AreaID_{i}"] != "0"}
        if names & EXPLORED:
            explored.add(overlay.key)
    for x, y, width, height, files in addon_overlays(map_art_id(ui, REDRIDGE)):
        if f"{x}:{y}:{width}:{height}" not in explored:
            draw_overlay(ui, art, x, y, width, height, files, REVEAL_TINT)
    for overlay in map_overlays(ui, REDRIDGE):
        if overlay.key in explored:
            draw_overlay(ui, art, overlay.offset_x, overlay.offset_y, overlay.width, overlay.height, overlay.tiles)
    nav = ("World", "Eastern Kingdoms", "Redridge Mountains")
    frame, rects = world_map_frame(ui, art, nav, arrows=nav[1:])
    draw_coords(frame, rects, here=LAKESHIRE[1:])
    scene(ui, [(frame, 0, 0)], MARGIN).save(OUT / "exploration.png")


KALIMDOR = 1414
ASHENVALE = 1440
# AreaLabelFrameTemplate (scale 0.695): its Name, WorldMapTextFont (Friz 32, thick outline, AREA_NAME_FONT_COLOR),
# sits TOP (0, -20) in a frame anchored TOP (0, -10) on the map's canvas container.
LABEL_SCALE = 0.695
AREA_LABEL_FONT = Font(FRIZQT, round(32 * LABEL_SCALE), (1.0, 0.9294, 0.7607), None, outline=True)
AREA_LABEL_TOP = (10 + 20) * LABEL_SCALE
# QuestDifficultyColors, as Blizzard's Constants.lua defines them.
DIFFICULTY = {
    "impossible": (1.00, 0.10, 0.10),
    "verydifficult": (1.00, 0.50, 0.25),
    "difficult": (1.00, 0.82, 0.00),
    "standard": (0.25, 0.75, 0.25),
    "trivial": (0.50, 0.50, 0.50),
}
# UnitQuestTrivialLevelRange at the screenshot's level: the classic green band (5 + level // 10 below 40).
TRIVIAL_RANGE = 5 + PLAYER_LEVEL // 10


def zone_ranges():
    """Data/ZoneLevels.lua: {uiMapID: (low, high)}."""
    source = (ROOT / "Data" / "ZoneLevels.lua").read_text()
    return {int(i): (int(lo), int(hi)) for i, lo, hi in re.findall(r"\[(\d+)\] = \{ (\d+), (\d+) \}", source)}


def difficulty(level, low, high):
    """Map/ZoneLevels.lua's colour: Model.ChallengeLevel fed to GetRelativeDifficultyColor."""
    challenge = low if level < low else high - 2 if level > high else level
    diff = challenge - level
    if diff >= 5:
        return DIFFICULTY["impossible"]
    if diff >= 3:
        return DIFFICULTY["verydifficult"]
    if diff >= -4:
        return DIFFICULTY["difficult"]
    return DIFFICULTY["standard" if -diff <= TRIVIAL_RANGE else "trivial"]


def zone_levels(ui):
    """Kalimdor with the cursor on Ashenvale: Blizzard's hover label with the addon's range after the name."""
    art = map_art(ui, KALIMDOR)
    nav = ("World", "Kalimdor")
    frame, rects = world_map_frame(ui, art, nav, arrows=nav[1:])
    mx, my, mw, _ = rects["map"]
    low, high = zone_ranges()[ASHENVALE]
    name = ui.table("UiMap")[str(ASHENVALE)]["Name_lang"]
    text = name + colored(f" ({low}-{high})", difficulty(PLAYER_LEVEL, low, high))
    frame.text(mx, my + AREA_LABEL_TOP, text, AREA_LABEL_FONT, justify="CENTER", width=mw)
    # The player in Astranaar, the cursor in the middle of Ashenvale.
    here, there = on_map(ui, KALIMDOR, ASHENVALE, 0.365, 0.5), on_map(ui, KALIMDOR, ASHENVALE, 0.5, 0.5)
    draw_coords(frame, rects, here, there)
    scene(ui, [(frame, 0, 0)], MARGIN).save(OUT / "zonelevels.png")


def dungeon_map(ui):
    """The world map opened inside Blackfathom Deeps with the client's native four by three tile sheet."""
    title = "Blackfathom Deeps 1"
    nav = ("World", "Kalimdor", "Ashenvale")
    frame, rects = world_map_frame(ui, map_art(ui, ASHENVALE), nav, arrows=nav[1:])
    cx, cy, cw, ch = rects["container"]
    frame.fill(cx, cy, cw, ch, (0, 0, 0, 1))
    # Map/DungeonMaps.lua's Layout: a 1002x668 art canvas in padded 256px tiles, the art filling the whole container.
    # Each tile is cropped to its top-left slice of the art, as its texcoords do.
    art_w, art_h, texel, columns, rows = 1002, 668, 256, 4, 3
    for index in range(1, columns * rows + 1):
        left = (index - 1) % columns * texel
        top = (index - 1) // columns * texel
        tile_w, tile_h = min(texel, art_w - left), min(texel, art_h - top)
        tile = ui.texture(f"Interface\\WorldMap\\BlackfathomDeeps\\BlackfathomDeeps1_{index}.blp")
        width, height = tile.size
        frame.draw(
            tile.crop((0, 0, round(width * tile_w / texel), round(height * tile_h / texel))),
            cx + cw * left / art_w,
            cy + ch * top / art_h,
            cw * tile_w / art_w,
            ch * tile_h / art_h,
        )
    # The heading and the two buttons sit on the art afterwards, at their own inset.
    pad = 12
    back_x = cx + cw - pad - 112
    ui_panel_button(frame, back_x, cy + pad, 112, 22, "Back to map")
    ui_panel_button(frame, back_x - 8 - 200, cy + pad, 200, 24, title)
    frame.text(cx + pad, cy + pad, title, FONTS["GameFontNormalLarge"])
    return frame


def dungeonmap(ui):
    scene(ui, [(dungeon_map(ui), 0, 0)], MARGIN).save(OUT / "dungeonmap.png")


# Bags/Junk.lua marks (account-wide): things this character sells rather than uses. Greys would only show their coin
# at a merchant, so the bag has none, and every coin here is the addon's.
JUNK_BAG = [
    (6948, None, False),  # Hearthstone
    (1189, None, True),  # Overseer's Ring
    (2589, 14, True),  # Linen Cloth
    (2672, 6, True),  # Stringy Wolf Meat
    (769, 4, True),  # Chunk of Boar Meat
    (1468, 3, True),  # Murloc Fin
    (2592, 9, False),  # Wool Cloth
    (2318, 11, False),  # Light Leather
    (858, 4, False),  # Lesser Healing Potion
    (2581, 10, False),  # Heavy Linen Bandage
    (4541, 12, False),  # Freshly Baked Bread
    (1179, 8, False),  # Ice Cold Milk
    (2770, 7, False),  # Copper Ore
    (774, None, False),  # Malachite
    (None, None, False),
    (None, None, False),
]
JUNK_HOVERED = 1
JUNK_LINE = "Marked as junk. Alt+Right-click to unmark."


def junk(ui):
    marked = {i for i, (_, _, mark) in enumerate(JUNK_BAG) if mark}
    slots = [(item, count) for item, count, _ in JUNK_BAG]
    bag, rects = container_frame(ui, "Backpack", 133633, slots, MONEY, hover=JUNK_HOVERED, junk=marked)
    item = ui.item(JUNK_BAG[JUNK_HOVERED][0])
    # Bags/Junk.lua's bag-item tooltip callback (ns.OnTooltip): AddLine(text, 1, 0.82, 0, true).
    tip = tooltip(ui, item_tooltip_lines(ui, item, PLAYER_LEVEL) + [TooltipLine(JUNK_LINE, (1, 0.82, 0))])
    slot_x, slot_y, _, _ = rects["slots"][JUNK_HOVERED]
    scene(ui, [(bag, 0, 0), (tip, slot_x - tip.width, slot_y - tip.height)], MARGIN).save(OUT / "junk.png")


# Map/Campsites.lua's texts, from Data/CampBenefits.lua. Wrapped tooltip lines stop at about spell-tooltip width
# (wowmock NOTES); the client leaves no gap between the lines of one wrapped string, the mock leaves 2 units.
TOOLTIP_WRAP = 250
# The Campfire Nearby aura (1283391) as the game describes it, and the way to the campfire in the scene.
CAMPFIRE_NEARBY = "The pleasant smoke of a campfire drifts in the air from somewhere nearby."
CAMPFIRE_WAY = "Campfire: about 35 yd ahead to your left"
# Seconds left on the benefits the player has in the scenes; SecondsToTime(left, true) gives MINUTES_ABBR "%d Min".
CAMP_HAVE = {1230124: 52 * 60, 1230587: 48 * 60, 1229451: 31 * 60}
CAMP_FEATURE = 1230587  # the Mana Well, hovered with 48 minutes left


def camp_benefits():
    """[(aura, feature, effect, seconds or None)] in Data/CampBenefits.lua's order."""
    source = (ROOT / "Data" / "CampBenefits.lua").read_text()
    body = source[source.index("ns.CampBenefits = {") :]
    # Each entry may end with its effect's numbers, { 29 }, which the mock does not need.
    entries = re.findall(
        r'\{\s*(\d+),\s*"([^"]+)",\s*((?:"[^"]*"\s*(?:\.\.\s*)?)+),?\s*(\d+)?,?\s*(?:\{[^}]*\},?)?\s*\}', body
    )
    return [(int(a), f, "".join(re.findall(r'"([^"]*)"', e)), int(s) if s else None) for a, f, e, s in entries]


def wrapped(ui, text, color):
    lines = wrap_text(ui.canvas(1, 1), text, FONTS["GameTooltipText"], TOOLTIP_WRAP)
    return [TooltipLine(line, color) for line in lines]


def minutes(seconds):
    return f"{seconds // 60} Min" if seconds < 3600 else f"{seconds // 3600} Hr"


def camp_rows(ui):
    """AddNearby's benefit rows: only those the player has, green with their time left, in the game's order."""
    green = ui.global_color("GREEN_FONT_COLOR")[:3]
    lines = []
    for aura, feature, effect, seconds in camp_benefits():
        left = CAMP_HAVE.get(aura)
        if left is None:
            continue
        if seconds is None:
            lines += wrapped(ui, f"{feature}: rested, again in {minutes(left)}", green)
        else:
            lines += wrapped(ui, f"{feature} ({minutes(left)}): {effect}", green)
    return lines


def campsite(ui):
    green = ui.global_color("GREEN_FONT_COLOR")[:3]
    _, feature, effect, seconds = next(b for b in camp_benefits() if b[0] == CAMP_FEATURE)
    lines = [TooltipLine(feature)]
    lines += wrapped(ui, f"Sitting nearby: {effect} for {minutes(seconds)}", green)
    lines.append(TooltipLine(f"Active: {minutes(CAMP_HAVE[CAMP_FEATURE])}", green))
    scene(ui, [(tooltip(ui, lines), 0, 0)], MARGIN).save(OUT / "campsite.png")


def campfire_buff(ui):
    # The buff's own name and gold description, then AddNearby: a blank line, the way to the fire, the benefits.
    lines = [TooltipLine("Campfire Nearby")] + wrapped(ui, CAMPFIRE_NEARBY, NORMAL)
    lines += [TooltipLine(" "), TooltipLine(CAMPFIRE_WAY)] + camp_rows(ui)
    scene(ui, [(tooltip(ui, lines), 0, 0)], MARGIN).save(OUT / "camp.png")


# UI/Frames.lua's Edit Mode editor on a 1366x768 UIParent, the Character window picked on the Windows tab.
UI_WIDTH = 1366
MANAGER_WIDTH, MANAGER_TOP = 510, 100  # EditModeManagerFrame: fixedWidth, anchored TOP (0, -100)
SHEET_HEIGHT = 420  # SHEET_MIN_HEIGHT, which the manager's own height does not exceed at this size
CHARACTER_SIZE = (398, 484)  # CHARACTER_FRAME_COLLAPSED_WIDTH x CHARACTER_FRAME_HEIGHT
PANEL_LEFT, PANEL_TOP = 16, 116  # UIPanel layout LEFT_OFFSET, TOP_OFFSET for a "left" area panel


# The English of the game's own strings that UI/Frames.lua uses as window labels (GlobalStrings, build 1.60.1.70009).
GLOBAL_STRINGS = {
    "BANK": "Bank",
    "CHARACTER": "Character",
    "GUILD": "Guild",
    "MERCHANT": "Merchant",
    "PROFESSIONS_BUTTON": "Professions",
    "SETTINGS": "Settings",
    "TRADE": "Trade",
}


def window_labels():
    """The Windows tab's labels, in UI/Frames.lua's order: its own phrases, L["..."], or the game's strings."""
    source = (ROOT / "UI/Frames.lua").read_text()
    block = source[source.index("local windows = {") : source.index("\n}", source.index("local windows = {"))]
    return [phrase or GLOBAL_STRINGS[name] for phrase, name in re.findall(r'\{ "\w+", (?:L\["([^"]+)"\]|(\w+))', block)]


def editmode(ui):
    canvas = ui.canvas(UI_WIDTH, 768)
    labels = window_labels()
    # The selected window's preview: the Character frame where the panel manager opens it.
    edit_mode_selection(canvas, PANEL_LEFT, PANEL_TOP, *CHARACTER_SIZE, labels[0])
    x, y, w, h = (UI_WIDTH - MANAGER_WIDTH) / 2, MANAGER_TOP, MANAGER_WIDTH, SHEET_HEIGHT
    # The tabs sit below the sheet (manager level vs +20), TOPLEFT at its BOTTOMLEFT (11, 2).
    panel_tabs(canvas, x + 11, y + h - 2, ["HUD", "Windows"], selected=1)
    dialog_border(canvas, x, y, w, h)
    large, normal_large = FONTS["GameFontHighlightLarge"], FONTS["GameFontNormalLarge"]
    canvas.text(x, y + 15, "Edit Mode", large, justify="CENTER", width=w)
    canvas.text(
        x + 25,
        y + 48,
        "Show a window to move and scale it. Changes save at once for this layout.",
        FONTS["GameFontHighlight"],
    )
    ix, iy, iw, ih = x + 25, y + 84, w - 50, h - 84 - 24
    draw_nine_slice(canvas, unique_corners_layout("OptionsFrame"), ix, iy, iw, ih)
    canvas.text(ix + 10, iy + 8, "Windows", normal_large)
    # ScrollFrameTemplate (14, -36) to (-34, 20); its MinimalScrollBar at TOPRIGHT (6, 2) to BOTTOMRIGHT (6, 5).
    sx, sy, sw, sh = ix + 14, iy + 36, iw - 48, ih - 56
    rows = ui.canvas(sw, sh)
    for index, label in enumerate(labels):
        edit_mode_checkbox(rows, index % 2 * 205, index // 2 * 32, label, checked=index == 0)
    canvas.paste(rows, sx, sy)
    content = (len(labels) + 1) // 2 * 32
    minimal_scrollbar(canvas, sx + sw + 6, sy - 2, sh + 2 - 5, visible=sh / content)
    # The window dialog, MakePanel(320, 164) at the manager's TOPRIGHT (8, 0).
    dx, dy = x + w + 8, y
    dialog_border(canvas, dx, dy, 320, 164)
    canvas.text(dx + 18, dy + 18, labels[0], large)
    canvas.text(dx + 18, dy + 55, "Scale", FONTS["GameFontHighlightMedium"])
    minimal_slider(canvas, dx + 80, dy + 46, 180, 32, 100, 50, 150)
    canvas.text(dx + 267, dy + 55, "100%", FONTS["GameFontHighlightSmall"])
    ui_panel_button(canvas, dx + 18, dy + 94, 284, 24, "Reset To Default Position")
    canvas.text(dx + 18, dy + 133, "Reset also restores the original scale.", FONTS["GameFontHighlightSmall"])
    close_button(canvas, dx + 320, dy)
    scene(ui, [(canvas, 0, 0)], MARGIN).save(OUT / "editmode.png")


# UI/RangeStrip.lua: segments 17 high over Blizzard's own swing timer bars, at their width, each segment leading with
# its attack's icon as a square tile of the segment's height and 1 clear before its bar, with the 20-high band label
# row under them.
RANGE_BAR_W, RANGE_BAR_H, RANGE_BAR_GAP = 240, 15, 6
RANGE_LABEL_H = 20
RANGE_SEGMENT_H, RANGE_SEGMENT_GAP = 17, 3
RANGE_ICON_GAP = 1
# UI/RangeStrip.lua's SEGMENT_TEXT_INSET: 3 clear on either side of a segment name.
RANGE_TEXT_INSET = 3
RANGE_COL_W = 260
RANGE_CLASS_W = 110
RANGE_ROW_GAP = 10
RANGE_GOLD, RANGE_GREEN, RANGE_RED, RANGE_GREY = (1, 0.82, 0), (0.25, 0.75, 0.25), (1, 0.13, 0.13), (0.55, 0.55, 0.55)
# The strip's own font objects: GameFontNormal for the band label, GameFontHighlightSmall for the segment names,
# both in enUS's Friz Quadrata, coloured per band.
RANGE_LABEL_FONT, RANGE_NAME_FONT = FONTS["GameFontNormal"], FONTS["GameFontHighlightSmall"]
# The client's own spell icon for each segment, from SpellMisc's SpellIconFileDataID in the pinned build. Melee heads
# with the main-hand weapon's own icon, the file the game's Attack button draws: INV_Sword_04 stands in for the weapon
# a player has equipped. Dead zone names no attack, so it has no tile.
RANGE_WEAPON = "Interface/Icons/INV_Sword_04.blp"
RANGE_ICONS = {
    "Charge": 132337,
    "Shoot Gun": 132222,
    "Shoot Bow": 132222,
    "Auto Shot": 132369,
    "Feral Charge": 132183,
    "Wrath": 136006,
    "Judgement": 135959,
    "Fire Blast": 135807,
    "Frostbolt": 135846,
    "Fireball": 135812,
    "Smite": 135924,
    "Fear": 136183,
    "Shadow Bolt": 136197,
    "Earth Shock": 136026,
    "Lightning Bolt": 136048,
}
# The hunter's four bands: (band label, colour, lit segment index or None), with the strip's segment names.
RANGE_HUNTER = ("Melee", "Dead zone", "Auto Shot")
RANGE_STATES = [
    ("Melee", RANGE_GOLD, 0),
    ("Dead zone", RANGE_RED, 1),
    ("Auto Shot", RANGE_GREEN, 2),
    ("Too far", RANGE_GREY, None),
]
# RAID_CLASS_COLORS, for the class names down the left of rangestrip-classes.png.
RAID_CLASS_COLORS = {
    "WARRIOR": (0.78, 0.61, 0.43),
    "PALADIN": (0.96, 0.55, 0.73),
    "HUNTER": (0.67, 0.83, 0.45),
    "ROGUE": (1.0, 0.96, 0.41),
    "PRIEST": (1.0, 1.0, 1.0),
    "SHAMAN": (0.0, 0.44, 0.87),
    "MAGE": (0.41, 0.8, 0.94),
    "WARLOCK": (0.58, 0.51, 0.79),
    "DRUID": (1.0, 0.49, 0.04),
}
# One row per class: the segments the class shows, and the band lit. The warrior carries a gun, the rogue and the
# hunter a bow, and the druid knows Feral Charge, so the rows show the same shapes the addon draws.
RANGE_CLASSES = [
    ("WARRIOR", ("Melee", "Dead zone", "Charge", "Shoot Gun"), 2),
    ("ROGUE", ("Melee", "Dead zone", "Shoot Bow"), 1),
    ("HUNTER", ("Melee", "Dead zone", "Auto Shot"), 2),
    ("DRUID", ("Melee", "Dead zone", "Feral Charge", "Wrath"), 3),
    ("PALADIN", ("Melee", "Judgement"), 1),
    ("MAGE", ("Melee", "Fire Blast", "Frostbolt", "Fireball"), 1),
    ("PRIEST", ("Melee", "Smite"), 1),
    ("WARLOCK", ("Melee", "Fear", "Shadow Bolt"), 1),
    ("SHAMAN", ("Melee", "Earth Shock", "Lightning Bolt"), 2),
]


def swing_bar(ui, canvas, x, y, label, fill, progress, time, out_of_range):
    """One SwingTimerFrameTemplate bar, with its own out of range look: 40% alpha and red labels."""
    bar = ui.canvas(RANGE_BAR_W, RANGE_BAR_H)
    bar.draw(ui.atlas("ui-swingtimerbar-background"), 0, 0, RANGE_BAR_W, RANGE_BAR_H)
    bar.draw(ui.atlas("ui-swingtimerbar-frame"), 0, 0, RANGE_BAR_W, RANGE_BAR_H)
    inner_w, inner_h = RANGE_BAR_W - 10, RANGE_BAR_H - 8
    if progress:
        bar.draw(ui.atlas(fill), 5, 4, inner_w * progress, inner_h)
        bar.draw(ui.atlas("ui-swingtimerbar-pip"), 5 + inner_w * progress - 2, 2, 4, inner_h + 4)
    colour = RANGE_RED if out_of_range else (1, 1, 1)
    bar.text(15, 0, label, Font(FRIZQT, 10, colour, (1, -1)), box_height=RANGE_BAR_H)
    bar.text(5, 0, time, Font(FRIZQT, 10, colour, (1, -1)), box_height=RANGE_BAR_H, justify="RIGHT", width=inner_w - 10)
    if out_of_range:
        bar.image.putalpha(bar.image.getchannel("A").point(lambda a: round(a * 0.4)))
    canvas.paste(bar, x, y)


def swing_timers(ui, canvas, y, lit):
    """Blizzard's Main Hand and Ranged bars, each faded while that swing cannot reach."""
    swing_bar(ui, canvas, 0, y, "Main Hand", "ui-swingtimerbar-filling-mainhand", 0, "0.0", lit != 0)
    swing_bar(
        ui,
        canvas,
        0,
        y + RANGE_BAR_H + RANGE_BAR_GAP,
        "Ranged",
        "ui-swingtimerbar-filling-ranged",
        0.45,
        "1.2",
        lit != 2,
    )


def fit_range_name(canvas, name, font, width):
    """A segment name as its FontString shows it: one line, cut with an ellipsis where it no longer fits."""
    if canvas.text_width(name, font) <= width:
        return name
    ellipsis = "..."
    if canvas.text_width(ellipsis, font) > width:
        return ""
    low, high = 0, len(name)
    while low < high:
        middle = (low + high + 1) // 2
        if canvas.text_width(name[:middle] + ellipsis, font) <= width:
            low = middle
        else:
            high = middle - 1
    return name[:low] + ellipsis


def range_segments(names):
    """A strip's segments as (name, icon): each names a spell, and Melee the equipped main-hand weapon."""
    return [(name, RANGE_WEAPON if name == "Melee" else RANGE_ICONS.get(name)) for name in names]


def rangestrip_widget(ui, names, lit, label, colour):
    """The strip in one band: equal segments along its top, each leading with its attack's icon, the lit one filled
    in the band's colour, and the band's name in its colour in the row under them."""
    segments = range_segments(names)
    segment_w = (RANGE_BAR_W - (len(segments) - 1) * RANGE_SEGMENT_GAP) / len(segments)
    c = ui.canvas(RANGE_BAR_W, RANGE_SEGMENT_H + RANGE_LABEL_H)
    y = 0
    for index, (name, icon) in enumerate(segments):
        sx = index * (segment_w + RANGE_SEGMENT_GAP)
        # The icon tile is the segment's height square, 1 clear of the bar, and only a segment with an attack has one.
        tile = RANGE_SEGMENT_H if icon else 0
        bx = sx + tile + (RANGE_ICON_GAP if tile else 0)
        bw = segment_w - tile - (RANGE_ICON_GAP if tile else 0)
        if tile:
            spell_icon(ui, c, icon, sx, y, tile)
            if index != lit:
                c.fill(sx, y, tile, tile, (0, 0, 0, 0.6))
            c.draw(ui.atlas("ui-swingtimerbar-frame"), sx, y, tile, tile)
        c.draw(ui.atlas("ui-swingtimerbar-background"), bx, y, bw, RANGE_SEGMENT_H)
        if index == lit:
            c.draw(
                ui.atlas("UI-HUD-CoolDownManager-Bar"),
                bx + 4,
                y + 3,
                bw - 8,
                RANGE_SEGMENT_H - 6,
                color=(*colour, 1),
            )
        c.draw(ui.atlas("ui-swingtimerbar-frame"), bx, y, bw, RANGE_SEGMENT_H)
        text_colour = (1, 1, 1) if index == lit else (0.5, 0.5, 0.5)
        font = replace(RANGE_NAME_FONT, color=text_colour)
        name_w = bw - 2 * RANGE_TEXT_INSET
        c.text(
            bx + RANGE_TEXT_INSET,
            y,
            fit_range_name(c, name, font, name_w),
            font,
            box_height=RANGE_SEGMENT_H,
            justify="CENTER",
            width=name_w,
        )
    c.text(
        0,
        RANGE_SEGMENT_H,
        label,
        replace(RANGE_LABEL_FONT, color=colour),
        box_height=RANGE_LABEL_H,
        justify="CENTER",
        width=RANGE_BAR_W,
    )
    return c


def rangestrip_state(ui, state):
    """The strip in one band, 6 below the lowest shown swing timer as UI/RangeStrip.lua docks it."""
    label, colour, lit = state
    widget = rangestrip_widget(ui, RANGE_HUNTER, lit, label, colour)
    timers = 2 * RANGE_BAR_H + RANGE_BAR_GAP
    c = ui.canvas(RANGE_BAR_W, timers + 6 + widget.height)
    swing_timers(ui, c, 0, lit)
    c.paste(widget, 0, timers + 6)
    return c


def rangestrip(ui):
    layers = []
    for index, state in enumerate(RANGE_STATES):
        widget = rangestrip_state(ui, state)
        layers.append((widget, index * RANGE_COL_W + (RANGE_COL_W - widget.width) / 2, 0))
    scene(ui, layers, MARGIN).save(OUT / "rangestrip.png")


def rangestrip_class_row(ui, class_name, names, lit):
    """One class's strip 6 below its Main Hand bar, its name in the class colour down the left."""
    label = names[lit]
    colour = RANGE_RED if label == "Dead zone" else RANGE_GREEN
    widget = rangestrip_widget(ui, names, lit, label, colour)
    c = ui.canvas(RANGE_CLASS_W + RANGE_BAR_W, RANGE_BAR_H + 6 + widget.height)
    swing_bar(ui, c, RANGE_CLASS_W, 0, "Main Hand", "ui-swingtimerbar-filling-mainhand", 0, "0.0", True)
    c.paste(widget, RANGE_CLASS_W, RANGE_BAR_H + 6)
    c.text(
        0,
        RANGE_BAR_H + 6,
        class_name.title(),
        Font(FRIZQT, 14, RAID_CLASS_COLORS[class_name], (1, -1)),
        box_height=widget.height,
        width=RANGE_CLASS_W - 12,
    )
    return c


def rangestrip_classes(ui):
    rows = [rangestrip_class_row(ui, *row) for row in RANGE_CLASSES]
    height = sum(row.height for row in rows) + RANGE_ROW_GAP * (len(rows) - 1)
    c = ui.canvas(max(row.width for row in rows), height)
    y = 0
    for row in rows:
        c.paste(row, 0, y)
        y += row.height + RANGE_ROW_GAP
    scene(ui, [(c, 0, 0)], MARGIN).save(OUT / "rangestrip-classes.png")


# UI/Nameplates.lua at the Medium size: a 190-wide plate less Blizzard's 12 inset each side, health 16 over a 2 gap
# and a 12 cast bar, name and level 4 above the bar, the target outlined and every other plate's bar darkened by
# Blizzard's own deselected overlay.
PLATE_W, PLATE_HEALTH, PLATE_CAST, PLATE_GAP = 166, 16, 12, 2
HOSTILE = (1.0, 0.0, 0.0)
FAIR = (1.0, 0.82, 0.0)
FIREBALL, REND, SUNDER = 135812, 132155, 132363
# A warrior in the Deadmines targeting a Defias Wizard mid Fireball: Deadmines mobs at their classic-db levels, casting
# what classic-db gives them. (name, level, level colour, health colour, health, target, (spell, icon, progress) or
# None, [(icon, stacks, remaining)]), drawn large when near, at (x, y) in pixels.
LEAD_PLATES = [
    (("Defias Pirate", 19, FAIR, HOSTILE, 1.0, False, None, []), False, 40, 230),
    (("Goblin Engineer", 18, FAIR, HOSTILE, 0.84, False, None, []), False, 1130, 390),
    (
        (
            "Defias Wizard",
            18,
            FAIR,
            HOSTILE,
            0.58,
            True,
            ("Fireball", FIREBALL, 0.6),
            [(REND, None, 0.4), (SUNDER, 3, 0.8)],
        ),
        True,
        320,
        200,
    ),
]
# The Deadmines loading-screen painting inside its frame and below the logo, so only the cave and ship show.
DEADMINES, LEAD_ART, LEAD_SIZE = 131833, (90, 500, 1960, 1552), (1600, 900)


def spell_icon(ui, canvas, fdid, x, y, size, crop=0.08):
    image = ui.texture(fdid)
    w, h = image.size
    canvas.draw(
        image.crop((round(crop * w), round(crop * h), round((1 - crop) * w), round((1 - crop) * h))), x, y, size, size
    )


def nameplate(ui, name, level, level_colour, colour, health, target, cast, debuffs):
    """One nameplate as UI/Nameplates.lua lays out Blizzard's, with the Health Percent option on."""

    c = ui.canvas(240, 120)
    x, w = 37, PLATE_W
    cast_y = 110 - PLATE_CAST
    y = cast_y - PLATE_GAP - PLATE_HEALTH
    # Retail's bar art as its default style lays it out: the trough 2 left, 3 above, 6 right and 6 below the bar,
    # and the target outline 1 outside the trough's top left and 3 inside its bottom right.
    c.draw(ui.atlas("UI-HUD-CoolDownManager-Bar-BG"), x - 2, y - 3, w + 8, PLATE_HEALTH + 9)
    c.draw(ui.atlas("UI-HUD-CoolDownManager-Bar"), x, y, w * health, PLATE_HEALTH, color=(*colour, 1))
    if target:
        c.draw(ui.atlas("UI-HUD-Nameplates-Selected"), x - 3, y - 4, w + 6, PLATE_HEALTH + 7)
    else:
        # Blizzard's own darkening of a bar that is neither the target nor the focus, 1 beyond the bar's top and
        # bottom as its XML anchors it.
        c.draw(ui.atlas("ui-hud-nameplates-deselected-overlay"), x, y - 1, w, PLATE_HEALTH + 2)
    c.text(
        x,
        y,
        f"{round(health * 100)}%",
        Font(FRIZQT, 11, (1, 1, 1), None, True),
        box_height=PLATE_HEALTH,
        justify="RIGHT",
        width=w - 4,
    )

    # The full name centred above the bar, and Blizzard's 28-wide level frame, without its box, 4 into its end.
    name_y = y - 4 - 14
    font = Font(FRIZQT, 14, (1, 1, 1), (1, -1))
    name_w = c.text_width(name, font)
    name_x = x + (w - name_w) / 2
    c.text(name_x, name_y, name, font)
    c.text(
        name_x + name_w - 4,
        name_y,
        str(level),
        Font(FRIZQT, 10, level_colour, None, True),
        box_height=14,
        justify="CENTER",
        width=28,
    )

    # Blizzard's own debuff tiles, untouched: 25 square, cooldown-manager mask and frame, stacks bottom right.
    for i, (fdid, count, remaining) in enumerate(debuffs):
        tx, ty = x + i * 25, name_y - 25
        tile = ui.canvas(25, 25)
        spell_icon(ui, tile, fdid, 0, 0, 25, crop=0)
        tile.fill(0, 0, 25, 25 * (1 - remaining), (0, 0, 0, 0.5))
        tile.mask(ui.atlas("UI-HUD-CoolDownManager-Mask").image, 0, 0, 25, 25)
        c.paste(tile, tx, ty)
        c.draw(ui.atlas("UI-HUD-CoolDownManager-IconOverlay"), tx - 6, ty - 5, 37, 35)
        if count:
            c.text(tx + 13, ty + 14, str(count), Font(ARIALN, 12, (1, 1, 1), None, True), justify="RIGHT", width=12)

    if cast:
        spell, fdid, progress = cast
        c.draw(ui.atlas("ui-castingbar-background"), x + 1, cast_y, w - 2, PLATE_CAST)
        c.draw(ui.atlas("ui-castingbar-filling-standard"), x, cast_y, w * progress, PLATE_CAST)
        c.draw(ui.atlas("ui-castingbar-pip"), x + w * progress - 2, cast_y, 4, PLATE_CAST)
        spell_icon(ui, c, fdid, x, cast_y, PLATE_CAST)
        c.text(x + PLATE_CAST + 3, cast_y, spell, Font(FRIZQT, 10, (1, 1, 1), None, True), box_height=PLATE_CAST)
    return c


def nameplates(ui):
    """The store lead: the painting softened and dimmed behind the plates, the target near and large."""
    near = Ui(build=UI_ART_BUILD, scale=4)
    art = ui.texture(DEADMINES).crop(LEAD_ART).convert("RGB").resize(LEAD_SIZE, Image.Resampling.LANCZOS)
    image = ImageEnhance.Brightness(art.filter(ImageFilter.GaussianBlur(3))).enhance(0.55)
    for plate, large, x, y in LEAD_PLATES:
        drawn = nameplate(near if large else ui, *plate).image
        image.paste(drawn, (x, y), drawn)
    image.save(OUT / "nameplates.png")


# UI/Tooltips.lua under Modern tooltips: the nine pieces cut from media/TooltipBorderModern.tga (PIECES, in sixteenths),
# with room under the last line for the health bar (EDGE, BOTTOM, HEIGHT, GAP, PADDING). Its fill and track are the
# game's cooldown bar, UI-HUD-CoolDownManager-Bar, 124x10 native and always 10 tall, the track at TRACK_SHADE.
TIP_PIECES = {
    "TopLeftCorner": (0, 7, 0, 7),
    "TopRightCorner": (9, 16, 0, 7),
    "BottomLeftCorner": (0, 7, 9, 16),
    "BottomRightCorner": (9, 16, 9, 16),
    "TopEdge": (7, 9, 0, 7),
    "BottomEdge": (7, 9, 9, 16),
    "LeftEdge": (0, 7, 7, 9),
    "RightEdge": (9, 16, 7, 9),
    "Center": (7, 9, 7, 9),
}
TIP_CORNER = 7
BAR_EDGE, BAR_BOTTOM, BAR_HEIGHT, BAR_GAP = 10, 11, 10, 10
BAR_PADDING = BAR_BOTTOM + BAR_HEIGHT + BAR_GAP - 10
BAR_TRACK_SHADE = 0.3
BAR = "UI-HUD-CoolDownManager-Bar"
BAR_TEXT = Font(ARIALN, 12, (1, 1, 1), None, outline=True)  # Number12FontOutline
GUILD = (0.6, 0.6, 0.6)
HORDE = (0.90, 0.05, 0.07)  # PLAYER_FACTION_COLORS[0]
SHAMAN = (0 / 255, 112 / 255, 221 / 255)  # ChrClasses SHAMAN ClassColor


def unit_tooltip(ui, lines, colour, health, text):
    """GameTooltip as UI/Tooltips.lua's Paint and HealthBar draw it, with `health` of the bar filled."""
    border = Image.open(ROOT / "media" / "TooltipBorderModern.tga").convert("RGBA")
    measure = ui.canvas(1, 1)
    fonts = [FONTS["GameTooltipHeaderText"]] + [FONTS["GameTooltipText"]] * (len(lines) - 1)
    width = math.ceil(max(measure.text_width(line.left, font) for line, font in zip(lines, fonts, strict=True)))
    width += 2 * TOOLTIP_PADDING
    inner = sum(font.height for font in fonts) + TOOLTIP_LINE_GAP * (len(lines) - 1)
    height = inner + 2 * TOOLTIP_PADDING + BAR_PADDING
    c = ui.canvas(width, height)
    k = TIP_CORNER
    rects = {
        "TopLeftCorner": (0, 0, k, k),
        "TopRightCorner": (width - k, 0, k, k),
        "BottomLeftCorner": (0, height - k, k, k),
        "BottomRightCorner": (width - k, height - k, k, k),
        "TopEdge": (k, 0, width - 2 * k, k),
        "BottomEdge": (k, height - k, width - 2 * k, k),
        "LeftEdge": (0, k, k, height - 2 * k),
        "RightEdge": (width - k, k, k, height - 2 * k),
        "Center": (k, k, width - 2 * k, height - 2 * k),
    }
    texel = border.width / 16
    for name, (left, right, top, bottom) in TIP_PIECES.items():
        piece = border.crop((round(left * texel), round(top * texel), round(right * texel), round(bottom * texel)))
        c.draw(piece, *rects[name])
    y = TOOLTIP_PADDING
    for line, font in zip(lines, fonts, strict=True):
        c.text(TOOLTIP_PADDING, y, line.left, font, line.color)
        y += font.height + TOOLTIP_LINE_GAP
    x, w, y = BAR_EDGE, width - 2 * BAR_EDGE, height - BAR_BOTTOM - BAR_HEIGHT
    bar = ui.atlas(BAR)
    c.draw(bar, x, y, w, BAR_HEIGHT, color=(*(v * BAR_TRACK_SHADE for v in colour), 1))
    # A StatusBar crops its texture to the value rather than squeezing it: draw the fill at the bar's own width, then
    # keep the shown part.
    full = ui.canvas(w, BAR_HEIGHT)
    full.draw(bar, 0, 0, w, BAR_HEIGHT, color=(*colour, 1))
    shown = full.image.crop((0, 0, max(1, round(full.image.width * health)), full.image.height))
    c.draw(shown, x, y, w * health, BAR_HEIGHT)
    c.text(x, y, text, BAR_TEXT, justify="CENTER", width=w, box_height=BAR_HEIGHT)
    return c


def tooltips(ui):
    red = ui.global_color("FACTION_RED_COLOR")[:3]
    npc = unit_tooltip(ui, [TooltipLine("Defias Pillager", red), TooltipLine("Level 14 Humanoid")], red, 0.72, "72%")
    player = [
        TooltipLine("Durin", SHAMAN),
        TooltipLine("<Forever Friends>", GUILD),
        TooltipLine("Level 20 Orc Shaman (Player)"),
        TooltipLine("Horde", HORDE),
    ]
    tip = unit_tooltip(ui, player, SHAMAN, 412 / 520, "412 / 520")
    scene(ui, [(npc, 0, 0), (tip, npc.width + 24, 0)], MARGIN).save(OUT / "tooltips.png")


def quest_abandon(ui):
    """Quests/QuestLog.lua's checklist, with its confirmation open above Abandon selected."""
    small, grey = FONTS["GameFontHighlightSmall"], FONTS["GameFontDisableSmall"]
    w, h = 380, 520
    canvas, x, y = basic_panel(ui, "Abandon quests", w, h)
    for label, bx, by, bw in [
        ("Select all", 16, 34, 110),
        ("Clear selection", 132, 34, 130),
        ("Previous", 16, 394, 110),
        ("Next", 252, 394, 110),
        ("Abandon selected (2)", 16, 480, 210),
        ("Cancel", 242, 480, 120),
    ]:
        state = "disabled" if label in ("Previous", "Next") else "normal"  # one page
        ui_panel_button(canvas, x + bx, y + by, bw, 24, label, state=state)
    quests = [
        "[17] Assessing the Threat",
        "[18] The Price of Shoes",
        "[21] Blackrock Menace",
        "[21] Selling Fish",
        "[23] Solomon's Law",
        "[25+] WANTED: Gath'Ilzogg",
    ]
    chosen = quests[2:4]
    for index, title in enumerate(quests):
        cy = y + 64 + index * 32
        canvas.draw(ui.texture("interface/buttons/ui-checkbox-up.blp"), x + 16, cy, 26, 26)
        if title in chosen:
            canvas.draw(ui.texture("interface/buttons/ui-checkbox-check.blp"), x + 16, cy, 26, 26)
        canvas.text(x + 44, cy + 13 - small.height, title, small)
        canvas.text(x + 44, cy + 13, "Redridge Mountains", grey)
    canvas.text(x, y + 400, "Page 1 of 1", small, justify="CENTER", width=w)
    note = "Choose quests to abandon. Nothing is removed until you confirm."
    for index, line in enumerate(wrap_text(canvas, note, small, 344)):
        canvas.text(x + 18, y + 428 + index * small.height, line, small)
    warning = "Abandon these quests? Their progress and associated quest items will be lost."
    lines = [*wrap_text(canvas, warning, small, 344), "", *chosen]
    confirm_height = len(lines) * small.height + 90
    confirm, cx, cy = basic_panel(ui, "Abandon quests", w, confirm_height)
    for index, line in enumerate(lines):
        confirm.text(cx + 18, cy + 36 + index * small.height, line, small)
    ui_panel_button(confirm, cx + 16, cy + confirm_height - 38, 210, 24, "Confirm abandon (2)")
    ui_panel_button(confirm, cx + w - 136, cy + confirm_height - 38, 120, 24, "Cancel")
    scene(ui, [(canvas, 0, 0), (confirm, 0, h - confirm_height - 50)], MARGIN).image.save(OUT / "quests.png")


# Chat: a docked ChatFrame1 with the Chat page's options on. The frame's own chrome is the stock ChatFrame art,
# which the client draws by FileDataID: it is the host's art, not the addon's, and no atlas covers that frame.
CHAT = Font(ARIALN, 14, (1, 1, 1), (1, -1))  # ChatFontNormal, inheriting NumberFont_Shadow_Med
CHAT_TAB = FONTS["GameFontNormalSmall"]  # ChatTabTemplate's ButtonText
CHAT_WIDTH, CHAT_LINE, CHAT_TEXT = 430, 14, 4
# Host chrome for the stock frame in UI_ART_BUILD, named so a stale pin reads: the client's own ChatFrame art.
CHAT_ART = {
    "background": 130937,  # Interface\ChatFrame\ChatFrameBackground
    "corner": 374189,  # Interface\ChatFrame\UI-ChatFrame-BorderCorner
    "left": 374190,  # Interface\ChatFrame\UI-ChatFrame-BorderLeft
    "top": 374191,  # Interface\ChatFrame\UI-ChatFrame-BorderTop
    "tab-bg-left": 374162,  # Interface\ChatFrame\ChatFrameTab-BGLeft
    "tab-bg-mid": 374164,  # Interface\ChatFrame\ChatFrameTab-BGMid
    "tab-bg-right": 374166,  # Interface\ChatFrame\ChatFrameTab-BGRight
    "tab-selected-left": 374174,  # Interface\ChatFrame\ChatFrameTab-SelectedLeft
    "tab-selected-mid": 374176,  # Interface\ChatFrame\ChatFrameTab-SelectedMid
    "tab-selected-right": 374178,  # Interface\ChatFrame\ChatFrameTab-SelectedRight
}
# The frame fades to DEFAULT_CHATFRAME_ALPHA (0.25) when the cursor is away; over the plain backdrop it is raised so
# the lines read, as a dark scene stands in for the game world here.
CHAT_ALPHA = 0.6
CHAT_TIMESTAMP = (0.5, 0.5, 0.5)  # GRAY_FONT_COLOR, the client's own secondary chat colour
CHAT_TYPE = {
    "channel": (1.0, 0.7529, 0.7529),  # ChatTypeInfo CHANNEL
    "guild": (0.25, 1.0, 0.25),  # GUILD
    "party": (2 / 3, 2 / 3, 1.0),  # PARTY
    "system": (1.0, 1.0, 0.0),  # SYSTEM
}
# RAID_CLASS_COLORS.
CHAT_CLASS = {
    "warrior": (0.78, 0.61, 0.43),
    "paladin": (0.96, 0.55, 0.73),
    "rogue": (1.0, 0.96, 0.41),
    "priest": (1.0, 1.0, 1.0),
}
# The tooltip quality colours, as the client wraps an item link's display text.
CHAT_ITEM_QUALITY = {0: "9d9d9d", 1: "ffffff", 2: "1eff00", 3: "0070dd", 4: "a335ee", 5: "ff8000"}


def chat_grey(text):
    """GRAY_FONT_COLOR: the level after a name, a fold's count, the divider's label and a timestamp."""
    return colored(text, CHAT_TIMESTAMP)


def chat_name(name, cls, level):
    """The client's bracketed sender, class-coloured by Chat/ClassLevels.lua with the level in grey inside it."""
    return f"[{colored(name, CHAT_CLASS[cls])} {chat_grey(str(level))}]"


def chat_item(ui, item_id):
    """An item link with Chat/ItemIcons.lua's icon: the 64-texel square crop's 5 to 59 box, at the line's height.
    The link's display text is what the player sees; the client's hyperlink payload is not part of a render."""
    item = ui.item(item_id)
    icon = f"|T{item.icon}:0:0:0:0:64:64:5:59:5:59|t"
    return f"|cff{CHAT_ITEM_QUALITY[item.quality]}{icon} [{item.name}]|r"


def chat_web(url):
    """Chat/WebLinks.lua's link: the address itself in its light blue, as the player reads it."""
    return colored(f"[{url}]", (0x66 / 255, 0xBB / 255, 1.0))


def chat_host(ui, key):
    """The stock ChatFrame's own art, by the FileDataID the client draws it with: host chrome, not the addon's.
    Read through _image because the public texture() refuses the client's pre-Legion chrome."""
    return ui._image(CHAT_ART[key])


def chat_additive(image):
    """An ADD-layer texture as straight alpha, so it lights the tab under it instead of painting its black."""
    r, g, b, a = image.split()
    light = ImageChops.multiply(ImageChops.lighter(ImageChops.lighter(r, g), b), a)
    out = image.copy()
    out.putalpha(light)
    return out


def chat_tabs(ui, canvas, x, y, names, selected=0):
    """ChatTabTemplate: Background left/mid/right 16x32, the selected tab's ADD layer in NORMAL_FONT_COLOR, and
    PanelTemplates_TabResize's width (the text + 20) with tabs one unit apart."""
    parts = {
        (kind, side): chat_host(ui, f"tab-{kind}-{side}")
        for kind in ("bg", "selected")
        for side in ("left", "mid", "right")
    }
    active = {side: chat_additive(parts["selected", side]) for side in ("left", "mid", "right")}
    for index, label in enumerate(names):
        width = max(32, canvas.text_width(label, CHAT_TAB) + 20)
        alpha = 1.0 if index == selected else 0.6
        canvas.draw(parts["bg", "left"], x - 2, y, 16, 32, (1, 1, 1, alpha))
        canvas.draw(parts["bg", "mid"], x + 14, y, width - 28, 32, (1, 1, 1, alpha))
        canvas.draw(parts["bg", "right"], x + width - 14, y, 16, 32, (1, 1, 1, alpha))
        if index == selected:
            canvas.draw(active["left"], x - 2, y, 16, 32, (*NORMAL, alpha))
            canvas.draw(active["mid"], x + 14, y, width - 28, 32, (*NORMAL, alpha))
            canvas.draw(active["right"], x + width - 14, y, 16, 32, (*NORMAL, alpha))
        canvas.text(x, y + 16, label, CHAT_TAB, justify="CENTER", width=width)
        x += width + 1


def chat_frame(ui, rows, tabs, selected=0):
    """A docked ChatFrame1: tabs over FloatingBorderedFrame's background and border, lines bottom-aligned.
    `rows` are (kind, text, colour), a "divider" row drawn in its own grey."""
    probe = ui.canvas(1, 1)
    laid = []
    for kind, text, colour in rows:
        lines = [text] if kind == "divider" else wrap_text(probe, text, CHAT, CHAT_WIDTH - 2 * CHAT_TEXT - 8)
        laid.append((lines, colour))
    total = CHAT_LINE * sum(len(lines) for lines, _ in laid)
    height = max(120, total + 12)
    canvas = ui.canvas(CHAT_WIDTH + 26, height + 48)
    left, top = 6, 36
    bg_x, bg_y, bg_w, bg_h = left - 2, top + 3, CHAT_WIDTH + 17, height - 9
    canvas.draw(
        chat_host(ui, "background"),
        bg_x,
        bg_y,
        bg_w,
        bg_h,
        (0, 0, 0, CHAT_ALPHA),
    )
    # FloatingBorderedFrame's border: 8-square corners 4 outside the background, 16-wide edges that tile along it
    # (the art is uniform on that axis, so drawing the edge at the length is the same pixels).
    corner = chat_host(ui, "corner")
    edge_left = chat_host(ui, "left")
    edge_top = chat_host(ui, "top")
    shade = (1, 1, 1, CHAT_ALPHA)
    canvas.draw(corner, bg_x - 4, bg_y - 4, 8, 8, shade)
    canvas.draw(corner, bg_x + bg_w - 4, bg_y - 4, 8, 8, shade, flip_h=True)
    canvas.draw(corner, bg_x - 4, bg_y + bg_h - 4, 8, 8, shade, flip_v=True)
    canvas.draw(corner, bg_x + bg_w - 4, bg_y + bg_h - 4, 8, 8, shade, flip_h=True, flip_v=True)
    canvas.draw(edge_left, bg_x - 4, bg_y + 4, 16, bg_h - 8, shade)
    canvas.draw(edge_left, bg_x + bg_w - 12, bg_y + 4, 16, bg_h - 8, shade, flip_h=True)
    canvas.draw(edge_top, bg_x + 4, bg_y - 4, bg_w - 8, 16, shade)
    canvas.draw(edge_top, bg_x + 4, bg_y + bg_h - 12, bg_w - 8, 16, shade, flip_v=True)
    chat_tabs(ui, canvas, left, bg_y - 32, tabs, selected)
    y = bg_y + bg_h - 6 - total
    for lines, colour in laid:
        for line in lines:
            canvas.text(bg_x + 2 + CHAT_TEXT, y, line, CHAT, colour)
            y += CHAT_LINE
    return canvas


def chat(ui):
    """The chat window with the Chat options on: short headers, class colours with levels, an item icon, a folded
    repeat, a mention marker, a web link, and the divider above the lines that survived a /reload."""
    members = {
        "ironquill": chat_name("Ironquill", "rogue", 37),
        "tamsin": chat_name("Tamsin", "paladin", 38),
        "oakhelm": chat_name("Oakhelm", "warrior", 42),
        "mirabelle": chat_name("Mirabelle", "priest", 41),
    }
    ring = chat_item(ui, 281927)  # Boulderheart Band, a level 22 rare from the Forever build
    url = "https://www.wowhead.com/classic/item=281927"
    rows = [
        (
            "line",
            chat_grey("13:58") + f" [G] {members['oakhelm']}: anyone up for a Deadmines run tonight?",
            CHAT_TYPE["guild"],
        ),
        (
            "line",
            chat_grey("14:01") + f" [Trade] {members['ironquill']}: WTS {ring} 45s, pst {chat_grey('x3')}",
            CHAT_TYPE["channel"],
        ),
        (
            "line",
            chat_grey("14:02") + f" [General] {members['tamsin']}: anyone know where the Defias traitor is?",
            CHAT_TYPE["channel"],
        ),
        (
            "line",
            chat_grey("14:03") + f" [G] {members['oakhelm']}: price list here {chat_web(url)}",
            CHAT_TYPE["guild"],
        ),
        ("line", chat_grey("14:04") + " Aldric has come online.", CHAT_TYPE["system"]),
        ("divider", atlas_markup("communities-chat-date-line", 165, 8) + " Before your /reload", CHAT_TIMESTAMP),
        (
            "line",
            chat_grey("14:09")
            + f" [P] {members['mirabelle']}: "
            + atlas_markup("communities-icon-chat", 12, 12)
            + f" {colored('Caldwyn', NORMAL)} can you pull the next pack? I'm out of mana",
            CHAT_TYPE["party"],
        ),
    ]
    scene(ui, [(chat_frame(ui, rows, ("General", "Combat Log")), 0, 0)], MARGIN).save(OUT / "chat.png")


# Features/RecipeScout.lua's card, UI/RecipeScoutCard.lua: a GameTooltip anchored TOP to UIParent, 110 below the top
# edge, naming the nearest source, then "Recipes you can learn" and each recipe line in white. Its text is a live
# capture's in Goldshire: Tharynn Bouden sells Recipe: Longjaw Mud Snapper (spell 7753 in Data/RecipeScoutRecipes.lua),
# and a second source in range gives the card a second page. The world behind it is the Eastern Kingdoms loading
# screen, Map 0's LoadingScreens row 4, cropped inside its frame at the map's 2:1.
EASTERN_KINGDOMS, RECIPE_ART, RECIPE_SIZE = 7963776, (300, 300, 2500, 1400), (300, 150)
RECIPE_CARD = [
    TooltipLine("Tharynn Bouden", NORMAL),
    TooltipLine("Recipes you can learn", NORMAL),
    TooltipLine("Vendor - Longjaw Mud Snapper"),
    TooltipLine("Scroll for more (1/2)", NORMAL),
    TooltipLine("Click to set a waypoint", NORMAL),
]


def recipescout(ui):
    """The recipe card over the world."""
    width, height = RECIPE_SIZE
    canvas = ui.canvas(width, height)
    art = (
        ui.texture(EASTERN_KINGDOMS).crop(RECIPE_ART).convert("RGB").resize(canvas.image.size, Image.Resampling.LANCZOS)
    )
    canvas.image = ImageEnhance.Brightness(art.filter(ImageFilter.GaussianBlur(3))).enhance(0.55).convert("RGBA")
    card = tooltip(ui, RECIPE_CARD)
    canvas.paste(card, (width - card.width) // 2, (height - card.height) // 2)
    canvas.image.save(OUT / "recipescout.png")


UI_ART_BUILD = "1.60.1.70124"


def main():
    ui = Ui(build=UI_ART_BUILD, scale=2)
    quest_abandon(ui)
    chat(ui)
    gear(ui)
    menu(ui)
    exploration(ui)
    zone_levels(ui)
    dungeonmap(ui)
    junk(ui)
    campsite(ui)
    campfire_buff(ui)
    editmode(ui)
    rangestrip(ui)
    rangestrip_classes(ui)
    nameplates(ui)
    tooltips(ui)
    recipescout(ui)


if __name__ == "__main__":
    main()
