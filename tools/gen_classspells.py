#!/usr/bin/env python3
"""Generate what each class trainer teaches and what each hunter pet family can learn, for the pinned Forever client.

Forever's spellbook lists only the spells you know, and its client holds no trainer lists: those live on the
server. CMaNGOS classic-db, pinned below, has the original game's class trainers (creature_template
TrainerType 0 with a TrainerClass) and what each teaches (npc_trainer, plus npc_trainer_template through
TrainerTemplateId), with the level and fee. A row there names the trainer's teaching spell, which the Classic
Era client resolves to the spell you learn (SpellEffect LEARN_SPELL); Forever's client drops most teaching
spells, so its own SpellEffect only fills in the rest. Forever's SkillLineAbility then puts each learned spell
on its class skill line (the spellbook tab), kept by SkillLine ID as the tab's name is in the client's locale,
and names the races it is for. Where a spell follows a rank (by its "Rank N" subtext) that no trainer
teaches, such as a talent, a quest reward or a starting spell, the class's needs table names that rank for the
spell: it has to be known first. A later trained rank carries the need on through the trained ranks before it,
because the client can stop counting a lower rank as known once a higher one replaces it, while an untrained rank
starts the chain again with the rank before it. A rank no trainer teaches still gets its entry, so a spell only a
trainer visit records is gated too.

A learned spell Forever's client doesn't know, or that sits on no class skill line, is left out and counted;
so are rows gated on a skill rank (rogue poisons). A trainer visit in game records the server's own list,
which wins over this one.

The hunter Pet tab works the same way from the client's own data: CreatureFamily's PetFoodMask marks the
tameable families, each with a family skill line and the generic pet line, SkillLineAbility lists the ranks
those lines teach, SpellLevels gives each rank's pet level and SkillLineAbility's CharacterPoints_1 gives its
training point cost. A rank with no level (a passive, a talent or a server-side speed spell) is left out and
counted; a cost the client leaves out stays nil, and the tooltip omits it. A trainer visit records the server's
own pet list, which wins over this one.

The dump also says which NPCs train each class, a fact neither QuestieDB nor AtlasLoot records, so each class keeps
its trainers' NPC IDs and nothing else about them: a trainer's name and where it stands are read from the installed
QuestieDB in game (Integrations/QuestieSource.lua).
"""

import argparse
import gzip
import re
import sys
import textwrap
import urllib.error
from collections import Counter, defaultdict
from pathlib import Path

try:
    from tools.forever_tools import wago
except ModuleNotFoundError:
    from forever_tools import wago

BUILD = "1.60.1.71619"
# Forever's client leaves out the trainers' teaching spells; Classic Era keeps them, with the same IDs.
TEACH_BUILD = "1.15.9.70003"
CLASSICDB_COMMIT = "ec4f596146be6467ea93c57397858e329e2db852"
CLASSICDB_URL = (
    f"https://raw.githubusercontent.com/cmangos/classic-db/{CLASSICDB_COMMIT}/Full_DB/ClassicDB_1_12_1_z2815.sql.gz"
)
ROOT = Path(__file__).resolve().parent.parent
USER_AGENT = "TweaksForever/1.0"
CACHE = ROOT / "tools" / ".cache"
CLASSICDB_CACHE = CACHE / f"classicdb-{CLASSICDB_COMMIT[:7]}.sql.gz"
OUTPUT = ROOT / "Data" / "ClassSpells.lua"
# ChrClasses ID -> the class token UnitClass returns.
CLASSES = {
    1: "WARRIOR",
    2: "PALADIN",
    3: "HUNTER",
    4: "ROGUE",
    5: "PRIEST",
    7: "SHAMAN",
    8: "MAGE",
    9: "WARLOCK",
    11: "DRUID",
}
LEARN_SPELL = 36
RANK = re.compile(r"Rank (\d+)")
CLASS_CATEGORY = 7  # SkillLine.CategoryID of class skill lines (spellbook tabs), pet families included
# SkillLineAbility's CharacterPoints_1 is a pet ability rank's training point cost (Petopia's per-rank costs match
# it exactly). Read with [] so a renamed or missing column fails instead of baking nil.
PET_TRAINING_COST = "CharacterPoints_1"
# creature_template, npc_trainer and npc_trainer_template columns read, by position.
ENTRY, NAME, TRAINER_TYPE, TRAINER_CLASS, TRAINER_TEMPLATE = 0, 1, 71, 73, 75
SPELL, COST, REQ_SKILL, LEVEL = 1, 2, 3, 5
CREATURE_COLUMNS = 87
TRAINER_UNUSED = re.compile(r"\[UNUSED\]|\*Temp\*|^World .* Trainer$")


def db2(name, build, refresh=False, offline=False):
    return wago.db2_rows(
        name, build, CACHE, user_agent=USER_AGENT, refresh=refresh, offline=offline, timeout=600, required=["ID"]
    )


def classicdb(refresh=False, offline=False):
    """The dump's INSERT lines for the trainer tables, by table."""
    wago.fetch(
        CLASSICDB_URL,
        CLASSICDB_CACHE,
        user_agent=USER_AGENT,
        refresh=refresh,
        offline=offline,
        timeout=300,
        validate=gzip.decompress,
    )
    tables = {"creature_template": [], "npc_trainer": [], "npc_trainer_template": []}
    with gzip.open(CLASSICDB_CACHE, "rt", encoding="utf-8", errors="replace") as dump:
        for line in dump:
            for table, rows in tables.items():
                if line.startswith(f"INSERT INTO `{table}` VALUES "):
                    rows.extend(values(line))
    if not all(tables.values()):
        raise ValueError(f"{CLASSICDB_CACHE.name}: a trainer table is missing")
    return tables


def trainers(trainer_class, class_id):
    """A class's trainer NPC entries in order; the unused templates are dropped, and counted."""
    found, unused = [], 0
    for entry, (klass, name) in sorted(trainer_class.items()):
        if klass != class_id:
            continue
        if TRAINER_UNUSED.search(name):
            unused += 1
        else:
            found.append(entry)
    return found, unused


def values(line):
    """The rows of one extended INSERT, as lists of strings (quoted strings unescaped, NULL kept as text)."""
    rows, row, field, i = [], [], [], line.index(" VALUES ") + len(" VALUES ")
    quoted = depth = 0
    while i < len(line):
        char = line[i]
        if quoted:
            if char == "\\":
                field.append(line[i + 1])
                i += 1
            elif char == "'" and line[i + 1 : i + 2] == "'":
                field.append("'")
                i += 1
            elif char == "'":
                quoted = 0
            else:
                field.append(char)
        elif char == "'":
            quoted = 1
        elif char == "(" and not depth:
            depth, row, field = 1, [], []
        elif char in ",)" and depth:
            row.append("".join(field))
            field = []
            if char == ")":
                rows.append(row)
                depth = 0
        elif depth:
            field.append(char)
        i += 1
    return rows


def teachings(*effect_tables):
    """Teaching spell -> the spells it teaches, from the first table that has an entry for it."""
    taught = {}
    for rows in effect_tables:
        found = defaultdict(set)
        for row in rows:
            if int(row["Effect"]) == LEARN_SPELL and int(row["DifficultyID"]) == 0:
                found[int(row["SpellID"])].add(int(row["EffectTriggerSpell"]))
        for spell, learned in found.items():
            taught.setdefault(spell, learned)
    return taught


def race_ids(masks, races):
    """The playable races a SkillLineAbility row allows, or None for all of them. The mask is 64 bits over
    ChrRaces.PlayableRaceBit, exported as two signed halves."""
    bits = {int(r["ID"]): int(r["PlayableRaceBit"]) for r in races if int(r["PlayableRaceBit"]) >= 0}
    allowed = set()
    for low, high in masks:
        mask = (low & 0xFFFFFFFF) | ((high & 0xFFFFFFFF) << 32)
        if mask in (0, 0xFFFFFFFFFFFFFFFF):
            return None
        allowed |= {race for race, bit in bits.items() if mask >> bit & 1}
    return None if allowed >= set(bits) else sorted(allowed)


def offers(tables):
    """(class, trainer spell) -> Counter of (level, fee) over every class trainer teaching it, plus the class
    trainers themselves by entry."""
    trainer_rows = {}
    for row in tables["creature_template"]:
        if len(row) != CREATURE_COLUMNS:
            raise ValueError(f"creature_template: {len(row)} columns, expected {CREATURE_COLUMNS}")
        if row[TRAINER_TYPE] == "0" and int(row[TRAINER_CLASS]) in CLASSES:
            trainer_rows[int(row[ENTRY])] = (int(row[TRAINER_CLASS]), int(row[TRAINER_TEMPLATE]), row[NAME])
    lists = defaultdict(list)
    for row in tables["npc_trainer"]:
        lists[("npc", int(row[0]))].append(row)
    for row in tables["npc_trainer_template"]:
        lists[("template", int(row[0]))].append(row)
    seen: defaultdict[tuple[int, int], Counter[tuple[int, int]]] = defaultdict(Counter)
    skill_gated = set()
    for entry, (klass, template, _name) in trainer_rows.items():
        for row in lists[("npc", entry)] + lists[("template", template)]:
            if row[REQ_SKILL] != "0":
                skill_gated.add((klass, int(row[SPELL])))
            elif int(row[LEVEL]) > 0:
                seen[(klass, int(row[SPELL]))][(int(row[LEVEL]), int(row[COST]))] += 1
    trainer_class = {entry: (klass, name) for entry, (klass, _template, name) in trainer_rows.items()}
    return seen, trainer_class, len(skill_gated)


def ranks(abilities, names, subtexts, bit):
    """(skill line, name, rank) -> this class's spells of that rank, from the client's "Rank N" subtext."""
    found = defaultdict(set)
    for spell, rows in abilities.items():
        rank = RANK.fullmatch(subtexts.get(spell, ""))
        for row in rows:
            if rank and spell in names and for_class(row, bit):
                found[(int(row["SkillLine"]), names[spell], int(rank[1]))].add(spell)
    return found


def for_class(row, bit):
    return int(row["ClassMask"]) in (0, -1) or int(row["ClassMask"]) & bit


def rank_needs(trained, by_rank):
    """Spell ID -> sorted earlier ranks that must be known first, with untrained ranks restarting the chain."""
    chains = defaultdict(dict)
    for (line, name, rank), spells in by_rank.items():
        chains[(line, name)][rank] = spells
    result = {}
    for ranks in chains.values():
        needs = {}
        for rank in sorted(ranks):
            previous = ranks.get(rank - 1, set())
            taught = previous & trained
            inherited = needs.get(rank - 1, set())
            needed = (inherited and inherited | taught) if taught else previous
            needs[rank] = needed
            if needed:
                for spell in ranks[rank] & trained or ranks[rank]:
                    result[spell] = sorted(needed)
    return result


def generate(tables, taught, forever):
    """Per class token: its skill line IDs, rows of (spell, level, fee, skill line ID, races), needs by spell ID,
    plus its trainer NPC entries."""
    names = {int(r["ID"]): r["Name_lang"] for r in forever["SpellName"]}
    subtexts = {int(r["ID"]): r["NameSubtext_lang"] for r in forever["Spell"]}
    # Lines are baked by ID: their names are the client's locale, so an English name matches no other client's tab.
    lines = {
        int(r["ID"])
        for r in forever["SkillLine"]
        if int(r["CategoryID"]) == CLASS_CATEGORY and not r["DisplayName_lang"].startswith("Pet - ")
    }
    abilities = defaultdict(list)
    for row in forever["SkillLineAbility"]:
        if int(row["SkillLine"]) in lines:
            abilities[int(row["Spell"])].append(row)
    seen, trainer_class, skill_gated = offers(tables)
    learned = defaultdict(Counter)
    for (klass, spell), counts in seen.items():
        for spell_id in taught.get(spell, {spell}):
            learned[(klass, spell_id)].update(counts)
    stats = Counter(trainers=len(trainer_class), skill_gated=skill_gated)
    result = {}
    for klass, token in CLASSES.items():
        bit = 1 << (klass - 1)
        by_rank = ranks(abilities, names, subtexts, bit)
        trained = {spell for k, spell in learned if k == klass}
        rows = []
        for spell in sorted(trained):
            if spell not in names:
                stats["not_in_client"] += 1
                continue
            own = [r for r in abilities[spell] if for_class(r, bit)]
            if not own:
                stats["no_class_line"] += 1
                continue
            line_ids = sorted({int(r["SkillLine"]) for r in own})
            if len(line_ids) > 1:
                raise ValueError(f"{token} {spell}: on several class lines {line_ids}")
            # Duplicate trainers almost always agree; take the most common (level, fee), cheaper on a tie.
            level, cost = min(learned[(klass, spell)].items(), key=lambda kv: (-kv[1], kv[0]))[0]
            races = race_ids([(int(r["RaceMasks_0"]), int(r["RaceMasks_1"])) for r in own], forever["ChrRaces"])
            rows.append((spell, level, cost, line_ids[0], races))
        used = sorted({line for _, _, _, line, _ in rows})
        needs = rank_needs(trained, {key: spells for key, spells in by_rank.items() if key[0] in used})
        class_trainers, unused = trainers(trainer_class, klass)
        stats["unused"] += unused
        stats["kept"] += len(class_trainers)
        result[token] = (used, sorted(rows, key=lambda row: row[:2]), needs, class_trainers)
        stats[token] = len(rows)
    return result, stats


def generate_pets(forever, stats):
    """Per hunter pet family ID: its pet skill line IDs and rows of (spell, pet level, training points)."""
    lines = {int(row["ID"]): row for row in forever["SkillLine"]}
    abilities = defaultdict(list)
    for row in forever["SkillLineAbility"]:
        abilities[int(row["SkillLine"])].append(row)
    levels = {}
    for row in forever["SpellLevels"]:
        if int(row["DifficultyID"]) == 0:
            level = int(row["SpellLevel"]) or int(row["BaseLevel"])
            levels[int(row["SpellID"])] = level
    names = {int(row["ID"]): row["Name_lang"] for row in forever["SpellName"]}
    subtexts = {int(row["ID"]): row["NameSubtext_lang"] for row in forever["Spell"]}
    families = {}
    for family in forever["CreatureFamily"]:
        # A tameable family eats something; a warlock's demon, the remote control and the unused rows do not.
        if int(family["PetFoodMask"]) == 0:
            continue
        line_ids = []
        for line in (int(family["SkillLine_0"]), int(family["SkillLine_1"])):
            if line and line in lines and int(lines[line]["CategoryID"]) == CLASS_CATEGORY and line not in line_ids:
                line_ids.append(line)
        rows, seen = [], set()
        for line in line_ids:
            for row in abilities[line]:
                spell = int(row["Spell"])
                if spell in seen:
                    continue
                seen.add(spell)
                level = levels.get(spell)
                cost = int(row[PET_TRAINING_COST]) if row[PET_TRAINING_COST] else None
                # Only a rank a pet can reach: passives, talents and server-side speed spells carry no rank or level.
                if not RANK.fullmatch(subtexts.get(spell, "")) or not level:
                    stats["pet_not_a_rank"] += 1
                    continue
                if spell not in names:
                    stats["pet_not_in_client"] += 1
                    continue
                rows.append((spell, level, cost))
        if not rows:
            stats["pet_empty_family"] += 1
            continue
        families[int(family["ID"])] = (line_ids, sorted(rows, key=lambda row: (row[1], row[0])))
        stats["pet_families"] += 1
        stats["pet_abilities"] += len(rows)
    return families


def render(result, stats, families):
    lines = [
        "-- Generated by tools/gen_classspells.py — do not edit.",
        f"-- Source: CMaNGOS classic-db {CLASSICDB_COMMIT} class trainers (GPL-3.0); teaching spells",
        f"-- resolved through wago.tools SpellEffect {TEACH_BUILD}; skill lines, ranks and races from Forever {BUILD}.",
        f"-- Left out: {stats['not_in_client']} spells Forever's client lacks, {stats['no_class_line']} on no class"
        f" skill line, {stats['skill_gated']} gated on a skill rank.",
        f"-- {stats['unused']} unused trainer templates are left out, which leaves {stats['kept']} trainers.",
        "-- A trainer visit in game records the server's own list, which wins over this one.",
        f"-- Pet families: {stats['pet_abilities']} ranks over {stats['pet_families']} tameable families from"
        " CreatureFamily,",
        f"-- SkillLine, SkillLineAbility and SpellLevels {BUILD}, with names and ranks from its SpellName and Spell;",
        f"-- {stats['pet_not_a_rank']} rows with no rank or level are left out,",
        f"-- and {stats['pet_not_in_client']} spells the client lacks.",
        "---@type string, TFNamespace",
        "local _, ns = ...",
        "-- [class] = { lines = SkillLine IDs, spells = { { spell, level, fee in copper, SkillLine ID, races = the",
        "-- ChrRaces IDs it is for } }, needs = { [spell] = earlier ranks any one of which must be known },",
        "-- trainers = the NPC IDs of its class trainers }. A trainer's name and place are QuestieDB's, read in game.",
        "-- stylua: ignore",
        "ns.ClassSpells = {",
    ]
    for token, (line_ids, rows, needs, class_trainers) in sorted(result.items()):
        lines += [
            f"\t{token} = {{",
            f"\t\tlines = {{ {', '.join(map(str, line_ids))} }},",
            "\t\tspells = {",
        ]
        for spell, level, cost, line, races in rows:
            extra = f", races = {{ {', '.join(map(str, races))} }}" if races else ""
            lines.append(f"\t\t\t{{ {spell}, {level}, {cost}, {line}{extra} }},")
        lines += ["\t\t},", "\t\tneeds = {"]
        lines += [f"\t\t\t[{spell}] = {{ {', '.join(map(str, before))} }}," for spell, before in sorted(needs.items())]
        lines.append("\t\t},")
        ids = textwrap.wrap(", ".join(map(str, class_trainers)), 100)
        lines += ["\t\ttrainers = {", *(f"\t\t\t{row.rstrip(',')}," for row in ids), "\t\t},", "\t},"]
    lines += [
        "}",
        "",
        "-- [family] = { lines = its pet SkillLine IDs, spells = { { spell, pet level, training points } } }, keyed by",
        "-- the client's CreatureFamily ID. A nil cost is one the client does not carry, and its tooltip omits it.",
    ]
    if families:
        lines += ["-- stylua: ignore", "ns.PetFamilies = {"]
        for family_id, (line_ids, rows) in sorted(families.items()):
            lines += [
                f"\t[{family_id}] = {{",
                f"\t\tlines = {{ {', '.join(map(str, line_ids))} }},",
                "\t\tspells = {",
            ]
            for spell, level, cost in rows:
                lines.append(f"\t\t\t{{ {spell}, {level}, {'nil' if cost is None else cost} }},")
            lines += ["\t\t},", "\t},"]
        lines.append("}")
    lines.append("")
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--refresh", action="store_true", help="download the pinned sources again")
    mode.add_argument("--offline", action="store_true", help="require the cached sources")
    mode.add_argument("--check", action="store_true", help="fail if the generated file is out of date")
    args = parser.parse_args()
    options = {"refresh": args.refresh, "offline": args.offline}
    forever = {
        name: db2(name, BUILD, **options)
        for name in (
            "Spell",
            "SpellName",
            "SkillLine",
            "SkillLineAbility",
            "SpellLevels",
            "CreatureFamily",
            "ChrRaces",
        )
    }
    taught = teachings(db2("SpellEffect", TEACH_BUILD, **options), db2("SpellEffect", BUILD, **options))
    result, stats = generate(classicdb(**options), taught, forever)
    families = generate_pets(forever, stats)
    text = render(result, stats, families)
    if args.check:
        if OUTPUT.read_text(encoding="utf-8") != text:
            sys.exit(f"gen_classspells: {OUTPUT.relative_to(ROOT)} is out of date")
        print(f"{OUTPUT.relative_to(ROOT)} is up to date")
        return
    OUTPUT.write_text(text, encoding="utf-8")
    counts = ", ".join(f"{token} {stats[token]}" for token in sorted(CLASSES.values()))
    print(f"wrote {OUTPUT.relative_to(ROOT)} from {stats['trainers']} trainers: {counts}")
    print(f"left out {stats['not_in_client']} not in the client, {stats['no_class_line']} on no class line")
    print(
        f"pet families: {stats['pet_abilities']} ranks over {stats['pet_families']} families; left out"
        f" {stats['pet_not_a_rank']} rows with no rank or level"
    )


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, OSError, urllib.error.URLError) as error:
        sys.exit(f"gen_classspells: {error}")
