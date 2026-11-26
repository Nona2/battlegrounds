"""Reads the Open Duelyst card definitions (CC0, github.com/open-duelyst/duelyst, downloaded to
../battlegrounds_assets/open_duelyst/source/) into one card list:
  - data/duelyst_cards.json: every card's id, set, faction, type, name, text, cost, attack, health,
    rarity, tribe, keywords, whether it's a general / token / hidden, and its sprite (the Open
    Duelyst Animated Sprites unit, when there is one);
  - spell_data/duelyst_cards.xlsx: the same as a spreadsheet, one tab per faction.

Usage, from the project folder:
    python tools/duelyst_cards.py
"""
import difflib
import glob
import json
import os
import re

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "..", "battlegrounds_assets", "open_duelyst", "source")
UNITS = os.path.join(ROOT, "..", "battlegrounds_assets", "open_duelyst", "duelyst_animated_sprites", "spritesheets", "units")
OUT_JSON = os.path.join(ROOT, "data", "duelyst_cards.json")
PACK_FX = os.path.join(ROOT, "..", "battlegrounds_assets", "open_duelyst", "duelyst_animated_sprites", "spriteframes", "fx")
OUT_XLSX = os.path.join(ROOT, "spell_data", "duelyst_cards.xlsx")

FACTIONS = {"Faction1": "Lyonar", "Faction2": "Songhai", "Faction3": "Vetruvian", "Faction4": "Abyssian",
            "Faction5": "Magmar", "Faction6": "Vanar", "Neutral": "Neutral", "Boss": "Boss", "Tutorial": "Tutorial"}
FILLS = {"Lyonar": "F3E6B0", "Songhai": "F2B8B0", "Vetruvian": "F0D9A8", "Abyssian": "D9C8EC",
         "Magmar": "C8E6C0", "Vanar": "C6DDF2", "Neutral": "E2E2E2"}
# Modifier class -> keyword shown in the list (the rest are abilities described in the text).
KEYWORDS = {
    "ModifierProvoke": "Provoke", "ModifierFlying": "Flying", "ModifierFrenzy": "Frenzy",
    "ModifierRanged": "Ranged", "ModifierFirstBlood": "Rush", "ModifierAirdrop": "Airdrop",
    "ModifierBlastAttack": "Blast", "ModifierTranscendance": "Celerity", "ModifierForcefield": "Forcefield",
    "ModifierGrow": "Grow", "ModifierRebirth": "Rebirth", "ModifierBackstab": "Backstab",
    "ModifierZeal": "Zeal", "ModifierInfiltrate": "Infiltrate", "ModifierDeathWatch": "Deathwatch",
    "ModifierOpeningGambit": "Opening Gambit", "ModifierDyingWish": "Dying Wish", "ModifierRebirthCount": "Rebirth",
    "ModifierBlood": "Bloodborn", "ModifierStealth": "Stealth", "ModifierWall": "Wall", "ModifierStun": "Stun",
    "ModifierInvulnerable": "Invulnerable", "ModifierStrikeback": "Strikeback", "ModifierMyAttackWatch": "Attack",
}


def sprite_names():
    return {f[:-4] for f in os.listdir(UNITS) if f.endswith(".png")} if os.path.isdir(UNITS) else set()


def anim_unit(block, sprites, card_name=""):
    """The Open Duelyst Animated Sprites unit for a card: from its idle animation name
    (RSX.f5EarthwalkerIdle -> f5_earthwalker), else the closest sprite of its faction by the
    animation name or the card's name (the code's names have typos and old names)."""
    m = re.search(r"idle\s*:\s*RSX\.(\w+?)Idle\.name", block)
    if not m:
        return ""
    base = m.group(1)
    m2 = re.match(r"(f[1-6]|neutral|boss)(.*)", base, re.I)
    if not m2:
        return ""
    prefix = m2.group(1).lower()
    cand = (prefix + "_" + m2.group(2)).lower()
    if cand in sprites:
        return cand
    flat = lambda s: re.sub(r"[^a-z0-9]", "", s.lower())
    pool = {flat(s.split("_", 1)[1]): s for s in sprites if s.startswith(prefix + "_")}
    keys = [flat(m2.group(2)), flat(re.sub(r"^bb", "", m2.group(2), flags=re.I)), flat(card_name)]
    for k in keys:
        if k in pool:
            return pool[k]
    # Same letters in another order ("Young Silithar" -> f5_silitharyoung).
    for k in keys:
        for flat_name, s in pool.items():
            if k and sorted(k) == sorted(flat_name):
                return s
    best, score = "", 0.0
    for k in keys:
        for flat_name, s in pool.items():
            r = difflib.SequenceMatcher(None, k, flat_name).ratio()
            if r > score:
                best, score = s, r
    return best if score >= 0.8 else ""


def main():
    text = json.load(open(os.path.join(SRC, "locales", "cards.json"), encoding="utf-8"))
    sprites = sprite_names()
    cards = []
    for path in sorted(glob.glob(os.path.join(SRC, "factory", "*", "*.coffee"))):
        card_set = os.path.basename(os.path.dirname(path))
        src = open(path, encoding="utf-8").read()
        parts = re.split(r"\n\s*if \(identifier == (Cards\.[\w.]+)\)\s*\n", src)
        for k in range(1, len(parts), 2):
            ident, block = parts[k], parts[k + 1]
            m = re.search(r"card = new (\w+)\(", block)
            if not m:
                continue
            cls = m.group(1)
            kind = "Unit" if cls == "Unit" else ("Artifact" if cls == "Artifact" else ("Spell" if cls.startswith("Spell") else cls))
            fac = re.search(r"card\.factionId = Factions\.(\w+)", block)
            faction = FACTIONS.get(fac.group(1), fac.group(1)) if fac else "Neutral"
            name_key = re.search(r'card\.name = i18next\.t\("cards\.(\w+)"\)', block)
            desc_key = re.search(r'card\.setDescription\(i18next\.t\("cards\.(\w+)"\)', block)
            num = lambda field: (int(re.search(r"card\.%s = (-?\d+)" % field, block).group(1))
                                 if re.search(r"card\.%s = (-?\d+)" % field, block) else None)
            rarity = re.search(r"card\.rarityId = Rarity\.(\w+)", block)
            race = re.search(r"card\.raceId = Races?\.(\w+)", block)
            mods = re.findall(r"(Modifier\w+?)\.createContextObject", block)
            kws = []
            for mm in mods:
                for cls_name, kw in KEYWORDS.items():
                    if mm == cls_name or mm.startswith(cls_name) and kw in ("Opening Gambit", "Dying Wish", "Deathwatch", "Zeal", "Backstab", "Infiltrate", "Bloodborn"):
                        if kw not in kws:
                            kws.append(kw)
            name = text.get(name_key.group(1), "") if name_key else ""
            desc = text.get(desc_key.group(1), "") if desc_key else ""
            desc = re.sub(r"<[^>]+>", "", desc).replace("\n", " ").strip()
            cards.append({
                "id": ident.replace("Cards.", ""),
                "set": card_set,
                "faction": faction,
                "type": kind,
                "name": name or ident.split(".")[-1],
                "text": desc,
                "cost": num("manaCost"),
                "attack": num("atk") if kind == "Unit" else None,
                "health": num("maxHP") if kind == "Unit" else None,
                "rarity": rarity.group(1) if rarity else "",
                "tribe": race.group(1) if race else "",
                "keywords": kws,
                "general": bool(re.search(r"General\b", ident)) or "setIsGeneral(true)" in block,
                "token": (rarity.group(1) if rarity else "") in ("TokenUnit", "Token") or "Token" in ident,
                "hidden": "setIsHiddenInCollection(true)" in block,
                # A real, released card: a proper English name and one of the game's card sets
                # (not the monthly / test / tutorial files, which hold unfinished cards).
                "official": bool(name) and card_set not in ("monthly", "misc"),
                "signature": (re.search(r"signatureCardData = \{id: Cards\.Spell\.(\w+)\}", block).group(1)
                              if re.search(r"signatureCardData = \{id: Cards\.Spell\.(\w+)\}", block) else ""),
                "sprite": anim_unit(block, sprites, text.get(name_key.group(1), "") if name_key else "") if kind == "Unit" else "",
            })
    # What the game plays: units whose text is only keywords it has, or Opening Gambit / Dying Wish
    # effects it can do (tools/duelyst_effects.py); everything else waits.
    import duelyst_effects
    tokens = {}
    for c in cards:
        if c["type"] == "Unit" and (c["token"] or c["hidden"]) and c["name"]:
            tokens.setdefault(c["name"], c)
    simple_kw = re.compile(r"\b(Provoke|Flying|Rush|Forcefield|Ranged|Celerity|Rebirth|Grow)\b[ :+0-9/.,]*")
    for c in cards:
        c["playable"] = False
        if c["type"] != "Unit" or not c["official"] or c["general"] or c["token"] or c["hidden"] or c["cost"] is None:
            continue
        if simple_kw.sub("", c["text"]).strip().rstrip(".").strip() == "":
            c["playable"] = True
            c["kw_list"] = [k for k in ["Provoke", "Flying", "Rush", "Forcefield", "Ranged", "Celerity", "Rebirth"] if k in c["text"]]
            g = re.search(r"Grow: \+(\d+)/", c["text"])
            if g:
                c["grow_n"] = int(g.group(1))
        elif "Opening Gambit" in c["text"] or "Dying Wish" in c["text"]:
            r = duelyst_effects.parse(c["text"], tokens)
            if r:
                c["playable"] = True
                c["kw_list"] = r[0]
                c["og"] = r[1]["og"]
                c["dw"] = r[1]["dw"]
    # Spells the game can do: every sentence one it knows (duelyst_effects.parse_spell), each with
    # the pack's fx animation for it.
    units = {c["name"]: c for c in cards if c["type"] == "Unit" and c["official"] and not c["general"] and c["name"]}
    fx_names = {f[:-5] for f in os.listdir(PACK_FX) if f.endswith(".tres")} if os.path.isdir(PACK_FX) else set()
    for c in cards:
        if c["type"] != "Spell" or not c["official"] or c["token"] or c["hidden"] or c["cost"] is None                 or c["faction"] == "Neutral":
            continue
        effs = duelyst_effects.parse_spell(c["text"], tokens, units)
        if c["name"] in duelyst_effects.SPELLS:
            c["here"], effs = duelyst_effects.SPELLS[c["name"]]
            c["cost"] = getattr(duelyst_effects, "SPELL_COSTS", {}).get(c["name"], c["cost"])
            effs = duelyst_effects.fill_summons(effs, tokens, units)
        if effs:
            c["playable"] = True
            c["spell"] = effs
            c["spell_fx"] = duelyst_effects.spell_fx(c["name"], effs, fx_names)
    # Hand-translated units (duelyst_effects.UNITS) and the generals' Bloodbound spells
    # (duelyst_effects.BLOODBOUND).
    units = {c["name"]: c for c in cards if c["type"] == "Unit" and c["official"] and not c["general"] and c["name"]}
    for c in cards:
        u = duelyst_effects.UNITS.get(c["name"])
        if u is None or c["type"] != "Unit" or not c["official"] or c["general"] or c["token"] or c["hidden"]:
            continue
        ok = True
        for key in ("start", "end", "surge", "bond", "on_spell", "og", "dw", "ally", "on_fight", "on_heal", "on_hurt",
                    "deathwatch", "every_turn", "reveal", "on_enemy_spell"):
            if key in u:
                effs = duelyst_effects.fill_summons(u[key], tokens, units)
                if effs is False:
                    ok = False
                c[key] = effs if effs is not False else []
        if not ok:
            continue
        c["playable"] = True
        c["kw_list"] = u.get("kw", [])
        if "bb_swap" in u:
            c["bb_swap"] = u["bb_swap"]
        if "sentinel" in u:
            c["sentinel"] = u["sentinel"]
            c["sentinel_token"] = {"name": "Watchful Sentinel (%s)" % c["faction"], "p": 3, "t": 3,
                                   "sprite": duelyst_effects.SENTINEL_SPRITES.get(c["faction"], "")}
        for flag in ("rancour", "moloki", "dread", "rizen", "kujata", "visionar", "vindicator", "mandrake",
                     "infil_pow", "infil_celerity", "denadoro", "ally_tribe", "basilysk", "zeal_pow", "zeal_golems",
                     "ally_max_p", "ally_near", "full_pow", "elyx", "sarugi", "dervish_t", "dervish_p", "on_wraithling", "backstab",
                     "dies_on_respawn", "backliner", "spell_tax", "home_pow", "stun_double", "rampage", "return_once", "guard_gen", "seraph", "zir", "judicator",
                     "skullprophet", "fate_watch"):
            if flag in u:
                c[flag] = u[flag]
        if "grow" in u:
            c["grow_n"] = u["grow"]
        if "here" in u:
            c["here"] = u["here"]  # How it plays here, when it differs from Duelyst's text.
    for c in cards:
        key = c["id"].replace("Spell.", "")
        if c["type"] == "Spell" and c["id"].startswith("Spell.") and key in duelyst_effects.BLOODBOUND:
            text, effs = duelyst_effects.BLOODBOUND[key]
            effs = duelyst_effects.fill_summons(effs, tokens, units)
            if effs is False:
                print("  Bloodbound %s: unknown creature" % key)
                continue
            c["playable"] = True
            c["bloodbound"] = True
            c["spell"] = effs
            c["bb_text"] = text
            if key in duelyst_effects.BLOODBOUND_UP:
                up_text, up_effs = duelyst_effects.BLOODBOUND_UP[key]
                up_effs = duelyst_effects.fill_summons(up_effs, tokens, units)
                if up_effs is not False:
                    c["up"] = {"text": up_text, "spell": up_effs,
                               "cost": duelyst_effects.BLOODBOUND_UP_COSTS.get(key, duelyst_effects.BLOODBOUND_UP_COST)}
                    c["bb_text"] = "%s With %d+ mana it's Empowered: %s" % (text, c["up"]["cost"], up_text)
            fx = duelyst_effects.BLOODBOUND_FX.get(key, "")
            c["spell_fx"] = fx if fx in fx_names else duelyst_effects.spell_fx(c["name"], effs, fx_names)
    # Airdrop (the user's version): it lands right in front of the enemy general. Infiltrate: it comes
    # in at the enemy's back line, like Backstab.
    for c in cards:
        if c["type"] == "Unit" and re.search(r"Airdrop", c["text"]):
            c["airdrop"] = 1
        if c["type"] == "Unit" and re.search(r"Infiltrate", c["text"]):
            c["infiltrate"] = 1
        if c["type"] == "Unit" and re.search(r"Frenzy", c["text"]):
            c["frenzy"] = 1  # Frenzy (the user's rule): the enemy's backliners first.
    # Artifacts the game can do (duelyst_effects.ARTIFACTS): equipment on the enchantment page.
    for c in cards:
        if c["type"] != "Artifact" or not c["official"] or c["token"] or c["hidden"] or c["cost"] is None:
            continue
        a = duelyst_effects.artifact(c, tokens, units)
        if a is not None:
            c["playable"] = True
            c["artifact"] = a
    # Cards made for this game (not in Duelyst).
    cards.append({
        "id": "Custom.MoondropElixir", "set": "custom", "faction": "Lyonar", "type": "Spell", "name": "Moondrop Elixir",
        "text": "(A card made for this game.)", "cost": 1, "attack": None, "health": None, "rarity": "Common", "tribe": "",
        "keywords": [], "general": False, "token": False, "hidden": False, "official": True, "sprite": "", "signature": "",
        "playable": True, "spell": [{"do": "mend", "who": "near_friend", "n": 5, "damaged": True}],
        "here": "Heal 5 damage from your closest damaged creature.", "spell_fx": "fx_heal",
    })
    # Primeval Titan for Magmar and Vanar (the user's, 2026-11-19): the Magic card in Duelyst.
    for fac, sprite in (("Magmar", "f5_megabrontodon"), ("Vanar", "f6_draugarlord")):
        cards.append({
            "id": "Custom.PrimevalTitan" + fac, "set": "custom", "faction": fac, "type": "Unit", "name": "Primeval Titan",
            "text": "(A card made for this game, from Magic.)", "cost": 6, "attack": 6, "health": 6, "rarity": "Legendary",
            "tribe": "", "keywords": ["Trample"], "general": False, "token": False, "hidden": False, "official": True,
            "sprite": sprite, "signature": "", "playable": True, "kw_list": ["Trample"], "titan": 2,
            "here": "6/6 trample. When it's summoned and each time it respawns, twice: a large mana crystal of the colour you need next appears just behind it, or, once your mana is maxed out, 3 damage to the farthest enemy (a second apart).",
        })
    # Every card's text as it plays here (Spell Books, the spell menu, the spreadsheet): the
    # hand-written "Here:" text, or one made from its effects (tools/duelyst_text.py).
    import duelyst_text
    for c in cards:
        if not c.get("playable") or c.get("here") or c.get("bloodbound"):
            continue
        if c["type"] == "Unit":
            c["here"] = duelyst_text.describe_unit(c)
        elif c["type"] == "Spell" and c.get("spell"):
            c["here"] = duelyst_text.describe_effects(c["spell"])
        elif c["type"] == "Artifact" and c.get("artifact"):
            c["here"] = duelyst_text.describe_artifact(c["artifact"])
    os.makedirs(os.path.dirname(OUT_JSON), exist_ok=True)
    with open(OUT_JSON, "w", encoding="utf-8", newline="\n") as f:
        json.dump(cards, f, indent=0, ensure_ascii=False)
        f.write("\n")

    # The spreadsheet: playable cards (not generals, tokens or hidden ones) by faction.
    wb = Workbook()
    wb.remove(wb.active)
    # "In game": Yes if the game plays it; the No rows (greyed) are what's still to do.
    # "Text" is how the card plays in this game (cards not in yet: Duelyst's text); Duelyst's own
    # wording is at the far right.
    heads = ["Name", "In game", "Type", "Cost", "Attack", "Health", "Rarity", "Tribe", "Keywords", "Text", "Set", "Sprite", "Id", "Duelyst text"]
    widths = [26, 8, 9, 6, 7, 7, 10, 12, 22, 70, 11, 26, 34, 60]
    order = ["Lyonar", "Songhai", "Vetruvian", "Abyssian", "Magmar", "Vanar", "Neutral"]
    summary = []
    for fac in order:
        # The generals' Bloodbound spells are hidden in Duelyst's collection, but they're cards here.
        rows = [c for c in cards if c["faction"] == fac and not c["general"] and not c["token"] and c["official"]
                and (not c["hidden"] or c.get("bloodbound"))]
        kind = lambda c: "Bloodbound" if c.get("bloodbound") else c["type"]
        rows.sort(key=lambda c: (["Unit", "Spell", "Artifact", "Bloodbound"].index(kind(c)) if kind(c) in ("Unit", "Spell", "Artifact", "Bloodbound") else 4,
                                 c["cost"] if c["cost"] is not None else 99, c["name"]))
        sh = wb.create_sheet(fac)
        sh.append(heads)
        for col in range(1, len(heads) + 1):
            cell = sh.cell(row=1, column=col)
            cell.font = Font(bold=True, color="FFFFFF")
            cell.fill = PatternFill("solid", fgColor="2B2730")
        for c in rows:
            text = (c.get("bb_text") or c.get("here") or c["text"]) if c["playable"] else c["text"]
            sh.append([c["name"], "Yes" if c["playable"] else "No", kind(c), c["cost"], c["attack"], c["health"], c["rarity"], c["tribe"],
                       ", ".join(c["keywords"]), text, c["set"], c["sprite"], c["id"], c["text"]])
            for col in range(1, len(heads) + 1):
                sh.cell(row=sh.max_row, column=col).fill = PatternFill("solid", fgColor=FILLS.get(fac, "FFFFFF") if c["playable"] else "D9D9D9")
                if not c["playable"]:
                    sh.cell(row=sh.max_row, column=col).font = Font(color="666666")
            sh.cell(row=sh.max_row, column=10).alignment = Alignment(wrap_text=True, vertical="top")
        for col, w in enumerate(widths, start=1):
            sh.column_dimensions[get_column_letter(col)].width = w
        sh.freeze_panes = "C2"
        sh.auto_filter.ref = "A1:%s%d" % (get_column_letter(len(heads)), sh.max_row)
        units = sum(1 for c in rows if c["type"] == "Unit")
        ing = lambda kind: "%d / %d" % (sum(1 for c in rows if c["type"] == kind and c["playable"]), sum(1 for c in rows if c["type"] == kind))
        summary.append((fac, len(rows), units, sum(1 for c in rows if c["type"] == "Spell"),
                        sum(1 for c in rows if c["type"] == "Artifact"), sum(1 for c in rows if c["sprite"]),
                        ing("Unit"), ing("Spell"), ing("Artifact")))
    sm = wb.create_sheet("Summary", 0)
    sm.append(["Faction", "Cards", "Units", "Spells", "Artifacts", "Units with a sprite", "Units in game", "Spells in game", "Artifacts in game"])
    for r in summary:
        sm.append(list(r))
    sm.append(["All", sum(r[1] for r in summary), sum(r[2] for r in summary), sum(r[3] for r in summary),
               sum(r[4] for r in summary), sum(r[5] for r in summary)])
    for col, w in enumerate([12, 8, 8, 8, 10, 18, 14, 14, 16], start=1):
        sm.column_dimensions[get_column_letter(col)].width = w
    wb.save(OUT_XLSX)
    print("Wrote %s (%d entries) and %s" % (os.path.relpath(OUT_JSON, ROOT), len(cards), os.path.relpath(OUT_XLSX, ROOT)))
    for r in summary:
        print("  %-10s %3d cards: %3d units, %3d spells, %2d artifacts; %3d units with a sprite; in game: units %s, spells %s, artifacts %s" % r)


if __name__ == "__main__":
    main()
