"""Writes spell_data/battlegrounds_spells.xlsx: every card in the game, colour coded.

Usage, from the project folder:
    python tools/export_spells.py
Re-run it whenever cards change (in scripts/sim/data.gd, or in the Card Workshop, which saves to
data/custom_creatures.json); the spreadsheet is generated, don't hand-edit it, except the
"Final Game" tab.

Sheets:
  - Final Game: the user's own list of the cards going into the final itch.io game (one card set,
    no modes; names and creature types may differ from the scratch cards). Hand-edited: every run
    keeps whatever is in it (FINAL_SHEET). If the tab isn't there yet it starts with Dwarvish
    Warrior.
  - All Spells (the scratchbook: every card attempted so far): one row per card: colour, type, cost, power / toughness, role, keywords, flying,
    empowered cast, legendary slot spell, item slot, speed, text, and which spell books it lands
    in (a book takes 12 cards split evenly between its colours, from the top of each colour's
    priority list; Workshop cards go in at their chosen place).
  - Summary: cards per colour and type (COUNTIFS on All Spells).
  - Pre-made Decks: each pre-constructed character's spell book (data/precons.json), in book
    order (sorceries, creatures, enchantments, cheapest first), placeholders marked.
"""
import ast
import json
import os
import re

from openpyxl import Workbook, load_workbook
from openpyxl.styles import Alignment, Border, Font, GradientFill, PatternFill, Side
from openpyxl.utils import get_column_letter

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DATA = os.path.join(ROOT, "scripts", "sim", "data.gd")
CUSTOM = os.path.join(ROOT, "data", "custom_creatures.json")
PRECONS = os.path.join(ROOT, "data", "precons.json")
OUT_DIR = os.path.join(ROOT, "spell_data")
OUT = os.path.join(OUT_DIR, "battlegrounds_spells.xlsx")

COLORS = ["WHITE", "BLUE", "BLACK", "RED", "GREEN", "COLORLESS"]
KINDS = {"SORCERY": "Sorcery", "CREATURE": "Creature", "ENCHANTMENT": "Enchantment"}
KEYWORDS = {"KW_FIRST_STRIKE": "First strike", "KW_HASTE": "Haste", "KW_REACH": "Reach",
            "KW_UNBLOCKABLE": "Unblockable", "KW_LIFESTEAL": "Lifesteal", "KW_DIVINE_SHIELD": "Divine shield",
            "KW_TRAMPLE": "Trample", "KW_DEATHTOUCH": "Deathtouch", "KW_DOUBLE_STRIKE": "Double strike",
            "KW_TAUNT": "Taunt", "KW_HEXPROOF": "Hexproof", "KW_REBORN": "Reborn", "KW_PROVOKE": "Provoke"}
ROLES = {"ATTACKER": "Attacker", "DEFENDER": "Defender", "BACKLINE": "Backliner"}
# Strong fill (colour cell) and light fill (rest of the row), plus text colour on the strong fill.
FILLS = {
    "WHITE": ("F3EAD0", "FBF8EE", "000000"),
    "BLUE": ("4A98E8", "E3EFFB", "FFFFFF"),
    "BLACK": ("3A2C4A", "ECE8F0", "FFFFFF"),
    "RED": ("E2553A", "FBE6E1", "FFFFFF"),
    "GREEN": ("4FAF55", "E5F4E6", "FFFFFF"),
    "COLORLESS": ("9A96A2", "EFEEF1", "FFFFFF"),
}
SIZES = {0: "Small", 1: "Medium", 2: "Large"}
FONT = "Arial"
HEADERS = ["Name", "Colour", "Type", "Cost", "Mana", "Cast time (s)", "Power", "Toughness", "Role", "Creature types", "Traits", "Flying",
           "Empowered", "Legendary slot spell", "Equipment", "Speed", "Size", "Card text", "Source",
           "Priority in colour", "In 1-colour book", "In 2-colour book", "In 3-colour book"]
# The hand-edited tab of cards for the final game (kept across runs) and its columns.
FINAL_SHEET = "Final Game"
FINAL_HEADERS = HEADERS[:HEADERS.index("Card text") + 1]
FINAL_START = ["Dwarvish Warrior"]
# Final Game names that aren't game cards: the game card each one is (renamed for the final game).
FINAL_BASE = {
    "Dwarvish Might": "Giant Growth",
    "Dwarvish Hegemony": "Biorhythm",
    "Wyrmkin Hero": "Goblin Hero",
    "Wyrmkin Sky Raider": "Goblin Sky Raider",
    "Volcanic Wyrmspawn": "Volcanic Dragon",
    "Raging Wyrmkin": "Raging Goblin",
    "Wyrmkin King": "Goblin King",
    "Wyrmkin Retromancer": "Retromancer",
    "Lava Golem": "Magma Giant",
    "Wyrmkin Eradicator": "Tephraderm",
    "Feeder Specimen": "Carnophage",
    "Isotope Core": "Harbinger of Night",
    "Spore Drone": "Death's-Head Buzzard",
    "Reanimator": "Krovikan Vampire",
    "Unstable Colossus": "Juzam Djinn",
    "Hemophage Prototype": "Sengir Vampire",
    "Meltdown Horror": "Havoc Demon",
    "Purge Engine": "Reaver Demon",
    "Bio-Siphon": "Vicious Hunger",
    "Vital Transfusion": "Soul Feast",
    "Disintegration Ray": "Dark Banishing",
    "Nanite Swarm": "Infest",
    "Neutron Flash": "Hellfire",
    "Engineered Plague": "Plague Winds",
    "Biofeedback Link": "Liability",
    "Contact Toxin": "No Mercy",
    "Cave Troll Emissary / Ancient Cave Troll": "Cave Ogre Emissary / Ancient Cave Troll",
    "Wyrm's Guidance": "Guided Strike",
    "Scale Blessing": "Spiritualize",
    "Wyrmkin Honor": "Warrior's Honor",
    "Dispelling Breath": "Demystify",
    "Wrath of the Elder Wyrm": "Wrath of God",
    "Sunscale Wyrmling": "Suntail Hawk",
    "Wyrmkin Squire": "Youthful Knight",
    "Stormwing Wyrmkin": "Thunder Spirit",
    "Wyrmkin Oracle": "Blessed Orator",
    "Wyrmkin Elder": "Venerable Monk",
    "Wyrmkin Paladin": "Warrior Angel",
    "Wyrm of Retribution": "Angel of Retribution",
    "Trial of Scales": "Test of Endurance",
    "Draconic Presence": "Divine Presence",
    "Avatar of the Silver Wyrm": "Serra Avatar",
    "Breath of the Sky Wyrm": "Blessed Wind",
}
# Creature types set here win over the tab's column (until the tab is updated).
FINAL_TYPES = {
    "Cave Troll Emissary / Ancient Cave Troll": "Troll",
}
# What the final itch.io build reads: [{"name": final name, "base": game card}], in tab order.
FINAL_JSON = os.path.join(ROOT, "data", "final_cards.json")
WIDTHS = [30, 10, 13, 7, 11, 8, 11, 11, 13, 22, 8, 13, 26, 10, 8, 9, 46, 10, 11, 11, 11, 11]


def read_base_cards():
    """Parses the BASE_CARDS array in data.gd (one card per line) into row dicts."""
    text = open(DATA, encoding="utf-8").read()
    block = text[text.index("const BASE_CARDS := ["):]
    block = block[:block.index("\n]")]
    rows = []
    for line in block.splitlines():
        line = line.strip().rstrip(",")
        if not line.startswith("{"):
            continue
        # GDScript -> Python literal: masks like KW_A | KW_B and bare enum names become strings.
        py = re.sub(r'("kw"|"aim"): ([A-Z_ |]+)(?=[,}])', lambda m: '%s: "%s"' % (m.group(1), m.group(2).strip()), line)
        py = re.sub(r':\s*([A-Z][A-Z_]*)(?=[,}])', r': "\1"', py)
        # Bare names inside lists (a gold card's "pay": [[GREEN, 2], ...], "only": [MODE_SOUTH]).
        py = re.sub(r'(?<=[\[ ,])([A-Z][A-Z_]+)(?=[,\]])', r'"\1"', py)
        py = py.replace(": true", ": True").replace(": false", ": False")
        c = ast.literal_eval(py)
        creature = c["k"] == "CREATURE"
        kws = [KEYWORDS[k.strip()] for k in c.get("kw", "").split("|") if k.strip() in KEYWORDS]
        if c.get("regen"):
            kws.append("Regenerate %d" % c["regen"])
        rows.append({
            "name": c["n"], "color": c["c"], "kind": KINDS[c["k"]], "cost": c["cost"],
            # 1 s for every spell unless the card sets its own "ct" (frames).
            "cast": c.get("ct", 60) / 60,
            "power": c["p"] if creature else None, "tough": c["t"] if creature else None,
            "role": ROLES[c.get("role", "ATTACKER")] if creature else None,
            "keywords": ", ".join(kws), "fly": ("Yes" if c["fly"] else "No") if creature else None,
            "types": ", ".join(c.get("types", [])),
            "up": None, "legend": None, "slot": None,
            # Everyone walks at 7; haste (+50%) at 10.
            "speed": (10 if "KW_HASTE" in c.get("kw", "") else 7) if creature else None,
            "size": SIZES[c["size"]] if creature else None,
            "text": c["txt"], "source": "Built-in (form of a multi-spell)" if c.get("hidden") else "Built-in",
            "rank": None,
            # Two-colour cards: either colour (hybrid) or both (gold, each colour's share).
            "hybrid": c.get("hybrid"), "pay": c.get("pay"),
        })
    return rows


def colours_of(r):
    """The card's colours, its own first: [c] for a plain card, both for hybrid / gold."""
    own = r["color"]
    if r.get("pay"):
        return [own] + [pc[0] for pc in r["pay"] if pc[0] != own]
    if r.get("hybrid"):
        return [own] + [c for c in r["hybrid"] if c != own]
    return [own]


def colour_label(r):
    """'Red', 'Red / Green (hybrid)' or 'Red + White (gold)' (its own colour first, so the
    Summary's "Red*" still counts it under red)."""
    cols = [c.capitalize() for c in colours_of(r)]
    if r.get("pay"):
        return " + ".join(cols) + " (gold)"
    if r.get("hybrid"):
        return " / ".join(cols) + " (hybrid)"
    return cols[0]


def mana_label(r):
    """'5 Red', '5 Red or Green', '1 Red + 1 White'."""
    if r.get("pay"):
        return " + ".join("%d %s" % (pc[1], pc[0].capitalize()) for pc in r["pay"])
    if r.get("hybrid"):
        return "%d %s" % (r["cost"], " or ".join(c.capitalize() for c in colours_of(r)))
    return "%d %s" % (r["cost"], r["color"].capitalize())


def colour_fill(r):
    """The colour cell: solid for one colour, a blend of its colours for hybrid / gold."""
    cols = colours_of(r)
    if len(cols) == 1:
        return PatternFill("solid", fgColor=FILLS[cols[0]][0])
    return GradientFill(degree=0, stop=[FILLS[c][0] for c in cols])


def read_custom_cards():
    """Workshop cards from data/custom_creatures.json, as row dicts with their chosen rank."""
    if not os.path.exists(CUSTOM):
        return []
    rows = []
    for e in json.load(open(CUSTOM, encoding="utf-8")):
        kind = str(e.get("type", "creature"))
        item = kind == "item" or (kind == "enchantment" and e.get("effect") in ("weapon", "armor", "shield"))
        color = str(e.get("color", "WHITE")).upper()
        row = {
            "name": e.get("name", "?"), "color": color,
            "kind": {"sorcery": "Sorcery", "creature": "Creature"}.get(kind, "Enchantment"),
            "cost": int(e.get("cost", 1)),
            "cast": int(e.get("cast_time", 0)) * 0.5 or 1.0, "power": None, "tough": None, "role": None, "keywords": "",
            "fly": None, "types": ", ".join(e.get("types", [])), "up": None, "legend": None, "slot": None,
            "speed": None, "size": None,
            "text": "", "source": "Workshop", "rank": int(e.get("rank", 13)),
        }
        if item:
            slot = str(e.get("slot", e.get("effect", "weapon")))
            row["slot"] = "%s +%d" % (slot.capitalize(), int(e.get("amount", 1)))
            row["text"] = "Equipment: %s +%d." % (slot, int(e.get("amount", 1)))
        elif kind == "sorcery":
            row["text"] = "%s %d to: %s." % (str(e.get("effect", "damage")).capitalize(), int(e.get("amount", 1)),
                                            ", ".join(e.get("targets", [])) or "default targets")
        elif kind == "enchantment":
            row["text"] = "%s (amount %d)." % (str(e.get("effect", "crusade")).capitalize(), int(e.get("amount", 1)))
        else:
            row.update({
                "power": int(e.get("power", 1)), "tough": int(e.get("toughness", 1)),
                "role": str(e.get("role", "attacker")).capitalize(),
                "keywords": ", ".join(e.get("keywords", [])), "fly": "Yes" if e.get("flying") else "No",
                "speed": 10 if "Haste" in e.get("keywords", []) else 7, "size": SIZES.get(int(e.get("size", 1)), "Medium"),
            })
            if int(e.get("up_cost", 0)) > row["cost"]:
                row["up"] = "%d: %d/%d" % (int(e["up_cost"]), int(e.get("up_power", 0)), int(e.get("up_toughness", 1)))
            if e.get("legendary"):
                alt = e.get("legend_spell", {})
                row["legend"] = "%s (%d): %s %d [%s]" % (alt.get("name", "Spell"), int(alt.get("cost", 1)),
                                                     alt.get("effect", "heal"), int(alt.get("amount", 2)),
                                                     ", ".join(alt.get("targets", [])))
            row["text"] = "%d/%d. %s" % (row["power"], row["tough"], row["keywords"])
        rows.append(row)
    return rows


def ranked(base, custom):
    """Each colour's priority list, with Workshop cards inserted at their rank (as the game does)."""
    out = []
    for c in COLORS:
        lst = [r for r in base if r["color"] == c]
        for r in sorted([r for r in custom if r["color"] == c], key=lambda r: r["rank"]):
            lst.insert(min(max(r["rank"] - 1, 0), len(lst)), r)
        for n, r in enumerate(lst):
            r["rank"] = n + 1
        out += lst
    return out


def write_precons(wb, cards, border):
    """The Pre-made Decks sheet: one block per character from data/precons.json."""
    if not os.path.exists(PRECONS):
        return
    by_name = {c["name"]: c for c in cards}
    sh = wb.create_sheet("Pre-made Decks")
    heads = ["#", "Card", "Type", "Cost", "Colour", "Power", "Toughness", "Role", "Creature types",
             "Traits", "Card text", "Notes"]
    widths = [5, 30, 13, 7, 11, 8, 10, 11, 16, 22, 60, 44]
    for col, w in enumerate(widths, start=1):
        sh.column_dimensions[get_column_letter(col)].width = w
    order = {"Sorcery": 0, "Creature": 1, "Enchantment": 2}
    for deck in json.load(open(PRECONS, encoding="utf-8")):
        colours = ", ".join(str(c).capitalize() for c in deck.get("colors", []))
        names = deck.get("cards", [])
        title_row = sh.max_row + (2 if sh.max_row > 1 else 0)
        sh.cell(row=title_row, column=1, value="%s  (%s, %d cards)" % (deck["name"], colours, len(names)))
        sh.cell(row=title_row, column=1).font = Font(name=FONT, bold=True, size=14)
        hr = title_row + 1
        for col, h in enumerate(heads, start=1):
            cell = sh.cell(row=hr, column=col, value=h)
            cell.font = Font(name=FONT, bold=True, color="FFFFFF")
            cell.fill = PatternFill("solid", fgColor="2B2730")
            cell.alignment = Alignment(horizontal="center", vertical="center")
            cell.border = border
        listed = [by_name[n] for n in names if n in by_name]
        listed.sort(key=lambda c: (order.get(c["kind"], 3), c["cost"]))
        for n, c in enumerate(listed, start=1):
            notes = []
            if c["name"] in deck.get("placeholders", []):
                notes.append("Placeholder (to be replaced)")
            if " / " in c["name"]:
                forms = [by_name.get(f.strip()) for f in c["name"].split(" / ")]
                notes.append("Multi-spell. Forms: " + "; ".join(
                    "%s (%d): %s" % (f["name"], f["cost"], f["text"]) for f in forms if f))
            if c.get("up"):
                notes.append("Empowered: " + c["up"])
            r = hr + n
            vals = [n, c["name"], c["kind"], c["cost"], c["color"].capitalize(), c["power"], c["tough"],
                    c["role"], c.get("types") or None, c["keywords"] or None, c["text"], "; ".join(notes) or None]
            strong, light, ink = FILLS[c["color"]]
            placeholder = c["name"] in deck.get("placeholders", [])
            for col, v in enumerate(vals, start=1):
                cell = sh.cell(row=r, column=col, value=v)
                cell.font = Font(name=FONT, bold=col == 2, italic=placeholder, color="7F7F7F" if placeholder else "000000")
                cell.fill = PatternFill("solid", fgColor=light)
                cell.border = border
                cell.alignment = Alignment(vertical="center", wrap_text=col in (11, 12),
                                           horizontal="left" if col in (2, 9, 10, 11, 12) else "center")
            colour_cell = sh.cell(row=r, column=5)
            colour_cell.fill = PatternFill("solid", fgColor=strong)
            colour_cell.font = Font(name=FONT, bold=True, color=ink)
        missing = [n for n in names if n not in by_name]
        if missing:
            sh.cell(row=sh.max_row + 1, column=2, value="Not found in the card list: " + ", ".join(missing))


def read_final():
    """The rows already in the Final Game tab (values only), or None if the tab isn't there yet."""
    if not os.path.exists(OUT):
        return None
    try:
        old = load_workbook(OUT)
    except Exception:
        return None
    if FINAL_SHEET not in old.sheetnames:
        return None
    sh = old[FINAL_SHEET]
    return [[c.value for c in row] for row in sh.iter_rows(min_row=2)]


def write_final(wb, rows, border, kept):
    """The Final Game tab: the user's rows as they were (kept), else the starting card(s) from All Spells."""
    sh = wb.create_sheet(FINAL_SHEET, 0)
    sh.append(FINAL_HEADERS)
    for col in range(1, len(FINAL_HEADERS) + 1):
        cell = sh.cell(row=1, column=col)
        cell.font = Font(name=FONT, bold=True, color="FFFFFF")
        cell.fill = PatternFill("solid", fgColor="7A5A1E")
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
        cell.border = border
    if kept is None:
        by_name = {r["name"]: r for r in rows}
        kept = []
        for n in FINAL_START:
            r = by_name.get(n)
            if r:
                kept.append([r["name"], r["color"].capitalize(), r["kind"], r["cost"],
                             "%d %s" % (r["cost"], r["color"].capitalize()), r["cast"], r["power"], r["tough"],
                             r["role"], r.get("types") or None, r["keywords"] or None, r["fly"], r["up"],
                             r["legend"], r["slot"], r["speed"], r["size"], r["text"]])
    text_col = FINAL_HEADERS.index("Card text") + 1
    by_card = {r["name"]: r for r in rows}
    for vals in kept:
        if all(v is None or v == "" for v in vals):
            continue
        vals = list(vals)
        # Hybrid / gold cards (asked for, 2026-11-27): only their Colour and Mana cells, and only
        # while the Colour cell still says the plain colour the exporter first wrote (an edit stays).
        base = by_card.get(FINAL_BASE.get(str(vals[0]), str(vals[0])))
        if base and len(colours_of(base)) > 1 and len(vals) > 4 and str(vals[1] or "") == base["color"].capitalize():
            vals[1] = colour_label(base)
            vals[4] = mana_label(base)
        sh.append(vals)
        row = sh.max_row
        colour = str(vals[1] or "").split(" ")[0].upper() if len(vals) > 1 else ""
        strong, light, ink = FILLS.get(colour, ("FFFFFF", "FFFFFF", "000000"))
        for col in range(1, len(FINAL_HEADERS) + 1):
            cell = sh.cell(row=row, column=col)
            cell.font = Font(name=FONT, bold=col == 1)
            cell.fill = PatternFill("solid", fgColor=light)
            cell.border = border
            cell.alignment = Alignment(vertical="center", wrap_text=col == text_col)
        if colour in FILLS:
            cell = sh.cell(row=row, column=2)
            cell.fill = PatternFill("solid", fgColor=strong)
            cell.font = Font(name=FONT, bold=True, color=ink)
            if base and str(vals[1]) == colour_label(base) and len(colours_of(base)) > 1:
                cell.fill = colour_fill(base)
                cell.font = Font(name=FONT, bold=True, color="000000")
                gold = Side(style="medium", color="B8860B")
                cell.border = Border(left=gold, right=gold, top=gold, bottom=gold)
    for col, w in enumerate(WIDTHS[:len(FINAL_HEADERS)], start=1):
        sh.column_dimensions[get_column_letter(col)].width = w
    sh.row_dimensions[1].height = 32
    sh.freeze_panes = "B2"


def write_final_json(sh, cards):
    """data/final_cards.json from the Final Game tab (names in column A)."""
    known = {c["name"] for c in cards} | set(re.findall(r'\{"n": "([^"]+)"', open(DATA, encoding="utf-8").read()))
    out = []
    unknown = []
    for row in sh.iter_rows(min_row=2, values_only=True):
        name = str(row[0]).strip() if row and row[0] else ""
        if not name:
            continue
        # "lava golem" -> "Lava Golem" (a word already capitalised stays as it is).
        if name not in known and FINAL_BASE.get(name, name) not in known:
            small = {"of", "the", "and", "to", "a", "an", "in", "on"}
            name = " ".join(w if (n > 0 and w in small) else w[:1].upper() + w[1:] for n, w in enumerate(name.split(" ")))
        base = FINAL_BASE.get(name, name)
        if base not in known:
            unknown.append(name)
            continue
        entry = {"name": name, "base": base}
        # The tab's creature type (column J) is the final game's (one per card).
        ti = FINAL_HEADERS.index("Creature types")
        if name in FINAL_TYPES:
            entry["types"] = [FINAL_TYPES[name]]
        elif len(row) > ti and row[ti]:
            entry["types"] = [s.strip()[:1].upper() + s.strip()[1:] for s in re.split(r"[,/]", str(row[ti])) if s.strip()]
        out.append(entry)
    with open(FINAL_JSON, "w", encoding="utf-8", newline="\n") as f:
        json.dump(out, f, indent=1)
        f.write("\n")
    print("Final game: %d cards -> %s" % (len(out), os.path.relpath(FINAL_JSON, ROOT)))
    if unknown:
        print("  Not game cards yet (need a FINAL_BASE entry): " + ", ".join(unknown))


def main():
    kept = read_final()  # Before anything is rewritten: the user's Final Game rows.
    rows = ranked(read_base_cards(), read_custom_cards())
    wb = Workbook()
    ws = wb.active
    ws.title = "All Spells"
    ws.append(HEADERS)
    thin = Side(style="thin", color="BFBFBF")
    border = Border(left=thin, right=thin, top=thin, bottom=thin)
    for col in range(1, len(HEADERS) + 1):
        cell = ws.cell(row=1, column=col)
        cell.font = Font(name=FONT, bold=True, color="FFFFFF")
        cell.fill = PatternFill("solid", fgColor="2B2730")
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
        cell.border = border
    text_col = HEADERS.index("Card text") + 1
    left_cols = {1, 5, HEADERS.index("Traits") + 1, HEADERS.index("Legendary slot spell") + 1, text_col}
    for r in rows:
        rank = r["rank"]
        ws.append([
            r["name"], colour_label(r), r["kind"], r["cost"],
            mana_label(r), r["cast"], r["power"], r["tough"], r["role"],
            r.get("types") or None, r["keywords"] or None, r["fly"], r["up"], r["legend"], r["slot"], r["speed"], r["size"],
            r["text"], r["source"], rank,
            "Yes" if rank <= 12 else "No", "Yes" if rank <= 6 else "No", "Yes" if rank <= 4 else "No",
        ])
        row = ws.max_row
        strong, light, ink = FILLS[r["color"]]
        for col in range(1, len(HEADERS) + 1):
            cell = ws.cell(row=row, column=col)
            cell.font = Font(name=FONT)
            cell.fill = PatternFill("solid", fgColor=light)
            cell.border = border
            cell.alignment = Alignment(vertical="center", horizontal="left" if col in left_cols else "center",
                                       wrap_text=col == text_col)
        ws.cell(row=row, column=1).font = Font(name=FONT, bold=True)
        colour_cell = ws.cell(row=row, column=2)
        colour_cell.fill = colour_fill(r)
        multi = len(colours_of(r)) > 1
        # Gold and hybrid: dark bold text with a gold-brown edge, so they stand out from single colours.
        colour_cell.font = Font(name=FONT, bold=True, color="000000" if multi else ink)
        if multi:
            gold = Side(style="medium", color="B8860B")
            colour_cell.border = Border(left=gold, right=gold, top=gold, bottom=gold)

    for col, w in enumerate(WIDTHS, start=1):
        ws.column_dimensions[get_column_letter(col)].width = w
    ws.row_dimensions[1].height = 32
    ws.freeze_panes = "B2"
    ws.auto_filter.ref = "A1:%s%d" % (get_column_letter(len(HEADERS)), ws.max_row)
    last = ws.max_row
    notes = [
        "Generated from scripts/sim/data.gd and data/custom_creatures.json by tools/export_spells.py. Edit cards there (or in the Card Workshop), then re-run the script.",
        "Cost is paid in the card's own colour; hybrid cards (Red / Green) take either colour, gold cards (Red + White) need each colour's share (the Mana column), and their Colour cell blends their colours with a gold edge. Cast time: 1 s for every spell unless the card has its own. Speed: every creature walks at 7, haste at 10 (+50%). Empowered: cost: power/toughness of the bigger cast.",
        "Roles: Attackers go for the enemy wizard; Defenders hold their summoning spot; Backliners stand at the back wall and work from there.",
        "Spell books hold 12 cards split evenly between the chosen colours (12 / 6+6 / 4+4+4), taken from the top of each colour's priority list.",
        "In the spell book, each type runs cheapest first (left to right, then the next page); equal costs go in colour pick order.",
    ]
    for n, text in enumerate(notes):
        cell = ws.cell(row=last + 2 + n, column=1, value=text)
        cell.font = Font(name=FONT, italic=True, color="666666")

    # Summary: cards per colour and type, counted from All Spells.
    sm = wb.create_sheet("Summary")
    sm.append(["Colour", "Sorcery", "Creature", "Enchantment", "Total", "Avg cost"])
    for col in range(1, 7):
        cell = sm.cell(row=1, column=col)
        cell.font = Font(name=FONT, bold=True, color="FFFFFF")
        cell.fill = PatternFill("solid", fgColor="2B2730")
        cell.alignment = Alignment(horizontal="center")
        cell.border = border
    rng = "'All Spells'!$%s$2:$%s$%d"
    colour_rng = rng % ("B", "B", last)
    type_rng = rng % ("C", "C", last)
    cost_rng = rng % ("D", "D", last)
    for n, c in enumerate(COLORS):
        row = n + 2
        sm.cell(row=row, column=1, value=c.capitalize())
        for k, kind in enumerate(["Sorcery", "Creature", "Enchantment"]):
            sm.cell(row=row, column=2 + k, value='=COUNTIFS(%s,$A%d&"*",%s,"%s")' % (colour_rng, row, type_rng, kind))
        sm.cell(row=row, column=5, value="=SUM(B%d:D%d)" % (row, row))
        sm.cell(row=row, column=6, value='=IFERROR(AVERAGEIFS(%s,%s,$A%d&"*"),0)' % (cost_rng, colour_rng, row))
        strong, light, ink = FILLS[c]
        for col in range(1, 7):
            cell = sm.cell(row=row, column=col)
            cell.font = Font(name=FONT, bold=col == 1, color=ink if col == 1 else "000000")
            cell.fill = PatternFill("solid", fgColor=strong if col == 1 else light)
            cell.border = border
            cell.alignment = Alignment(horizontal="center")
        sm.cell(row=row, column=6).number_format = "0.0"
    total_row = len(COLORS) + 2
    sm.cell(row=total_row, column=1, value="All")
    for col in range(2, 6):
        letter = get_column_letter(col)
        sm.cell(row=total_row, column=col, value="=SUM(%s2:%s%d)" % (letter, letter, total_row - 1))
    sm.cell(row=total_row, column=6, value="=AVERAGE(%s)" % cost_rng)
    sm.cell(row=total_row, column=6).number_format = "0.0"
    for col in range(1, 7):
        cell = sm.cell(row=total_row, column=col)
        cell.font = Font(name=FONT, bold=True)
        cell.border = border
        cell.alignment = Alignment(horizontal="center")
    for col, w in enumerate([12, 10, 10, 13, 8, 10], start=1):
        sm.column_dimensions[get_column_letter(col)].width = w

    # The Summary is formulas: have Excel / Sheets work them out when the file opens.
    wb.calculation.fullCalcOnLoad = True
    os.makedirs(OUT_DIR, exist_ok=True)
    write_precons(wb, read_base_cards() + read_custom_cards(), border)
    write_final(wb, rows, border, kept)
    refresh_south_plus()
    write_south_plus(wb, border)
    write_south_plus(wb, border, aside=True)
    write_final_json(wb[FINAL_SHEET], read_base_cards() + read_custom_cards())
    wb.active = 0
    wb.save(OUT)
    print("Wrote %s (%d cards)." % (OUT, len(rows)))


SOUTH_PLUS_JSON = os.path.join(ROOT, "data", "south_plus_cards.json")
GODOT = r"C:/Users/tommm/Desktop/godot/4.7.0/Godot_v4.7-stable_win64.exe"
SOUTH_PLUS_SHEET = "South+"
ASIDE_SHEET = "South+ set aside"


def refresh_south_plus():
    """Re-runs tools/south_plus_list.gd (Godot, headless) so data/south_plus_cards.json matches the
    game; keeps the old file if Godot isn't there."""
    import subprocess
    if not os.path.exists(GODOT):
        return
    try:
        subprocess.run([GODOT, "--headless", "--path", ROOT, "-s", "res://tools/south_plus_list.gd"],
                       capture_output=True, timeout=300)
    except Exception as ex:
        print("South+ list not refreshed:", ex)


def write_south_plus(wb, border, aside=False):
    """The South+ tab: every card Battlegrounds Plus South+ plays (data/south_plus_cards.json),
    by colour, with where each one comes from. aside: the "South+ set aside" tab instead, the cards
    taken out of South+ for now (Data.SOUTH_PLUS_ASIDE)."""
    if not os.path.exists(SOUTH_PLUS_JSON):
        return
    cards = [e for e in json.load(open(SOUTH_PLUS_JSON, encoding="utf-8")) if (e["source"] == "Set aside") == aside]
    sh = wb.create_sheet(ASIDE_SHEET if aside else SOUTH_PLUS_SHEET)
    heads = ["Name", "Colour", "Type", "Cost", "Mana", "Power", "Toughness", "Creature types", "Card text", "Where it comes from"]
    sh.append(heads)
    for col in range(1, len(heads) + 1):
        cell = sh.cell(row=1, column=col)
        cell.font = Font(name=FONT, bold=True, color="FFFFFF")
        cell.fill = PatternFill("solid", fgColor="2B5A2B")
        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
        cell.border = border
    for e in cards:
        r = {"name": e["name"], "color": e["color"], "cost": e["cost"], "hybrid": e.get("hybrid"), "pay": e.get("pay")}
        if r["color"] not in FILLS:
            r["color"] = "COLORLESS"
        sh.append([e["name"], colour_label(r), e["kind"], e["cost"], mana_label(r), e.get("power"), e.get("tough"),
                   e.get("types") or None, e["text"], e["source"]])
        row = sh.max_row
        strong, light, ink = FILLS[r["color"]]
        for col in range(1, len(heads) + 1):
            cell = sh.cell(row=row, column=col)
            cell.font = Font(name=FONT, bold=col == 1, italic=e["source"] != "In spell books" and col == 1)
            cell.fill = PatternFill("solid", fgColor=light)
            cell.border = border
            cell.alignment = Alignment(vertical="center", wrap_text=col in (9, 10))
        cc = sh.cell(row=row, column=2)
        cc.fill = colour_fill(r)
        multi = len(colours_of(r)) > 1
        cc.font = Font(name=FONT, bold=True, color="000000" if multi else ink)
    for col, w in enumerate([34, 22, 12, 6, 22, 7, 9, 20, 70, 34], start=1):
        sh.column_dimensions[get_column_letter(col)].width = w
    sh.row_dimensions[1].height = 28
    sh.freeze_panes = "B2"
    sh.auto_filter.ref = "A1:%s%d" % (get_column_letter(len(heads)), sh.max_row)


def final_only():
    """--final-json: only rewrites data/final_cards.json from the Final Game tab, leaving the
    spreadsheet alone (safe while it's open in LibreOffice / Excel)."""
    old = load_workbook(OUT, read_only=True)
    write_final_json(old[FINAL_SHEET], read_base_cards() + read_custom_cards())


if __name__ == "__main__":
    import sys
    if "--final-json" in sys.argv[1:]:
        final_only()
    else:
        main()
