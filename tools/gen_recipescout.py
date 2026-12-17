"""Generate the recipe tables Recipe Scout reads: what each recipe's trainers teach and what each scroll needs.

Usage: python3 tools/gen_recipescout.py [--offline | --refresh | --check]

Two sources, both pinned below:

- The SkillUp Forever catalogue (GPL-3.0-or-later) at SKILLUP_COMMIT: its Recipes.lua, Trainer.lua and Sources.lua,
  which carry the trainer syllabuses, a recipe's profession, the skill and level a trainer asks for and the scroll
  drops QuestieDB lacks. They are fetched once into tools/.cache and read with LuaJIT, never executed from the network.
  The catalogue credits the CMaNGOS classic-db and Forever's own skill-line data.
- Forever's DB2 tables at BUILD (wago.tools): ItemEffect and ItemXItemEffect link a scroll to the spell it teaches
  (which keeps alternate patterns), ItemSparse gives each pattern's skill, ability, level and reputation, and
  FactionTemplate and SkillLine map reputations and parent professions.

It writes Data/RecipeScoutRecipes.lua (trainer sets, trainer abilities, named drops and recipes) and
Data/RecipeScoutPatterns.lua (each pattern's requirements). Locations, names and vendor lists are the installed
QuestieDB's, read in game.
"""

import argparse
import subprocess
import sys
import urllib.error
from collections import defaultdict
from pathlib import Path

try:
    from tools.forever_tools import wago
    from tools.forever_tools.fsio import atomic_write
except ModuleNotFoundError:
    from forever_tools import wago
    from forever_tools.fsio import atomic_write
from gen_classspells import BUILD, CACHE, USER_AGENT, db2

ROOT = Path(__file__).resolve().parent.parent
SKILLUP_COMMIT = "9b853b5ceefbe704e80d477d85ad06bee002a9e5"
SKILLUP_URL = f"https://raw.githubusercontent.com/cjber/skillup-forever/{SKILLUP_COMMIT}/Data/{{name}}.lua"
SKILLUP_CACHE = CACHE / f"skillup-forever-{SKILLUP_COMMIT[:7]}"
CATALOGUE = ("Recipes", "Trainer", "Sources")
RECIPES = ROOT / "Data" / "RecipeScoutRecipes.lua"
PATTERNS = ROOT / "Data" / "RecipeScoutPatterns.lua"
# The item flag that marks a pattern the catalogue's own rows already name (ItemSparse.Flags_0).
SKIPPED_FLAG = 0x10

SOURCES = (
    "-- Source: the SkillUp Forever catalogue at " + SKILLUP_COMMIT + " (GPL-3.0-or-later),\n"
    "-- which credits the CMaNGOS classic-db and Blizzard's profession tables; see THIRD_PARTY.md.\n"
)

# Prints the recipe tables from the catalogue's three files, loaded as SkillUp Forever loads them.
RECIPES_LUA = r"""
local source = assert(arg[1])
local data = {}
for _, file in ipairs({ "Recipes", "Trainer", "Sources" }) do
	assert(loadfile(source .. "/" .. file .. ".lua"))("SkillUpForever", data)
end

local function sortedKeys(t)
	local keys = {}
	for key in pairs(t) do
		keys[#keys + 1] = key
	end
	table.sort(keys)
	return keys
end

local function list(name, rows, format)
	print("-- stylua: ignore")
	print("ns." .. name .. " = {")
	for _, key in ipairs(sortedKeys(rows)) do
		print(("\t[%d] = %s,"):format(key, format(rows[key])))
	end
	print("}")
end

print("-- Trainer set -> the trainer NPC IDs that teach it.")
list("RecipeScoutTrainerSets", data.TrainerSets, function(set)
	return "{ " .. table.concat(set, ", ") .. " }"
end)
print("-- Trainer NPC -> the ability a player needs to use it (a specialisation trainer).")
list("RecipeScoutTrainerAbilities", data.TrainerAbilities, tostring)
print("-- Scroll -> NPCs that drop it, for scrolls QuestieDB has no named drop for.")
list("RecipeScoutNamedDrops", data.ScrollDrops, function(sources)
	local npcs = {}
	for _, sourceRow in ipairs(sources) do
		npcs[#npcs + 1] = sourceRow[1]
	end
	return "{ " .. table.concat(npcs, ", ") .. " }"
end)

-- Each route has its own requirement even when a scroll and a trainer teach the same spell.
local rows = {}
for spell, recipe in pairs(data.RecipeData) do
	local scroll = data.RecipeScrolls[spell]
	local set = data.RecipeTrainerSets[spell]
	if set or scroll then
		rows[spell] = ("{ %d, %d, %d, %d }"):format(
			recipe.skillLine,
			set or 0,
			set and data.TrainerFees[spell][2] or 0,
			data.TrainerLevels[spell] or 0
		)
	end
end
print("-- Spell -> profession, trainer set, trainer skill, trainer level.")
list("RecipeScoutRecipes", rows, tostring)
"""

# Prints one line per catalogue recipe: spell, profession, scroll item and skill, and the scroll's ability.
CATALOGUE_LUA = r"""
local source = assert(arg[1])
local n = {}
for _, file in ipairs({ "Recipes", "Trainer", "Sources" }) do
	assert(loadfile(source .. "/" .. file .. ".lua"))("", n)
end
for spell, recipe in pairs(n.RecipeData) do
	local pattern = n.RecipeScrolls[spell]
	if pattern or n.RecipeTrainerSets[spell] then
		print(spell, recipe.skillLine, pattern and pattern[1] or 0, pattern and pattern[2] or 0,
			pattern and n.ScrollAbilities[pattern[1]] or 0)
	end
end
"""


def catalogue(refresh=False, offline=False):
    """The folder holding the pinned catalogue files, fetched into the cache when they are not there."""
    for name in CATALOGUE:
        wago.fetch(
            SKILLUP_URL.format(name=name),
            SKILLUP_CACHE / f"{name}.lua",
            user_agent=USER_AGENT,
            refresh=refresh,
            offline=offline,
            timeout=120,
        )
    return SKILLUP_CACHE


def luajit(script, folder):
    return subprocess.run(["luajit", "-", str(folder)], input=script, capture_output=True, text=True, check=True).stdout


def render_recipes(folder):
    return (
        "-- Generated by tools/gen_recipescout.py; do not edit.\n"
        + SOURCES
        + "-- Spell and trainer IDs only; trainer names and places are QuestieDB's, read in game.\n"
        "-- luacheck: ignore 631\n"
        "---@type string, TFNamespace\n"
        "local _, ns = ...\n" + luajit(RECIPES_LUA, folder)
    )


def render_patterns(folder, options):
    """Every teachable scroll: the catalogue's own patterns plus the alternate ones the DB2 item links add."""
    professions = {}
    patterns = defaultdict(dict)
    for line in luajit(CATALOGUE_LUA, folder).splitlines():
        spell, profession, item, skill, ability = map(int, line.split())
        professions[spell] = profession
        if item:
            patterns[spell][item] = (skill, ability, 0, 0, 0)

    def rows(name):
        return db2(name, BUILD, **options)

    effects = {int(r["ID"]): int(r["SpellID"]) for r in rows("ItemEffect") if int(r["SpellID"]) in professions}
    links = defaultdict(set)
    for r in rows("ItemXItemEffect"):
        spell = effects.get(int(r["ItemEffectID"]))
        if spell:
            links[int(r["ItemID"])].add(spell)
    for r in rows("ItemSparse"):
        item = int(r["ID"])
        if item not in links or int(r["Flags_0"]) & SKIPPED_FLAG:
            continue
        for spell in links[item]:
            if int(r["RequiredSkill"]) != professions[spell] or int(r["RequiredSkillRank"]) <= 0:
                continue
            rep = int(r["MinFactionID"])
            patterns[spell][item] = (
                int(r["RequiredSkillRank"]),
                int(r["RequiredAbility"]),
                max(0, int(r["RequiredLevel"])),
                rep,
                int(r["MinReputation"]) + 1 if rep else 0,
            )
    out = [
        "-- Generated by tools/gen_recipescout.py; do not edit.",
        f"-- Source: Forever {BUILD} ItemEffect, ItemXItemEffect, ItemSparse, FactionTemplate and SkillLine from",
        "-- wago.tools, over the recipes of the SkillUp Forever catalogue (GPL-3.0-or-later); see THIRD_PARTY.md.",
        "---@type string, TFNamespace",
        "local _, ns = ...",
        "-- Each pattern lists item, skill, ability, character level, reputation faction and standing.",
        "-- stylua: ignore",
        "ns.RecipeScoutPatterns = {",
    ]
    for spell, choices in sorted(patterns.items()):
        out.append(f"\t[{spell}] = {{")
        for item, requirements in sorted(choices.items()):
            out.append("\t\t{ " + ", ".join(map(str, (item, *requirements))) + " },")
        out.append("\t},")
    out += ["}", "-- A reputation's faction template -> the faction whose standing it asks for.", "-- stylua: ignore"]
    out.append("ns.RecipeScoutReputations = {")
    reputations = {r[3] for items in patterns.values() for r in items.values() if r[3]}
    for r in sorted(rows("FactionTemplate"), key=lambda r: int(r["ID"])):
        if int(r["Faction"]) in reputations:
            out.append(f"\t[{r['ID']}] = {r['Faction']},")
    out += [
        "}",
        "-- A profession's skill line -> its parent profession.",
        "-- stylua: ignore",
        "ns.RecipeScoutParentSkills = {",
    ]
    lines = set(professions.values())
    for r in sorted(rows("SkillLine"), key=lambda r: int(r["ID"])):
        if int(r["ParentSkillLineID"]) in lines:
            out.append(f"\t[{r['ID']}] = {r['ParentSkillLineID']},")
    out += ["}", ""]
    return "\n".join(out)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--refresh", action="store_true", help="download the pinned sources again")
    mode.add_argument("--offline", action="store_true", help="require the cached sources")
    mode.add_argument("--check", action="store_true", help="fail if the generated files are out of date")
    args = parser.parse_args()
    options = {"refresh": args.refresh, "offline": args.offline}
    folder = catalogue(**options)
    outputs = {RECIPES: render_recipes(folder), PATTERNS: render_patterns(folder, options)}
    for path, text in outputs.items():
        name = path.relative_to(ROOT)
        if args.check:
            if path.read_text(encoding="utf-8") != text:
                sys.exit(f"gen_recipescout: {name} is out of date")
            print(f"{name} is up to date")
        else:
            atomic_write(path, text)
            print(f"wrote {name}")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError, urllib.error.URLError) as error:
        sys.exit(f"gen_recipescout: {error}")
