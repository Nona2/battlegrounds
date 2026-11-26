"""Card text for Duelyst cards as they play in this game (not Duelyst's wording): used by
tools/duelyst_cards.py for every card that has no hand-written "Here:" text, so the Spell Books
screen, the spell menu and the spreadsheet all say what the card really does here.

describe_effects(effs) -> "2 damage to the closest enemy creature. You heal 3."
describe_unit(card) -> "Provoke (a defender). When cast: ..."
describe_artifact(fields) -> "Your punches deal +2. ..."
"""

WHO = {
    "": "", "self": "it", "own_wiz": "you", "enemy_wiz": "the enemy general", "both_wiz": "both generals",
    "near_enemy": "the closest enemy creature", "near_friend": "your closest creature", "near_any": "the closest creature",
    "enemy": "the closest enemy (creature or general)", "all": "every creature and both generals",
    "all_enemies": "every enemy creature", "all_enemies_wiz": "every enemy (creatures and general)",
    "all_minions": "every creature", "all_friends": "your creatures", "near_all": "everything near it",
    "near_enemies": "the enemy creatures near it", "near_enemies_wiz": "the enemies near it",
    "near_friends": "your creatures near it", "around_enemy_wiz": "the enemy creatures near the enemy general",
    "row_enemies": "the enemy creatures level with it", "row_friends": "your creatures level with it",
    "random_any": "a random creature or general", "enemy_area": "the closest enemy creature and the enemy creatures near it",
    "enemy_area_wiz": "the enemies near the closest enemy creature", "area_all": "every creature near the closest enemy creature",
    "area_friends": "your creatures near the closest enemy creature", "centre_all": "everything near the middle line",
    "own_half_all": "everything on your half (you too)", "fight_foe": "the creature it's fighting",
    "summoned": "the creature just cast", "lonely_enemies": "every enemy with no other enemy near it",
    "lowest_any": "the creature with the lowest attack", "ranged_enemy": "the closest enemy creature with Ranged",
}
WHERE = {"here": "where it was", "near": "next to it", "near_wiz": "by you", "random": "on your half", "corner": "in a corner of your half",
         "around_foe": "around the enemy general"}
KW_TEXT = {
    "Provoke": "Provoke (a defender)", "Flying": "Flying", "Rush": "Rush (haste)", "Forcefield": "Forcefield (the first hit does nothing)",
    "Ranged": "Ranged (shoots from the back)", "Celerity": "Celerity (strikes twice)", "Rebirth": "Rebirth (leaves an Egg that hatches back into it)",
    "Hexproof": "Can't be picked by enemy spells", "Frenzy": "Frenzy (goes for the enemy's backliners first)", "Deathtouch": "Destroys any creature it damages", "Wall": "A Wall (it doesn't move)",
}


def _who(e):
    w = WHO.get(e.get("who", ""), e.get("who", "").replace("_", " "))
    if e.get("random"):
        w = w.replace("the closest enemy creature", "a random enemy creature").replace("the closest enemy (creature or general)", "a random enemy")
        w = w.replace("your closest creature", "a random creature of yours")
    extra = []
    if e.get("damaged"):
        extra.append("damaged")
    if e.get("stunned"):
        extra.append("stunned")
    if e.get("full_health"):
        extra.append("undamaged")
    if extra:
        w = w.replace("creature", " ".join(extra) + " creature", 1)
    if e.get("tribe"):
        w = w.replace("creature", e["tribe"], 1)
    if e.get("name_is"):
        w = w.replace("creatures", e["name_is"] + "s", 1).replace("creature", e["name_is"], 1)
    if "max_p" in e:
        w += " with %d or less attack" % e["max_p"]
    if "max_cost" in e:
        w += " that costs %d or less" % e["max_cost"]
    if e.get("far"):
        w += " that isn't near either general"
    if e.get("fighting"):
        w += " that's in a fight"
    if e.get("infiltrated"):
        w += " on the enemy's half"
    return w


def _summon(e):
    n = int(e.get("n", 1))
    what = "%d/%d %s" % (e.get("p", 0), e.get("t", 0), e.get("name", "creature"))
    kws = [k for k in e.get("kws", []) if k in KW_TEXT and k != "Wall"]
    if e.get("wall"):
        kws = ["Wall"] + kws
    if kws:
        what += " with " + ", ".join(kws)
    where = WHERE.get(e.get("where", "near"), "")
    return ("A %s %s" % (what, where) if n == 1 else "%d %ss %s" % (n, what, where)).strip()


def describe_effect(e):
    d = e.get("do", "")
    n = int(e.get("n", 0))
    w = _who(e)
    if d == "dmg":
        s = "%d damage to %s" % (n, w)
        if "egg_n" in e:
            s += " (%d if you have an Egg)" % e["egg_n"]
        if "heal_n" in e:
            s += " (%d if anything was healed in the last 8 s)" % e["heal_n"]
        return s
    if d == "heal":
        return "You heal %d" % n if e.get("who") == "own_wiz" else "%s heal %d" % (w.capitalize(), n)
    if d == "mend":
        s = "Heal %s damage from %s" % ("all" if n >= 99 else n, w)
        if e.get("then"):
            s += "; then " + describe_effects(e["then"]).rstrip(".")
        return s
    if d == "fullheal":
        return "Fully heal %s" % w
    if d == "drain":
        return "Drain %d from the enemy general (they lose it, you gain it)" % n
    if d == "buff":
        if e.get("per_tribe"):
            return "%s gets +%d/+%d for good for each %s you have" % (w.capitalize(), e["per_tribe"], e["per_tribe"], e.get("tribe", ""))
        p = "attack equal to your punch damage" if e.get("p_punch") else ("attack equal to its health" if e.get("p_tough") else None)
        if p:
            s = "%s gets %s, for good" % (w.capitalize(), p)
        else:
            s = "%s get%s %+d/%+d for good" % (w.capitalize(), "" if w.startswith("your creatures") else "s", e.get("p", 0), e.get("t", 0))
        if e.get("tribe_t"):
            s += " (+%d health more if it's a %s)" % (e["tribe_t"][1], e["tribe_t"][0])
        return s
    if d == "tpow":
        return "%s get%s %+d attack until it respawns" % (w.capitalize(), "" if w.startswith("your creatures") or w.startswith("every") else "s", n)
    if d == "destroy":
        return "Destroy %s" % w
    if d == "stun":
        return "Stun %s" % w
    if d == "steal":
        return "Take %s for good" % w
    if d == "threaten":
        return "Take %s until it respawns" % w
    if d == "crystal":
        return "You gain a mana crystal"
    if d == "fight":
        return "It fights the closest enemy creature (it appears right in front of it)"
    if d == "copy":
        return "%s cop%s of it %s" % (n or 1, "y" if (n or 1) == 1 else "ies", WHERE.get(e.get("where", "near"), ""))
    if d == "resummon":
        return "It comes back %s" % WHERE.get(e.get("where", "here"), "")
    if d in ("summon", "star_fury"):
        s = _summon(e)
        if d == "star_fury":
            s = "A %s in front of each enemy creature and the enemy general" % e.get("name", "creature")
        if e.get("trait"):
            s += ", with a random ability"
        return s
    if d == "grant":
        return "%s gain%s %s%s" % (w.capitalize(), "" if w.startswith("your creatures") else "s", KW_TEXT.get(e.get("kw"), e.get("kw")),
                                  " until it respawns" if e.get("until_respawn") else "")
    if d == "tbuff":
        return "%s get%s +%d/+%d until it respawns" % (w.capitalize(), "" if w.startswith("your creatures") else "s", n, n)
    if d == "punch_once":
        return "Your next punch that lands deals +%d" % n
    if d == "punch":
        return "Your punches deal +%d for good" % n
    if d == "wiz_timer":
        secs = 8 * int(e.get("turns", 1))
        return {
            "psionic": "For %d s your punches deal double damage to creatures" % secs,
            "kinetic": "For %d s your creatures come in with +1/+1" % secs,
            "double": "For %d s your punches deal double damage" % secs,
            "flash": "For %d s the next creature you cast costs 2 less and comes in with 2 damage" % secs,
            "falcius": "For %d s your punches deal +2" % secs,
            "gates": "For %d s your damage spells deal +2" % secs,
            "vortex": "For %d s the next sorcery you cast costs 1 less" % secs,
            "tears": "For %d s your punches deal +2 for each artifact you have" % secs,
            "devourer": "For %d s the next creature you cast costs 1" % secs,
            "darkfire": "For %d s the next creature you cast costs 2 less" % secs,
            "rift": "For %d s the creatures you cast land at the enemy's back line" % secs,
        }.get(e.get("key"), "A boost for %d s" % secs)
    if d == "foe_timer":
        return "For 8 s the enemy's sorceries cost 2 more"
    if d == "egg":
        if e.get("of") == "self":
            return "An Egg of itself %s (it hatches in 12 s)" % WHERE.get(e.get("where", "near"), "")
        return "A %s Egg %s (it hatches in 12 s)" % (e.get("name", e.get("of", "")), WHERE.get(e.get("where", "near"), ""))
    if d == "hatch":
        return "Your closest Egg hatches now"
    if d == "hatch_all":
        return "All your Eggs hatch now"
    if d == "egg_all":
        return "Each of your other creatures leaves an Egg of itself behind it"
    if d == "egg_self":
        return "It turns into an Egg (it hatches back in 12 s)"
    if d == "egg_plus":
        return "%s turn%s into Eggs that hatch back%s" % (w.capitalize(), "" if w.startswith("your creatures") else "s", " with +%d/+%d" % (n, n) if n else "")
    if d == "dispel":
        return "Dispel %s (it loses its buffs and given keywords)" % w
    if d == "transform":
        return "%s become%s a %d/%d %s for good" % (w.capitalize(), "" if w.startswith(("your creatures", "every")) else "s", e.get("p", 0), e.get("t", 0), e.get("name", ""))
    if d == "transform_stolen":
        return "It becomes your %s and stays" % e.get("name", "")
    if d == "cast_free":
        return "%s goes off for free" % e.get("name", "a spell")
    if d == "cast_random":
        return "A random spell of its faction goes off for free"
    if d == "behind_wiz":
        return "%s is thrown behind you" % w.capitalize()
    if d == "to_foe":
        return "%s jumps in front of the closest enemy creature" % w.capitalize()
    if d == "summon_random":
        what = e.get("tribe") or e.get("pool", "creature")
        bonus = " with +%d/+%d" % (e["bonus"], e["bonus"]) if e.get("bonus") else ""
        return "A random %s%s %s" % (what, bonus, WHERE.get(e.get("where", "here"), ""))
    if d == "shove":
        return "%s is shoved back toward its own side" % w.capitalize()
    if d == "ambush":
        return "%d random infiltrators of its faction come in at the enemy's back line" % n
    if d == "copy_stunned":
        return "A copy (yours) of the closest stunned creature, by you"
    if d == "copy_spell":
        return "the sorcery the enemy cast goes off for you too, for free"
    if d == "copy_summoned":
        return "a copy (yours) of the creature that set it off"
    if d == "swap_summoned":
        return "it swaps places with the creature that set it off"
    if d == "enable":
        s = "enable %d random card%s of your book" % (n or 1, "" if (n or 1) == 1 else "s")
        if e.get("foe"):
            s += " (the enemy enables %d too)" % e["foe"]
        if e.get("if_egg"):
            s = "if you have an Egg, " + s
        return s[0].upper() + s[1:]
    if d == "enable_per":
        return "Enable a random card for each of %s" % w
    if d == "gfight":
        return "%s gains: whenever it starts a fight, %s" % (w.capitalize(), describe_effects(e.get("effects", [])).rstrip(".").lower())
    if d == "next":
        return {
            "flash": "For 5 s the next creature you cast costs 2 less and comes in with 2 damage (stacks)",
            "waltz": "For 5 s the next Backstab creature you cast costs 1 less and gets +1/+1 (stacks)",
            "vortex": "For 5 s the next sorcery you cast costs 1 less (stacks)",
            "darkfire": "For 5 s the next creature you cast costs 2 less (stacks)",
            "devourer": "For 5 s the next creature you cast costs 1",
            "dreams": "For 5 s, each time one of your creatures dies, enable a random card",
        }.get(e.get("key"), "A boost for the next thing you cast (5 s)")
    if d == "devour":
        return "It destroys your creatures next to it and gets +2/+2 for good for each"
    if d == "swap_self":
        return "It swaps places with the closest enemy creature"
    if d == "equip":
        return "You equip %s" % e.get("name", "an artifact")
    if d == "equip_random":
        return "You equip %d random artifact%s of its faction" % (n or 1, "" if (n or 1) == 1 else "s")
    if d == "drain_per_tribe":
        return "Drain 1 from the enemy general for each other %s you have" % e.get("tribe", "")
    if d == "raise_tribe":
        return "Every %s of yours that died this duel comes back" % e.get("tribe", "")
    if d == "raise_random":
        return "A random creature of yours that died this duel comes back"
    if d == "mirror":
        return "It becomes a copy of the closest enemy creature"
    if d == "repair":
        return "Your artifacts are repaired to full durability"
    if d == "double_stats":
        return "%s gets its attack and health doubled, for good" % w.capitalize()
    if d == "double_health":
        return "%s gets its health doubled, for good" % w.capitalize()
    if d == "invuln":
        return "%s take%s no damage until it respawns" % (w.capitalize(), "" if w.startswith("your creatures") else "s")
    if d == "shield_wiz":
        return "You take no damage for 8 s"
    if d == "gdw":
        return "%s gain%s: when it dies, %s" % (w.capitalize(), "" if w.startswith("your creatures") else "s", describe_effects(e.get("effects", [])).rstrip(".").lower())
    if d == "gwatch":
        return "%s gains: whenever another creature dies, %s" % (w.capitalize(), describe_effects(e.get("effects", [])).rstrip(".").lower())
    if d == "mana_gain":
        return "You gain %d mana%s" % (n, " and the enemy gains %d" % e["foe"] if e.get("foe") else "")
    if d == "dispel":
        return "Dispel %s" % w
    # The rest are hand-written spells (they have their own text); a fallback just in case.
    return d.replace("_", " ").capitalize()


def _lower(s):
    """A sentence after a "When ...:" label starts lower case ("When cast: it fights...")."""
    return s[:1].lower() + s[1:]


def describe_effects(effs):
    parts = [describe_effect(e) + (" (only while it's near your general)" if e.get("zeal") else "") for e in effs]
    return " ".join(p[0].upper() + p[1:] + ("" if p.endswith(".") else ".") for p in parts if p)


SENTINEL_WHEN = {"summon": "the enemy casts a creature", "attack": "the enemy general punches", "spell": "the enemy casts a sorcery"}
TRIGGERS = [
    ("reveal", "On reveal: "), ("on_enemy_spell", "Whenever the enemy casts a sorcery: "),
    ("og", "When cast: "), ("dw", "When it dies: "), ("start", "Each time it respawns: "), ("end", "After each fight: "),
    ("surge", "Blood Surge (after you cast your Bloodbound spell): "), ("bond", "Bond (cast while you have another of its tribe): "),
    ("on_spell", "Whenever you cast a sorcery: "), ("on_fight", "Whenever it starts a fight: "),
    ("on_heal", "Whenever anything is healed: "), ("on_hurt", "Whenever it takes damage: "),
    ("deathwatch", "Whenever another creature dies: "), ("every_turn", "Every 8 s: "),
]
FLAGS = {
    "rancour": "Gains attack equal to the damage your general takes.",
    "rizen": "Whenever the enemy casts a creature, it leaves an Egg of itself.",
    "dread": "Your Eggs hatch with +%d/+%d.",
    "kujata": "Your creatures cost 1 less and come in with 1 damage.",
    "visionar": "+1/+1 for good whenever anyone casts a sorcery or enchantment.",
    "vindicator": "+%d/+%d for good whenever the enemy casts anything.",
    "basilysk": "+%d/+%d for good whenever the enemy casts a sorcery or enchantment.",
    "mandrake": "Costs 1 less for each creature anyone has cast since you last cast it.",
    "infil_pow": "+%d attack while on the enemy's half (where it comes in).",
    "infil_celerity": "Strikes twice while on the enemy's half.",
    "denadoro": "Your creatures always count as on the enemy's half.",
    "zeal_pow": "+%d attack while near your general.",
    "zeal_golems": "While it's near your general, your Golems get +%d attack.",
    "full_pow": "+%d attack while undamaged.",
    "elyx": "Your creatures move faster.",
    "sarugi": "Your sorceries cost %d less.",
    "dervish_t": "Your Dervishes get +%d health.",
    "dervish_p": "Your Dervishes get +%d attack.",
    "on_wraithling": "+%d attack whenever you summon a Wraithling.",
    "backstab": "Backstab (%d): it comes in at the enemy's back line (level with you) and its first blow each time deals +%d.",
    "infiltrate": "Infiltrate: it comes in at the enemy's back line (level with you) and heads for the enemy.",
    "backliner": "A backliner.",
    "frenzy": "Frenzy: it goes for the enemy's backliners first (fighting what's in its way); if its target dies, it respawns.",
    "home_pow": "Home Ground: +%d attack while it's on your half of the court.",
    "stun_double": "Deals double damage to stunned creatures.",
    "rampage": "Rampage: when it wins a fight it doesn't respawn, it goes after the next enemy.",
    "return_once": "The first time it dies, it comes back at its portal.",
    "guard_gen": "While it's in play, enemy creatures can't attack your general.",
    "seraph": "Every 8 s, the first sorcery you cast costs %d less.",
    "zir": "When your general would die, Grandmaster Z'ir dies instead and your general carries on with its health.",
    "judicator": "Your creatures near it can't be picked by enemy spells.",
    "skullprophet": "While it's in play, the enemy general's punches deal 1 less.",
    "fate_watch": "Whenever the enemy enables a card, it gains a random ability.",
    "spell_tax": "While it's in play your sorceries cost %d more.",
    "dies_on_respawn": "It's gone when it would respawn.",
    "airdrop": "Airdrop: it lands at the enemy's back line (level with you) and heads for the enemy.",
}


def describe_unit(c):
    parts = []
    if c.get("sentinel"):
        parts.append("Sentinel: it comes in disguised as a 3/3 Watchful Sentinel and turns into this card when %s." % SENTINEL_WHEN.get(c["sentinel"], "its condition is met"))
    kws = [KW_TEXT.get(k, k) for k in c.get("kw_list", [])]
    if kws:
        parts.append(", ".join(kws) + ".")
    if c.get("grow_n"):
        parts.append("Grow +%d/+%d (each time it respawns)." % (c["grow_n"], c["grow_n"]))
    for flag, text in FLAGS.items():
        if flag in c:
            v = c[flag]
            parts.append(text.replace("%d", str(v)) if "%d" in text else text)
    if c.get("ally"):
        tribe = c.get("ally_tribe", "")
        cond = " a %s" % tribe if tribe else ""
        if c.get("ally_max_p"):
            cond += " with %d or less attack" % c["ally_max_p"]
        if c.get("ally_near"):
            cond += " near it"
        parts.append("Whenever you cast%s creature: %s" % (cond or " a", _lower(describe_effects(c["ally"]))))
    for key, label in TRIGGERS:
        if c.get(key):
            parts.append(label + _lower(describe_effects(c[key])))
    return " ".join(parts)


ART = {
    "atk": "Your punches deal +%d.", "armor": "You take %d less from every hit.", "kill_heal": "A kill by your punch heals you %d.",
    "no_die": "You can't go below 1 life.", "stun_hit": "An enemy creature your punch hits is stunned.",
    "hex_hit": "An enemy creature your punch hits drops to 1 attack until it respawns.",
    "aura_atk": "Your creatures near you get +%d attack.", "grow_all": "All your creatures grow +%d/+%d each time they respawn.",
    "shatter_hit": "Your punch destroys a stunned enemy creature.", "dredge": "A creature you punch lands at a random spot on your half.",
    "twin": "+%d punch damage each time your creature or general takes damage (while it lasts).",
    "spell_dmg": "Your damage spells deal +%d.", "grimwar": "+%d punch damage each time a creature dies (while it lasts).",
    "gen_backstab": "Your punch deals +%d to a creature busy fighting something else.", "fast": "You walk faster.",
    "pavise": "Your creatures near you get +%d attack and Provoke.",
    "chakram": "Your creatures get +%d attack and Frenzy.",
}
ART_LISTS = {"on_hit": "When your punch deals damage: ", "on_kill": "When your punch destroys a creature: ",
             "on_spell": "Whenever you cast a sorcery: ", "every_turn": "Every 8 s: ", "on_heal": "Whenever anything is healed: ",
             "on_break": "When it breaks: "}


def describe_artifact(a):
    parts = []
    for k, text in ART.items():
        if k in a:
            parts.append(text.replace("%d", str(a[k])))
    for k, label in ART_LISTS.items():
        if a.get(k):
            parts.append(label + _lower(describe_effects(a[k])).replace("near it", "near you"))
    return " ".join(parts)
