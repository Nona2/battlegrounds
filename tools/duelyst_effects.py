"""Turns Duelyst card text into effects the game can play (used by tools/duelyst_cards.py).

parse(text, tokens) -> (keywords, {"og": [...], "dw": [...]}) or None when any part of the text is
something the game can't do yet (drawing, the action bar, Bloodbound spells, MECHAZ0R, tiles,
artifacts, moving on a grid...). Each effect is a dict for Sim._duelyst_effects:
  {"do": "dmg" | "heal" | "drain" | "buff" | "tpow" | "destroy" | "stun" | "steal" | "crystal" |
          "fight" | "copy" | "resummon" | "summon",
   "who": target (see below), "n": amount, ...}
Targets: enemy (the closest enemy creature or general), near_enemy (closest enemy creature nearby),
near_friend (closest other friendly creature nearby), near_any (closest other creature nearby),
all_friends, near_all (every creature and general nearby), near_enemies (enemy creatures nearby),
near_enemies_wiz (enemy creatures and the enemy general nearby), near_friends (friendly creatures
nearby), own_wiz, enemy_wiz, both_wiz, ranged_enemy (an enemy creature with Ranged).
"""
import re

KEYWORDS = ["Provoke", "Flying", "Rush", "Forcefield", "Ranged", "Celerity", "Rebirth"]
WORDS = {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6}

# (pattern, function(match) -> effect). Checked in order on each sentence.
RULES = [
    (r"Deal (\d+) damage to an enemy", lambda m: {"do": "dmg", "who": "enemy", "n": int(m[1])}),
    (r"Deal (\d+) damage to your General", lambda m: {"do": "dmg", "who": "own_wiz", "n": int(m[1])}),
    (r"Deal (\d+) damage to BOTH Generals", lambda m: {"do": "dmg", "who": "both_wiz", "n": int(m[1])}),
    (r"Deal (\d+) damage to the enemy General", lambda m: {"do": "dmg", "who": "enemy_wiz", "n": int(m[1])}),
    (r"Deal (\d+) damage to a nearby enemy minion", lambda m: {"do": "dmg", "who": "near_enemy", "n": int(m[1])}),
    (r"Deal (\d+) damage to everything around it", lambda m: {"do": "dmg", "who": "near_all", "n": int(m[1])}),
    (r"Deal (\d+) damage to all enemy minions around it", lambda m: {"do": "dmg", "who": "near_enemies", "n": int(m[1])}),
    (r"This minion deals (\d+) damage to all enemies around it", lambda m: {"do": "dmg", "who": "near_enemies_wiz", "n": int(m[1])}),
    (r"Deal (\d+) damage to ANY minion in front of this", lambda m: {"do": "dmg", "who": "near_any", "n": int(m[1])}),
    (r"Restore (\d+) Health to (?:your General|anything)", lambda m: {"do": "heal", "who": "own_wiz", "n": int(m[1])}),
    (r"Restore (\d+) Health to BOTH Generals", lambda m: {"do": "heal", "who": "both_wiz", "n": int(m[1])}),
    (r"Steal (\d+) Health from the enemy General", lambda m: {"do": "drain", "who": "enemy_wiz", "n": int(m[1])}),
    (r"Give a nearby friendly minion \+(\d+)/\+(\d+)", lambda m: {"do": "buff", "who": "near_friend", "p": int(m[1]), "t": int(m[2])}),
    (r"Give a nearby friendly minion \+(\d+) Attack this turn", lambda m: {"do": "tpow", "who": "near_friend", "n": int(m[1])}),
    (r"Give all friendly minions \+(\d+) Attack this turn", lambda m: {"do": "tpow", "who": "all_friends", "n": int(m[1])}),
    (r"Give ANY nearby minion \+(\d+) Attack, but -(\d+) Health", lambda m: {"do": "buff", "who": "near_any", "p": int(m[1]), "t": -int(m[2])}),
    (r"Give a nearby enemy -(\d+) attack this turn", lambda m: {"do": "tpow", "who": "near_enemy", "n": -int(m[1])}),
    (r"Give \+(\d+) Health to friendly minions around it", lambda m: {"do": "buff", "who": "near_friends", "p": 0, "t": int(m[1])}),
    (r"Destroy a nearby enemy minion with (\d+) or less attack", lambda m: {"do": "destroy", "who": "near_enemy", "max_p": int(m[1])}),
    (r"Destroy a random nearby enemy minion", lambda m: {"do": "destroy", "who": "near_enemy", "random": True}),
    (r"Destroy an enemy minion with Ranged", lambda m: {"do": "destroy", "who": "ranged_enemy"}),
    (r"Stun a nearby enemy", lambda m: {"do": "stun", "who": "near_enemy"}),
    (r"Take control of a nearby enemy minion with (\d+) or less Attack", lambda m: {"do": "steal", "who": "near_enemy", "max_p": int(m[1])}),
    (r"Permanently gain 1 mana crystal", lambda m: {"do": "crystal"}),
    (r"This minion fights a nearby enemy minion", lambda m: {"do": "fight", "who": "near_enemy"}),
    (r"Summon a copy of this minion on a nearby space", lambda m: {"do": "copy", "n": 1, "where": "near"}),
    (r"Summon two copies of this minion on random spaces", lambda m: {"do": "copy", "n": 2, "where": "random"}),
    (r"Re-summon this minion on a random space", lambda m: {"do": "resummon", "where": "random"}),
    (r"Re-summon this minion in a random corner", lambda m: {"do": "resummon", "where": "corner"}),
]
# "Summon a 3/2 Ghost Wolf on this space", "Summon six Wraithlings on random spaces", ...
SUMMON = re.compile(r"Summon (a|an|one|two|three|four|five|six) (?:(\d+)/(\d+) )?(Ranged )?([A-Z][\w' -]*?)(?:s| minion)?"
                    r"(?: with (Provoke))? (on this space|in a random nearby space|nearby|on random spaces|near your General)$")


def parse(text, tokens):
    text = re.sub(r"\s+", " ", text).strip()
    # Leading keywords ("Rush Opening Gambit: ...").
    head = re.split(r"(Opening Gambit|Dying Wish)", text, maxsplit=1)[0]
    kws = [w for w in head.replace(",", " ").split() if w]
    if any(k not in KEYWORDS for k in kws):
        return None
    effects = {"og": [], "dw": []}
    for kind, body in re.findall(r"(Opening Gambit|Dying Wish): (.*?)(?= (?:Opening Gambit|Dying Wish):|$)", text):
        key = "og" if kind == "Opening Gambit" else "dw"
        for sentence in [s.strip() for s in re.split(r"\.(?:\s|$)", body) if s.strip()]:
            eff = None
            for pat, make in RULES:
                m = re.fullmatch(pat + r"\.?", sentence)
                if m:
                    eff = make(m)
                    break
            if eff is None:
                m = SUMMON.fullmatch(sentence.rstrip("."))
                if m:
                    name = m[5].strip()
                    if name.endswith("ishe"):
                        name = name[:-1]  # "Iron Dervishes" (the trailing s was already taken).
                    tok = tokens.get(name) or tokens.get(name.rstrip("s")) or tokens.get(name + "s")
                    if tok is None and not m[2]:
                        return None
                    eff = {"do": "summon", "n": WORDS[m[1].lower()], "name": tok["name"] if tok else name,
                           "p": int(m[2]) if m[2] else tok["attack"], "t": int(m[3]) if m[3] else tok["health"],
                           "provoke": bool(m[6]) or bool(tok and "Provoke" in tok.get("keywords", [])),
                           "ranged": bool(m[4]), "sprite": tok["sprite"] if tok else "",
                           "where": {"on this space": "here", "in a random nearby space": "near", "nearby": "near",
                                     "on random spaces": "random", "near your General": "near_wiz"}[m[7]]}
            if eff is None:
                return None
            effects[key].append(eff)
    if not effects["og"] and not effects["dw"]:
        return None
    return kws, effects


# --- Spells ------------------------------------------------------------------------------------------
# Spells aim from the caster: one "minion" / "enemy" is the closest one; the "anything" / "ANY minion"
# targets go for the enemy (the player picks the spell to hurt or help, the game picks the target).
SPELL_RULES = [
    (r"Deal (\d+) damage to (?:an enemy minion|a minion|ANY minion) AND the enemy General", lambda m: [
        {"do": "dmg", "who": "near_enemy", "n": int(m[1])}, {"do": "dmg", "who": "enemy_wiz", "n": int(m[1])}]),
    (r"Deal (\d+) damage to a minion AND your General", lambda m: [
        {"do": "dmg", "who": "near_enemy", "n": int(m[1])}, {"do": "dmg", "who": "own_wiz", "n": int(m[1])}]),
    (r"Deal (\d+) damage to (?:an enemy minion|a minion|ANY minion)", lambda m: [{"do": "dmg", "who": "near_enemy", "n": int(m[1])}]),
    (r"Deal (\d+) damage to (?:an enemy|anything)", lambda m: [{"do": "dmg", "who": "enemy", "n": int(m[1])}]),
    (r"Deal (\d+) damage to (?:the )?enemy General", lambda m: [{"do": "dmg", "who": "enemy_wiz", "n": int(m[1])}]),
    (r"Deal (\d+) damage to (?:both|BOTH) Generals", lambda m: [{"do": "dmg", "who": "both_wiz", "n": int(m[1])}]),
    (r"Deal (\d+) damage to everything", lambda m: [{"do": "dmg", "who": "all", "n": int(m[1])}]),
    (r"Deal (\d+) damage to all enemy minions", lambda m: [{"do": "dmg", "who": "all_enemies", "n": int(m[1])}]),
    (r"Deal (\d+) damage to all enemies", lambda m: [{"do": "dmg", "who": "all_enemies_wiz", "n": int(m[1])}]),
    (r"Deal (\d+) damage to the enemy General and all enemy minions around them", lambda m: [
        {"do": "dmg", "who": "enemy_wiz", "n": int(m[1])}, {"do": "dmg", "who": "around_enemy_wiz", "n": int(m[1])}]),
    (r"Deal (\d+) damage to ALL non-Egg minions and Generals", lambda m: [{"do": "dmg", "who": "all", "n": int(m[1])}]),
    (r"Deal (\d+) damage to a minion and Stun it", lambda m: [
        {"do": "dmg", "who": "near_enemy", "n": int(m[1])}, {"do": "stun", "who": "near_enemy"}]),
    (r"Restore (\d+) Health to (?:your General|anything)", lambda m: [{"do": "heal", "who": "own_wiz", "n": int(m[1])}]),
    (r"Fully heal all friendly minions", lambda m: [{"do": "fullheal", "who": "all_friends"}]),
    (r"Destroy (?:an enemy minion nearby your General|ANY minion|a minion)", lambda m: [{"do": "destroy", "who": "near_enemy"}]),
    (r"Destroy a damaged minion", lambda m: [{"do": "destroy", "who": "near_enemy", "damaged": True}]),
    (r"Destroy ALL minions with (\d+) or less Attack", lambda m: [{"do": "destroy", "who": "all_minions", "max_p": int(m[1])}]),
    (r"Destroy ALL non-Structure minions", lambda m: [{"do": "destroy", "who": "all_minions"}]),
    (r"Take control of an enemy minion nearby your General", lambda m: [{"do": "steal", "who": "near_enemy"}]),
    (r"Stun an enemy(?: minion)?", lambda m: [{"do": "stun", "who": "near_enemy"}]),
    (r"Give a friendly minion \+(\d+)/\+(\d+)", lambda m: [{"do": "buff", "who": "near_friend", "p": int(m[1]), "t": int(m[2])}]),
    (r"Give a friendly minion \+(\d+) Health", lambda m: [{"do": "buff", "who": "near_friend", "p": 0, "t": int(m[1])}]),
    (r"Give a friendly minion \+(\d+) Attack", lambda m: [{"do": "buff", "who": "near_friend", "p": int(m[1]), "t": 0}]),
    (r"Give a friendly minion \+(\d+)/\+(\d+) and Provoke", lambda m: [
        {"do": "buff", "who": "near_friend", "p": int(m[1]), "t": int(m[2])}, {"do": "grant", "who": "near_friend", "kw": "Provoke"}]),
    (r"Give a friendly minion \+(\d+) Health and Flying", lambda m: [
        {"do": "buff", "who": "near_friend", "p": 0, "t": int(m[1])}, {"do": "grant", "who": "near_friend", "kw": "Flying"}]),
    (r"Give a friendly minion Forcefield", lambda m: [{"do": "grant", "who": "near_friend", "kw": "Forcefield"}]),
    (r"Give all friendly minions \+(\d+)/\+(\d+)", lambda m: [{"do": "buff", "who": "all_friends", "p": int(m[1]), "t": int(m[2])}]),
    (r"Give all friendly minions \+(\d+) Health", lambda m: [{"do": "buff", "who": "all_friends", "p": 0, "t": int(m[1])}]),
    (r"Give all friendly minions \+(\d+) Attack this turn", lambda m: [{"do": "tpow", "who": "all_friends", "n": int(m[1])}]),
    (r"Give all friendly minions Flying this turn", lambda m: [{"do": "grant", "who": "all_friends", "kw": "Flying", "until_respawn": True}]),
    (r"Give a (?:minion or General|friendly minion AND your General) \+(\d+) Attack this turn", lambda m: [
        {"do": "tpow", "who": "near_friend", "n": int(m[1])}]),
    (r"Give ANY minion \+(\d+) Attack, but -(\d+) Health", lambda m: [{"do": "buff", "who": "near_friend", "p": int(m[1]), "t": -int(m[2])}]),
    (r"Give all enemy minions -(\d+) Attack until your next turn", lambda m: [{"do": "tpow", "who": "all_enemies", "n": -int(m[1])}]),
    (r"Give a minion \+(\d+) Attack", lambda m: [{"do": "buff", "who": "near_friend", "p": int(m[1]), "t": 0}]),
]
SPELL_SUMMON = re.compile(r"Summon (a|an|one|two|three|four|five|six) (?:(\d+)/(\d+) )?([A-Z][\w' -]*?)(?:s| minion)?"
                          r"(?: with (Provoke|Rush))? (nearby your General|nearby each other|nearby)$")


def parse_spell(text, tokens, units):
    """A spell's effects, or None if any sentence is something the game can't do yet. `units`: the
    playable Duelyst units by name (a spell may summon one of those)."""
    text = re.sub(r"\s+", " ", text).strip()
    out = []
    for sentence in [s.strip() for s in re.split(r"\.(?:\s|$)", text) if s.strip()]:
        effs = None
        for pat, make in SPELL_RULES:
            m = re.fullmatch(pat + r"\.?", sentence)
            if m:
                effs = make(m)
                break
        if effs is None:
            m = SPELL_SUMMON.fullmatch(sentence.rstrip("."))
            if m:
                name = m[4].strip()
                if name.endswith("ishe"):
                    name = name[:-1]
                src = units.get(name) or tokens.get(name) or tokens.get(name.rstrip("s"))
                if src is None and not m[2]:
                    return None
                effs = [{"do": "summon", "n": WORDS[m[1].lower()], "name": src["name"] if src else name,
                         "p": int(m[2]) if m[2] else src["attack"], "t": int(m[3]) if m[3] else src["health"],
                         "provoke": m[5] == "Provoke", "rush": m[5] == "Rush", "ranged": False,
                         "sprite": src["sprite"] if src else "", "unit": bool(name in units), "where": "near_wiz"}]
        if effs is None:
            return None
        out.extend(effs)
    return out or None


# The pack's fx animation for a spell: one named after it (fx_f1_truestrike...), else a hand-picked
# one, else one that fits what it does.
SPELL_FX = {
    "Tempest": "fx_chainlightning", "Draining Wave": "fx_f1_martyrdom", "Prism Barrier": "fx_distortion_hex_shield",
    "Sundrop Elixir": "fx_f1_sunbloom", "Beam Shock": "fx_beamtesla", "Ethereal Blades": "fx_f2_killingedge",
    "Cobra Strike": "fx_f2_twinstrike", "Ghost Lightning": "fx_electrical", "Mass Flight": "fx_tornadoswirl",
    "Punish": "fx_f1_decimate", "Astral Phasing": "fx_teleportpurpleorb", "Breath Of The Unborn": "fx_f4_shadownova",
    "Wraithling Swarm": "fx_f4_nethersummoning", "Horrific Visage": "fx_f4_curseofagony",
    "Greater Fortitude": "fx_f5_amplification", "Plasma Storm": "fx_plasma", "Frostburn": "fx_f6_chromaticcold",
    "Spiral Technique": "fx_f2_spiraltechnique02", "Circle of Life": "fx_f1_circlelife",
    "Lasting Judgement": "fx_f1_lasting_judgment", "Circle of Desiccation": "f3_fx_circleofdessication",
    "Kinetic Equilibrium": "fx_f5_kinectequilibrium", "Valknu's Seal": "fx_f5_bbs_egg", "Chrysalis Burst": "fx_f5_bbs_egg",
    "Egg Morph": "fx_f5_flashreincarnation", "Pupabomb": "fx_explosionorangesmoke", "Saurian Finality": "fx_f5_evolutionaryapex",
    "Metamorphosis": "fx_f5_mindsteal", "Homeostatic Rebuke": "fx_f5_boundedlife", "Thumping Wave": "fx_collision",
    "Lava Lance": "fx_fireimpact", "Effulgent Infusion": "fx_buff", "Vaath's Brutality": "fx_f6_bbs_stun",
    "Natural Selection": "fx_f5_naturalselection", "Tremor": "fx_f5_tremor", "Amplification": "fx_f5_amplification",
}
BY_EFFECT = {"dmg": "fx_impactred", "heal": "fx_heal", "fullheal": "fx_heal", "buff": "fx_buff", "tpow": "fx_attackplus",
             "destroy": "fx_disintegrate", "stun": "fx_f6_bbs_stun", "steal": "fx_f3_dominatewill",
             "grant": "fx_buff", "summon": "fx_f4_nethersummoning"}


def spell_fx(name, effects, fx_names):
    if name in SPELL_FX and SPELL_FX[name] in fx_names:
        return SPELL_FX[name]
    flat = re.sub(r"[^a-z0-9]", "", name.lower())
    for f in sorted(fx_names):
        if flat and re.sub(r"[^a-z0-9]", "", f.split("_", 2)[-1] if f.startswith("fx_f") else f).endswith(flat):
            return f
    for f in sorted(fx_names):
        if flat and flat in f.replace("_", ""):
            return f
    return BY_EFFECT.get(effects[0]["do"], "fx_impact")


# --- Artifacts ---------------------------------------------------------------------------------------
# The ones the game can do, by name: fields for Data's artifact cards (Sim reads them with
# ench_field). atk: +N punch damage; armor: N less from every hit; kill_heal: a kill by your punch
# heals N; no_die: your life can't go below 1; stun_hit / hex_hit: an enemy creature your punch hits
# is stunned / drops to 1 attack until it respawns; aura_atk: your creatures near you get +N attack;
# grow_all: your creatures grow +N/+N on every respawn; on_hit / on_spell: effects when your punch
# deals damage / when you cast a sorcery. Every artifact has 3 durability and loses 1 each time your
# wizard takes damage.
ARTIFACTS = {
    "Sunstone Bracers": {"atk": 1},
    "Staff Of Y'Kir": {"atk": 2},
    "Snowpiercer": {"atk": 3},
    "Adamantite Claws": {"atk": 4},
    "Arclyte Regalia": {"atk": 2, "armor": 2},
    "Spectral Blade": {"atk": 2, "kill_heal": 2},
    "Hexblade": {"atk": 3, "hex_hit": 1},
    "Winterblade": {"atk": 2, "stun_hit": 1},
    "Eternal Heart": {"no_die": 1},
    "Skywind Glaives": {"aura_atk": 2},
    "Godhammer": {"grow_all": 1},
    "Horn of the Forsaken": {"on_hit": [{"do": "summon", "n": 1, "name": "Wraithling", "where": "near_wiz"}]},
    "Bloodrage Mask": {"on_spell": [{"do": "dmg", "who": "enemy_wiz", "n": 1}]},
}


def artifact(card, tokens):
    """The game fields for an artifact card, or None if it can't do it yet."""
    a = ARTIFACTS.get(card["name"])
    if a is None:
        return None
    out = {}
    for k, v in a.items():
        if k in ("on_hit", "on_spell"):
            effs = []
            for e in v:
                e = dict(e)
                if e["do"] == "summon":
                    tok = tokens.get(e["name"])
                    if tok is None:
                        return None
                    e.update({"p": tok["attack"], "t": tok["health"], "sprite": tok["sprite"], "provoke": False,
                              "rush": False, "ranged": False})
                effs.append(e)
            out[k] = effs
        else:
            out[k] = v
    return out


# --- Bloodbound spells and triggered units (hand-translated) -----------------------------------------
# Every general's Bloodbound (signature) spell, by its card id: (text here, effects). They're
# sorceries on the enchantment page, one per book, for their own faction's generals only, with a
# shared cooldown (Data.BLOODBOUND_COOLDOWN).
# "This turn" for a general is Data.WIZ_TURN frames. Left out: Petal Flurry (action bar), Seeking Eye
# (drawing).
BLOODBOUND = {
    "Roar": ("Your creature closest to you gets +2 attack for good.", [{"do": "buff", "who": "near_friend", "p": 2, "t": 0}]),
    "Afterglow": ("Heal 3 damage from your creature closest to you.", [{"do": "mend", "who": "near_friend", "n": 3}]),
    "KingsGuardBBS": ("Summon a 1/2 Crestfallen with Provoke by you.", [{"do": "summon", "n": 1, "name": "Crestfallen", "provoke": True, "where": "near_wiz"}]),
    "Blink": ("Your creature closest to you jumps to your side.", [{"do": "blink", "who": "near_friend"}]),
    "ArcaneHeart": ("Summon a Heartseeker (1/1 Ranged) by you.", [{"do": "summon", "n": 1, "name": "Heartseeker", "where": "near_wiz"}]),
    "WindShroud": ("Summon a 2/2 Iron Dervish by you.", [{"do": "summon", "n": 1, "name": "Iron Dervish", "where": "near_wiz"}]),
    "PsionicStrike": ("For 8 s your punches deal double damage to creatures.", [{"do": "wiz_timer", "key": "psionic"}]),
    "DebuffBBS": ("The closest enemy creature gets -2 attack until it respawns.", [{"do": "tpow", "who": "near_enemy", "n": -2}]),
    "Shadowspawn": ("Summon two 1/1 Wraithlings by you.", [{"do": "summon", "n": 2, "name": "Wraithling", "where": "near_wiz"}]),
    "AbyssalScar": ("1 damage to the closest enemy creature.", [{"do": "dmg", "who": "near_enemy", "n": 1}]),
    "SacrificeBBS": ("Destroy your creature closest to you to summon a 4/4 Husk by you. You take 2 damage.",
                     [{"do": "destroy", "who": "near_friend"}, {"do": "summon", "n": 1, "name": "Husk", "where": "near_wiz"},
                      {"do": "dmg", "who": "own_wiz", "n": 2}]),
    "Overload": ("Your next punch that lands deals +1 damage.", [{"do": "punch_once", "n": 1}]),  # The user's nerf.
    "EggBBS": ("A Ripper Egg by you (it hatches into a 3/1 Ripper with Rebirth and Celerity).", [{"do": "egg", "of": "Ripper", "where": "near_wiz"}]),
    "Warbird": ("2 damage to the enemy general and every enemy creature near them.",
                [{"do": "dmg", "who": "enemy_wiz", "n": 2}, {"do": "dmg", "who": "around_enemy_wiz", "n": 2}]),
    "KineticSurge": ("For 8 s your creatures come into play with +1/+1.", [{"do": "wiz_timer", "key": "kinetic"}]),
    "StunBBS": ("Stun the closest enemy creature.", [{"do": "stun", "who": "near_enemy"}]),
}
BLOODBOUND_FX = {"KingsGuardBBS": "fx_f1_bbs_kingsguard", "WindShroud": "fx_f3_bbs_ironshroud",
                 "PsionicStrike": "fx_f3_bbs_psyonicstrike", "SacrificeBBS": "fx_f4_bbs_husk", "EggBBS": "fx_f5_bbs_egg",
                 "KineticSurge": "fx_f6_bbs_kinectsurge", "StunBBS": "fx_f6_bbs_stun", "DebuffBBS": "fx_f4_curseofagony",
                 "Roar": "fx_f1_bbs_roar", "Afterglow": "fx_f1_bbs_afterglow", "Blink": "fx_f2_bbs_blink",
                 "ArcaneHeart": "fx_f2_bbs_arcaneheart", "Shadowspawn": "fx_f4_bbs_shadowspawn",
                 "AbyssalScar": "fx_f4_bbs_abyssalscar", "Overload": "fx_f5_bbs_overload", "Warbird": "fx_f6_bbs_warbird"}

# Units with triggers the regex rules don't cover. Triggers: "start" (start of your turn: when it
# respawns), "end" (end of your turn: when it vanishes after a fight), "surge" (Blood Surge: after
# you cast a Bloodbound spell), "bond" (summoned while you have another creature of its tribe),
# "on_spell" (whenever you cast a sorcery), "og" (Opening Gambit). Flags: rancour, moloki, dread,
# rizen (see Sim). "self" targets the unit itself; "random": true picks at random.
UNITS = {
    "Rancour": {"rancour": 1},
    "Catalyst Quillbeast": {"on_spell": [{"do": "dmg", "who": "all_minions", "n": 1}]},
    "Hamon Bladeseeker": {"start": [{"do": "dmg", "who": "own_wiz", "n": 2}]},
    "Unstable Leviathan": {"start": [{"do": "dmg", "who": "random_any", "n": 4, "random": True}]},
    "Silithar Elder": {"kw": ["Rebirth"], "end": [{"do": "egg", "of": "self", "where": "near"}]},
    "Spirit Harvester": {"end": [{"do": "dmg", "who": "all_minions", "n": 1}]},
    "Dark Nemesis": {"start": [{"do": "dmg", "who": "enemy_wiz", "n": 4}, {"do": "buff", "who": "self", "p": 4, "t": 0}]},
    "Pandora": {"end": [{"do": "summon", "n": 1, "name": "Spirit Wolf", "p": 3, "t": 3, "trait": True, "where": "near"}]},
    "Lux Ignis": {"kw": ["Ranged"], "end": [{"do": "mend", "who": "near_friends", "n": 2}]},
    "Moebius": {"start": [{"do": "swap", "who": "self"}]},
    "Radiant Dragoon": {"end": [{"do": "buff", "who": "near_friend", "p": 0, "t": 1}]},
    "Wasteland Wraith": {"start": [{"do": "destroy", "who": "all_enemies"}, {"do": "destroy", "who": "self"}]},
    "Moloki Huntress": {"grow": 2, "here": "Grow: +2/+2 (each time it respawns)."},  # The user's simpler version.
    "Scintilla": {"surge": [{"do": "heal", "who": "own_wiz", "n": 3}]},
    "Whiplash": {"surge": [{"do": "dmg", "who": "enemy_wiz", "n": 2}]},
    "Furiosa": {"surge": [{"do": "buff", "who": "all_friends", "p": 1, "t": 1, "name_is": "Wraithling"}]},
    "Drogon": {"surge": [{"do": "wiz_timer", "key": "double"}]},
    "Thraex": {"surge": [{"do": "buff", "who": "all_friends", "p": 1, "t": 0}, {"do": "buff", "who": "self", "p": 1, "t": 0}]},
    "Meltdown": {"surge": [{"do": "dmg", "who": "enemy", "n": 6, "random": True}]},
    "Prominence": {"surge": [{"do": "summon", "n": 1, "name": "Silverguard Knight", "where": "near_wiz"}]},
    "Gust": {"surge": [{"do": "summon", "n": 2, "name": "Wind Dervish", "where": "near"}]},
    "Moonrider": {"surge": [{"do": "summon", "n": 1, "name": "Fiend", "where": "near"}]},
    "Armada": {"surge": [{"do": "dmg", "who": "enemy", "n": 5}]},
    "Hydrogarm": {"surge": [{"do": "dmg", "who": "row_enemies", "n": 1}, {"do": "stun", "who": "row_enemies"}]},
    "Redsteel Minos": {"surge": [{"do": "buff", "who": "self", "p": 2, "t": 2}]},
    "Warblade": {"bond": [{"do": "buff", "who": "all_friends", "p": 1, "t": 1}]},
    "Ragebinder": {"kw": ["Rebirth"], "bond": [{"do": "heal", "who": "own_wiz", "n": 3}]},
    "Kindred Hunter": {"bond": [{"do": "summon", "n": 1, "name": "Night Howler", "where": "near"}]},
    "Rizen": {"rizen": 1},
    # The user's versions: Kujata: your creatures cost 1 less and take 1 damage when you cast them;
    # Visionar: +1/+1 for good whenever either player casts a sorcery or enchantment.
    "Kujata": {"kujata": 1},
    "Visionar": {"visionar": 1},
    # Vindicator: +2/+2 for good whenever the opponent casts anything.
    "Vindicator": {"vindicator": 2},
    # Mandrake: costs 1 less for each creature anyone has cast since you last cast it (12 again after).
    "Mandrake": {"mandrake": 1},
    "Wild Inceptor": {"og": [{"do": "hatch"}]},
    "Progenitor": {"og": [{"do": "egg_all"}]},
    "Dreadnought": {"kw": ["Rebirth"], "dread": 2},
    "Erratic Raptyr": {"kw": ["Rebirth"], "end": [{"do": "egg_self"}]},
}


def fill_summons(effs, tokens, units):
    """Summon effects get the summoned creature's stats and sprite; False if one is unknown."""
    out = []
    for e in effs:
        e = dict(e)
        if e["do"] == "summon":
            src = units.get(e["name"]) or tokens.get(e["name"])
            if src is None and "p" not in e:
                return False
            kws = [k for k in KEYWORDS if src and k in (src.get("text", "") + " " + " ".join(src.get("keywords", [])))]
            e.setdefault("p", src["attack"] if src else 0)
            e.setdefault("t", src["health"] if src else 1)
            e.update({"sprite": src["sprite"] if src else "", "kws": kws,
                      "provoke": e.get("provoke", False) or "Provoke" in kws, "rush": "Rush" in kws,
                      "ranged": "Ranged" in kws})
        if e["do"] == "egg" and e["of"] != "self":
            src = units.get(e["of"]) or tokens.get(e["of"])
            if src is None:
                return False
            kws = [k for k in KEYWORDS if k in (src.get("text", "") + " " + " ".join(src.get("keywords", [])))]
            e.update({"p": src["attack"], "t": src["health"], "sprite": src["sprite"], "kws": kws, "name": src["name"],
                      "provoke": "Provoke" in kws, "rush": "Rush" in kws, "ranged": "Ranged" in kws})
        out.append(e)
    return out


# Spells written by hand (the user's go-ahead, 2026-11-14): name -> (how it plays here, effects).
# "Area" effects centre on the enemy creature closest to the caster (Sim._area_centre).
SPELLS = {
    "Lava Lance": ("2 damage to the closest enemy creature, 4 if you have an Egg.",
                   [{"do": "dmg", "who": "near_enemy", "n": 2, "egg_n": 4}]),
    "Amplification": ("Your closest damaged creature gets +2/+4 for good.",
                      [{"do": "buff", "who": "near_friend", "p": 2, "t": 4, "damaged": True}]),
    "Natural Selection": ("Destroy the creature with the lowest attack (either side; the closest if tied).",
                          [{"do": "destroy", "who": "lowest_any"}]),
    "Vaath's Brutality": ("Stun the closest enemy creature. Your next punch that lands deals +1.",
                          [{"do": "stun", "who": "near_enemy"}, {"do": "punch_once", "n": 1}]),
    "Tremor": ("Stun the closest enemy creature and the enemy creatures near it.", [{"do": "stun", "who": "enemy_area"}]),
    "Kinetic Equilibrium": ("2 damage to every creature near the closest enemy creature; your creatures there get +2 attack for good.",
                            [{"do": "dmg", "who": "area_all", "n": 2}, {"do": "buff", "who": "area_friends", "p": 2, "t": 0}]),
    "Effulgent Infusion": ("Your closest creature gets attack equal to your punch damage, for good.",
                           [{"do": "buff", "who": "near_friend", "p_punch": True, "t": 0}]),
    "Egg Morph": ("The closest enemy creature turns into an Egg (it hatches back in 12 s); with no enemy creature, your closest Egg hatches now.",
                  [{"do": "egg_morph"}]),
    "Pupabomb": ("Destroy your closest Egg: 4 damage to every enemy near it.", [{"do": "pupabomb", "n": 4}]),
    "Fractal Replication": ("Two copies of your closest creature appear next to it.", [{"do": "copy_friend", "n": 2}]),
    "Chrysalis Burst": ("Four Eggs of random Magmar creatures appear on your half.", [{"do": "egg_random", "n": 4}]),
    "Saurian Finality": ("Stun the enemy general. Your next punch that lands deals +3. Both generals lose 3 mana. You heal 10.",
                         [{"do": "stun_wiz"}, {"do": "punch_once", "n": 3}, {"do": "mana_loss", "n": 3},
                          {"do": "heal", "who": "own_wiz", "n": 10}]),
    "Metamorphosis": ("Every enemy creature is a 1/1 until it respawns.", [{"do": "morph", "who": "all_enemies"}]),
    "Homeostatic Rebuke": ("Every creature deals damage to itself equal to its attack.", [{"do": "self_hit", "who": "all_minions"}]),
    "Thumping Wave": ("Your closest creature gets +5 attack; when it next respawns it's a 3/3 Kin instead.",
                      [{"do": "thump", "who": "near_friend", "n": 5, "name": "Kin", "p": 3, "t": 3, "sprite": "neutral_kin"}]),
    "Flash Reincarnation": ("For 5 s, the next creature you cast costs 2 less and comes in with 2 damage. Stacks (cast it again: 4 less, 4 damage...).",
                            [{"do": "next", "key": "flash"}]),
    "Valknu's Seal": ("An Egg by you that hatches into a copy of your general with half its stats (at least 1): attack = half your punch damage, health = half your life, as they are when it hatches.",
                      [{"do": "egg_general", "where": "near_wiz"}]),
}


# --- Vanar (2026-11-14) ------------------------------------------------------------------------------
# Infiltrate = while it's on the enemy's half of the court (or its owner has Denadoro). Walls are
# tokens that don't move (defenders). "transform" turns its target into the named creature for good;
# "then" runs more effects from the transformed creature.
WALL = {"wall": True}
SPELLS.update({
    "Polarity": ("Your closest creature switches its attack and health.", [{"do": "swap", "who": "near_friend"}]),
    "Concealing Shroud": ("You take no damage for 8 s.", [{"do": "shield_wiz"}]),
    "Gravity Well": ("Four 0/1 Walls with Provoke by you (walls don't move).",
                     [{"do": "summon", "n": 4, "name": "Gravity Well", "where": "near_wiz", **WALL}]),
    "Bonechill Barrier": ("Three 0/2 Vespyr Walls by you; whatever fights one is stunned.",
                          [{"do": "summon", "n": 3, "name": "Bonechill Barrier", "where": "near_wiz", **WALL,
                            "token_fight": [{"do": "stun", "who": "fight_foe"}]}]),
    "Frostfire": ("Your closest creature gets +3 attack for good (+3/+3 if it's a Vespyr).",
                  [{"do": "buff", "who": "near_friend", "p": 3, "t": 0, "tribe_t": ["Vespyr", 3]}]),
    "Boundless Courage": ("Your closest creature gets +2 attack for good and takes no damage until it respawns.",
                          [{"do": "buff", "who": "near_friend", "p": 2, "t": 0}, {"do": "invuln", "who": "near_friend"}]),
    "Mark of Solitude": ("Your closest creature becomes a 5/5 (its buffs and damage gone).", [{"do": "set_stats", "who": "near_friend", "p": 5, "t": 5}]),
    "Aspect of the Ravager": ("The closest enemy creature becomes a 3/3 Fox Ravager with no abilities, for good.",
                              [{"do": "transform", "who": "near_enemy", "name": "Fox Ravager"}]),
    "Aspect of the Bear": ("The closest enemy creature becomes a 4/5 Ursaplomb, for good.",
                           [{"do": "transform", "who": "near_enemy", "name": "Ursaplomb"}]),
    "Aspect of the Wyrm": ("Your closest creature becomes a 4/4 flying Whyte Drake; your creatures near it gain flying.",
                           [{"do": "transform", "who": "near_friend", "name": "Whyte Drake",
                             "then": [{"do": "grant", "who": "near_friends", "kw": "Flying"}]}]),
    "Aspect of the Mountains": ("Your closest creature becomes a 5/5 Seismic Elemental; 5 damage to the enemy creatures near it.",
                                [{"do": "transform", "who": "near_friend", "name": "Seismic Elemental",
                                  "then": [{"do": "dmg", "who": "near_enemies", "n": 5}]}]),
    "Hailstone Prison": ("The closest enemy creature vanishes and re-forms at its portal (it loses its until-it-respawns buffs).",
                         [{"do": "bounce", "who": "near_enemy"}]),
    "Lightning Blitz": ("Your creatures get +1/+1 for good and jump to random spots on the enemy's half.",
                        [{"do": "buff", "who": "all_friends", "p": 1, "t": 1}, {"do": "blitz", "who": "all_friends"}]),
    "Mana Deathgrip": ("1 damage to the closest enemy creature; if it dies, you gain a mana crystal.",
                       [{"do": "deathgrip", "who": "near_enemy", "n": 1}]),
    "Shatter": ("Destroy the closest stunned enemy creature.", [{"do": "destroy", "who": "near_enemy", "stunned": True}]),
    "Blazing Spines": ("Two 3/3 Walls by you (they fight but don't move).",
                       [{"do": "summon", "n": 2, "name": "Blazing Spines", "where": "near_wiz", **WALL}]),
    "Glacial Fissure": ("8 damage to everything near the middle line of the court (creatures and generals).",
                        [{"do": "dmg", "who": "centre_all", "n": 8}]),
    "Avalanche": ("4 damage to everything on your half (your general too) and stun the creatures there.",
                  [{"do": "dmg", "who": "own_half_all", "n": 4}, {"do": "stun", "who": "own_half_all"}]),
    "Cryogenesis": ("4 damage to the closest enemy creature (no card draw here).", [{"do": "dmg", "who": "near_enemy", "n": 4}]),
    "Frigid Corona": ("Stun the closest enemy creature (no card draw here).", [{"do": "stun", "who": "near_enemy"}]),
    "Chromatic Cold": ("1 damage to the closest enemy creature and it loses its buffs and given keywords (dispel).",
                       [{"do": "dispel", "who": "near_enemy"}, {"do": "dmg", "who": "near_enemy", "n": 1}]),
    "Blinding Snowstorm": ("1 damage to every enemy (creatures and general).", [{"do": "dmg", "who": "all_enemies_wiz", "n": 1}]),
    "Wailing Overdrive": ("Your closest creature on the enemy's half gets +5/+5 for good.",
                          [{"do": "buff", "who": "near_friend", "p": 5, "t": 5, "infiltrated": True}]),
    "Wintertide": ("Three 2/2 Vespyr Winter Maerids by you.", [{"do": "summon", "n": 3, "name": "Winter Maerid", "where": "near_wiz"}]),
    "Enfeeble": ("Every creature is a 1/1 until it respawns.", [{"do": "morph", "who": "all_minions"}]),
    "Luminous Charge": ("Five 0/1 Walls by you; when one is destroyed it deals 2 damage to the enemies near it.",
                        [{"do": "summon", "n": 5, "name": "Luminous Charge", "where": "near_wiz", **WALL,
                          "token_dw": [{"do": "dmg", "who": "near_enemies_wiz", "n": 2}]}]),
    "Vespyrian Might": ("Your closest Vespyr gets +2/+2 for good for each Vespyr you have.",
                        [{"do": "buff", "who": "near_friend", "tribe": "Vespyr", "per_tribe": 2}]),
    "Auroraboros": ("Your creatures gain \"Dying Wish: come back where it died\" (once).",
                    [{"do": "gdw", "who": "all_friends", "effects": [{"do": "resummon", "where": "here"}]}]),
    "Flawless Reflection": ("Every other creature near your closest creature becomes a copy of it (same owners).",
                            [{"do": "reflect"}]),
    "Winter's Wake": ("Your Walls get +4/+4 for good and can move.", [{"do": "buff", "who": "all_friends", "p": 4, "t": 4, "walls": True},
                                                                    {"do": "wall_free", "who": "all_friends", "walls": True}]),
    "Crystalline Reinforcement": ("Your creatures' for-good attack and health buffs are doubled.", [{"do": "double_buffs", "who": "all_friends"}]),
})
UNITS.update({
    "Crystal Cloaker": {"infil_pow": 2},
    "Wolfraven": {"kw": ["Flying"], "infil_pow": 3},
    "Frosthorn Rhyno": {"infil_pow": 1, "infil_celerity": 1},
    "Denadoro": {"denadoro": 1},
    "Arctic Displacer": {},
    "Borean Bear": {"ally_tribe": "Vespyr", "ally": [{"do": "buff", "who": "self", "p": 1, "t": 0}]},
    "Glacial Elemental": {"ally_tribe": "Vespyr", "ally": [{"do": "dmg", "who": "near_enemy", "n": 2, "random": True}]},
    "Voice of the Wind": {"ally": [{"do": "summon", "n": 1, "name": "Winter Maerid", "where": "near"}]},
    "Iceblade Dryad": {"og": [{"do": "buff", "who": "near_friend", "p": 1, "t": 1, "tribe": "Vespyr"},
                              {"do": "grant", "who": "near_friend", "kw": "Flying", "tribe": "Vespyr"}]},
    "Huldra": {"og": [{"do": "grant", "who": "near_friend", "kw": "Celerity", "tribe": "Vespyr"}]},
    "Moonlit Basilysk": {"basilysk": 3},
    "Myriad": {"surge": [{"do": "summon", "n": 1, "name": "Blazing Spines", "where": "near", **WALL}]},
    "Frostiva": {"kw": ["Forcefield"], "on_fight": [{"do": "summon", "n": 1, "name": "Night Howler", "where": "near"}]},
    "Ancient Grove": {"kw": ["Provoke"], "og": [{"do": "gdw", "who": "all_friends",
                                                 "effects": [{"do": "summon", "n": 1, "name": "Treant", "where": "here"}]}]},
})
ARTIFACTS.update({
    "Iceshatter Gauntlet": {"shatter_hit": 1},
    "White Asp": {"atk": 3, "on_kill": [{"do": "summon", "n": 1, "name": "Blazing Spines", "where": "here", **WALL}]},
    "Animus Plate": {"atk": 2, "on_hit": [{"do": "buff", "who": "all_friends", "p": 2, "t": 2, "tribe": "Vespyr"}]},
    # The general's "turn" is Data.WIZ_TURN (8 s): Coldbiter goes off every 8 s.
    "Coldbiter": {"every_turn": [{"do": "dmg", "who": "near_enemies", "n": 2}]},
    "The Dredger": {"dredge": 1},
    "Twin Fang": {"twin": 2},
    "Morin-Khur": {"atk": 3, "on_hit": [{"do": "hatch_all"}]},
    "Rage Reactor": {"atk": 1, "on_kill": [{"do": "egg", "of": "Ripper", "where": "here"}]},
})


def _fill_one(e, tokens, units):
    e = dict(e)
    if e["do"] in ("star_fury", "transform_stolen") and "name" not in e:
        e["name"] = "Wind Dervish"
    if e["do"] == "unbirth":
        e["name"] = "Abomination"
    for key in ("then", "effects", "token_fight", "token_dw", "token_every"):
        if key in e:
            sub = fill_summons(e[key], tokens, units)
            if sub is False:
                return False
            e[key] = sub
    if e["do"] in ("summon", "transform", "thump", "star_fury", "transform_stolen", "unbirth") and "name" in e:
        src = units.get(e["name"]) or tokens.get(e["name"])
        if src is None and "p" not in e:
            return False
        text = (src.get("text", "") + " " + " ".join(src.get("keywords", []))) if src else ""
        kws = [k for k in KEYWORDS if k in text]
        e.setdefault("p", src["attack"] if src else 0)
        e.setdefault("t", src["health"] if src else 1)
        e.setdefault("sprite", src["sprite"] if src else "")
        e.update({"kws": kws, "provoke": e.get("provoke", False) or "Provoke" in kws, "rush": "Rush" in kws,
                  "ranged": "Ranged" in kws, "token_tribe": src.get("tribe", "") if src else ""})
    if e["do"] == "egg" and e.get("of", "self") != "self":
        src = units.get(e["of"]) or tokens.get(e["of"])
        if src is None:
            return False
        kws = [k for k in KEYWORDS if k in (src.get("text", "") + " " + " ".join(src.get("keywords", [])))]
        e.update({"p": src["attack"], "t": src["health"], "sprite": src["sprite"], "kws": kws, "name": src["name"],
                  "provoke": "Provoke" in kws, "rush": "Rush" in kws, "ranged": "Ranged" in kws, "token_tribe": src.get("tribe", "")})
    return e


def fill_summons(effs, tokens, units):
    """Created creatures (summons, transforms, eggs) get their stats, sprite, keywords and tribe; False
    if one is unknown."""
    out = []
    for e in effs:
        e = _fill_one(e, tokens, units)
        if e is False:
            return False
        out.append(e)
    return out


def artifact(card, tokens, units=None):
    """The game fields for an artifact card, or None if it can't do it yet."""
    a = ARTIFACTS.get(card["name"])
    if a is None:
        return None
    out = {}
    for k, v in a.items():
        if isinstance(v, list):
            effs = fill_summons(v, tokens, units or {})
            if effs is False:
                return None
            out[k] = effs
        else:
            out[k] = v
    return out


# --- Lyonar, Songhai, Vetruvian, Abyssian (2026-11-14; decisions to check with the user later) -----
# Zeal = while it's near its own general (Sim.zealous). Deathwatch = whenever any other creature
# dies ("deathwatch" effects). "Healed" = a Duelyst heal effect went off (Sim._healed: "on_heal").
# Obelysks are walls that summon a Wind Dervish every 8 s ("every_turn"); Wind Dervishes are
# Ephemeral (gone when they'd respawn). Hexproof = can't be picked by enemy spells.
KEYWORDS.append("Ephemeral")
OBELYSK = {"kw": ["Wall"], "every_turn": [{"do": "summon", "n": 1, "name": "Wind Dervish", "where": "near"}]}
UNITS.update({
    # Lyonar
    "Windblade Adept": {"zeal_pow": 1},
    "Silverguard Knight": {"kw": ["Provoke"], "zeal_pow": 2},
    "Second Sun": {"zeal_pow": 8},
    "Suntide Maiden": {"end": [{"do": "mend", "who": "self", "n": 99, "zeal": True}]},
    "Sol Pontiff": {"zeal_golems": 2},
    "Lightchaser": {"on_heal": [{"do": "buff", "who": "self", "p": 1, "t": 1}]},
    "Sunforge Lancer": {"on_heal": [{"do": "punch_once", "n": 1}]},
    "Sunriser": {"on_heal": [{"do": "dmg", "who": "near_enemies", "n": 2}]},
    "Excelsious": {"kw": ["Provoke", "Celerity"], "on_heal": [{"do": "buff", "who": "self", "p": 1, "t": 1}]},
    "Pureblade Enforcer": {"basilysk": 1},
    "Auroara": {"ally_max_p": 2, "ally": [{"do": "buff", "who": "self", "p": 2, "t": 0}]},
    "Surgeforger": {"ally_near": 1, "ally": [{"do": "buff", "who": "self", "p": 1, "t": 1}, {"do": "buff", "who": "summoned", "p": 1, "t": 1}]},
    "Decorated Enlistee": {"full_pow": 3},
    "Elyx Stormblade": {"kw": ["Provoke"], "elyx": 1},
    "Ironcliffe Guardian": {"kw": ["Provoke"]},
    "Sunstone Templar": {"on_fight": [{"do": "dispel", "who": "fight_foe"}]},
    # Songhai
    "Chakri Avatar": {"on_spell": [{"do": "buff", "who": "self", "p": 1, "t": 1}]},
    "Suzumebachi": {"on_spell": [{"do": "tpow", "who": "self", "n": 1}]},
    "Jade Monk": {"on_hurt": [{"do": "dmg", "who": "near_enemy", "n": 1, "random": True}]},
    "Battle Panddo": {"on_hurt": [{"do": "dmg", "who": "all_enemies_wiz", "n": 1}]},
    "Celestial Phantom": {"kw": ["Deathtouch"]},
    "Four Winds Magi": {"on_spell": [{"do": "dmg", "who": "enemy_wiz", "n": 1}, {"do": "heal", "who": "own_wiz", "n": 1}]},
    "Kindling": {"on_spell": [{"do": "buff", "who": "all_friends", "p": 1, "t": 0, "tribe": "Arcanyst"}, {"do": "buff", "who": "self", "p": 1, "t": 0}]},
    "Scarlet Viper": {"kw": ["Flying"]},
    "Second-sword Sarugi": {"sarugi": 2},
    "Keshrai Fanblade": {"og": [{"do": "foe_timer", "key": "tax"}]},
    "Ki Beholder": {"kw": ["Ranged"], "og": [{"do": "stun", "who": "near_enemy"}]},
    "Gore Horn": {"on_fight": [{"do": "buff", "who": "self", "p": 1, "t": 1}]},
    "Eternity Painter": {"end": [{"do": "transform", "who": "near_enemies", "name": "Panddo"}]},
    # Vetruvian
    "Ethereal Obelysk": dict(OBELYSK),
    "Windstorm Obelysk": dict(OBELYSK, dervish_t=1),
    "Fireblaze Obelysk": dict(OBELYSK, dervish_p=1),
    "Lavastorm Obelysk": {"kw": ["Wall"], "every_turn": [{"do": "summon", "n": 1, "name": "Wind Dervish", "where": "near"},
                                                          {"do": "dmg", "who": "row_enemies", "n": 6}]},
    "Trygon Obelysk": {"kw": ["Wall"], "every_turn": [{"do": "summon", "n": 3, "name": "Wind Dervish", "where": "near"}]},
    "Dunecaster": {"og": [{"do": "buff", "who": "near_friend", "p": 2, "t": 2, "tribe": "Dervish", "keep": True}]},
    "Sand Howler": {"kw": ["Hexproof"]},
    "Imperial Mechanyst": {"og": [{"do": "repair"}]},
    "Mirage Master": {"og": [{"do": "mirror"}]},
    "Falcius": {"og": [{"do": "wiz_timer", "key": "falcius"}, {"do": "shield_wiz"}]},
    "Allomancer": {"dw": [{"do": "summon_random", "pool": "Obelysk", "where": "here"}]},
    "Wind Striker": {"kw": ["Flying"], "og": [{"do": "equip", "name": "Staff Of Y'Kir"}]},
    "Nimbus": {"on_hurt": [{"do": "summon", "n": 1, "name": "Soulburn Obelysk", "where": "near", "wall": True}]},
    "Grapnel Paradigm": {"og": [{"do": "steal", "who": "row_enemies", "max_p": 2}]},
    "Rae": {"dw": [{"do": "dispel", "who": "near_enemy"}]},
    "Wind Shrike": {"kw": ["Flying"]},
    "Oserix": {"kw": ["Flying"], "dw": [{"do": "equip_random", "n": 2}]},
    # Abyssian
    "Shadow Watcher": {"deathwatch": [{"do": "buff", "who": "self", "p": 1, "t": 1}]},
    "Bloodtide Priestess": {"deathwatch": [{"do": "summon", "n": 1, "name": "Wraithling", "where": "near"}]},
    "Shadowdancer": {"deathwatch": [{"do": "dmg", "who": "enemy_wiz", "n": 1}, {"do": "heal", "who": "own_wiz", "n": 1}]},
    "Black Solus": {"on_wraithling": 2},
    "Horror Burster": {"dw": [{"do": "transform", "who": "near_friend", "name": "Horror", "random": True}]},
    "Blood Baronette": {"og": [{"do": "double_stats", "who": "near_friend", "name_is": "Wraithling"}]},
    "Desolator": {"og": [{"do": "drain", "n": 2}]},
    "Nightshroud": {"bond": [{"do": "drain_per_tribe", "tribe": "Arcanyst"}]},
    "Spectral Revenant": {"kw": ["Rush"], "on_fight": [{"do": "dmg", "who": "enemy_wiz", "n": 4}]},
    "Death Knell": {"og": [{"do": "raise_tribe", "tribe": "Arcanyst"}]},
    "Arcane Devourer": {"og": [{"do": "next", "key": "devourer"}]},
})
SPELLS.update({
    # Lyonar
    "Steadfast Formation": ("Your creatures near you gain Provoke.", [{"do": "grant", "who": "near_friends", "kw": "Provoke"}]),
    "Magnetize": ("The closest enemy creature is pulled to just in front of you.", [{"do": "pull", "who": "near_enemy"}]),
    "Sanctify": ("Your closest creature gets +1/+1 for good (no Hallowed Ground here).", [{"do": "buff", "who": "near_friend", "p": 1, "t": 1}]),
    "Fighting Spirit": ("Your creatures get +1 health for good (no Battle Pet here).", [{"do": "buff", "who": "all_friends", "p": 0, "t": 1}]),
    "Sun Bloom": ("Dispel the closest enemy creature and the enemy creatures near it.", [{"do": "dispel", "who": "enemy_area"}]),
    "Channeled Breath": ("Heal 2 for each creature you have.", [{"do": "heal_per_friend", "n": 2}]),
    "Lucent Beam": ("2 damage to the closest enemy, 4 if anything was healed in the last 8 s.", [{"do": "dmg", "who": "enemy", "n": 2, "heal_n": 4}]),
    "Dauntless Advance": ("You and your creatures near you take no damage for 8 s (until they respawn).",
                          [{"do": "shield_wiz"}, {"do": "invuln", "who": "near_friends"}]),
    "Martyrdom": ("Destroy the closest enemy creature; its general heals what health it had left.", [{"do": "martyr", "who": "near_enemy"}]),
    "Divine Bond": ("Your closest creature gets attack equal to its health, for good.", [{"do": "buff", "who": "near_friend", "p_tough": True, "t": 0}]),
    "Empyreal Congregation": ("Your creatures near you get +2/+2 for good.", [{"do": "buff", "who": "near_friends", "p": 2, "t": 2}]),
    "Sky Burial": ("Destroy the closest enemy creature that isn't near either general.", [{"do": "destroy", "who": "near_enemy", "far": True}]),
    "Decimate": ("Destroy every creature that isn't near either general.", [{"do": "destroy", "who": "all_minions", "far": True}]),
    "Afterblaze": ("Your closest creature gets +2/+4 for good (no card draw here).", [{"do": "buff", "who": "near_friend", "p": 2, "t": 4}]),
    "Life Coil": ("Your closest creature's health is doubled, for good.", [{"do": "double_health", "who": "near_friend"}]),
    "Holy Immolation": ("Heal 4 damage from your closest creature and deal 4 to the enemies near it.",
                        [{"do": "mend", "who": "near_friend", "n": 4, "then": [{"do": "dmg", "who": "near_enemies_wiz", "n": 4}]}]),
    "Ironcliffe Heart": ("Your closest creature becomes a 3/10 Ironcliffe Guardian with Provoke.", [{"do": "transform", "who": "near_friend", "name": "Ironcliffe Guardian"}]),
    "Sunstrike": ("3 damage to the enemies level with you; heal 3 to you and your creatures level with you.",
                  [{"do": "dmg", "who": "row_enemies", "n": 3}, {"do": "mend", "who": "row_friends", "n": 3}, {"do": "heal", "who": "own_wiz", "n": 3}]),
    "Invincible": ("Your closest undamaged creature gets +4/+4 for good.", [{"do": "buff", "who": "near_friend", "p": 4, "t": 4, "full_health": True}]),
    "Aperion's Claim": ("Destroy every creature near the closest enemy creature (it too).", [{"do": "destroy", "who": "area_all"}]),
    "Call to Arms": ("For the rest of the duel, creatures you cast get +3/+3.", [{"do": "wiz_flag", "key": "call_to_arms"}]),
    "Sky Phalanx": ("Three Silverguard Knights by you.", [{"do": "summon", "n": 3, "name": "Silverguard Knight", "where": "near_wiz"}]),
    # Songhai
    "Gotatsu": ("1 damage to the closest enemy creature (no card draw here).", [{"do": "dmg", "who": "near_enemy", "n": 1}]),
    "Twin Strike": ("2 damage to two random enemy creatures (no card draw here).",
                    [{"do": "dmg", "who": "near_enemy", "n": 2, "random": True}, {"do": "dmg", "who": "near_enemy", "n": 2, "random": True}]),
    "Thunderbomb": ("3 damage to the closest enemy and 1 to every enemy near it.",
                    [{"do": "dmg", "who": "enemy_area_wiz", "n": 1}, {"do": "dmg", "who": "enemy", "n": 2}]),
    "Onyx Bear Seal": ("The closest enemy creature becomes a 0/2 Panddo, for good.", [{"do": "transform", "who": "near_enemy", "name": "Panddo"}]),
    "Bamboozle": ("The closest enemy creature becomes a 0/2 Panddo (a Panddo is destroyed instead).", [{"do": "bamboozle", "who": "near_enemy"}]),
    "Mirror Meld": ("A copy of your closest creature that costs 2 or less.", [{"do": "copy_friend", "n": 1, "max_cost": 2}]),
    "Killing Edge": ("Your closest creature gets +4/+2 for good.", [{"do": "buff", "who": "near_friend", "p": 4, "t": 2}]),
    "Deathstrike Seal": ("Your closest creature gains Deathtouch (it destroys any creature it damages).", [{"do": "grant", "who": "near_friend", "kw": "Deathtouch"}]),
    "Seeker Squad": ("Four Heartseekers (1/1 Ranged) around you.", [{"do": "summon", "n": 4, "name": "Heartseeker", "where": "near_wiz"}]),
    "Eight Gates": ("For 8 s your spells that deal damage deal +2.", [{"do": "wiz_timer", "key": "gates"}]),
    "Artifact Defiler": ("Destroy all the enemy general's artifacts.", [{"do": "defile"}]),
    "Mana Vortex": ("For 5 s, the next sorcery you cast costs 1 less. Stacks.", [{"do": "next", "key": "vortex"}]),
    "Spiral Counter": ("8 damage to the closest enemy creature that's in a fight.", [{"do": "dmg", "who": "near_enemy", "n": 8, "fighting": True}]),
    # Vetruvian
    "Siphon Energy": ("Dispel the closest enemy creature.", [{"do": "dispel", "who": "near_enemy"}]),
    "Blindscorch": ("The closest enemy creature has 0 attack until it respawns.", [{"do": "zero_pow", "who": "near_enemy"}]),
    "Scion's First Wish": ("Your closest creature gets +1/+1 for good (no card draw here).", [{"do": "buff", "who": "near_friend", "p": 1, "t": 1}]),
    "Scion's Second Wish": ("Your closest creature gets +2/+2 for good.", [{"do": "buff", "who": "near_friend", "p": 2, "t": 2}]),
    "Scion's Third Wish": ("Your closest Dervish gets +3/+3 and flying for good.",
                           [{"do": "buff", "who": "near_friend", "p": 3, "t": 3, "tribe": "Dervish", "keep": True},
                            {"do": "grant", "who": "near_friend", "kw": "Flying", "tribe": "Dervish"}]),
    "Equality Constraint": ("The closest enemy creature's health becomes equal to its attack.", [{"do": "equalize", "who": "near_enemy"}]),
    "Sand Trap": ("Stun the closest enemy creature.", [{"do": "stun", "who": "near_enemy"}]),
    "Rasha's Curse": ("Destroy a random artifact of the enemy general's; a Wind Dervish by you.",
                      [{"do": "defile", "n": 1}, {"do": "summon", "n": 1, "name": "Wind Dervish", "where": "near_wiz"}]),
    "Whisper of the Sands": ("A Wind Dervish next to each of your Obelysks.", [{"do": "obelysk_dervish"}]),
    "Inner Oasis": ("Your creatures get +3 health for good (no card draw here).", [{"do": "buff", "who": "all_friends", "p": 0, "t": 3}]),
    "Lost in the Desert": ("5 damage to every enemy that isn't near another enemy.", [{"do": "dmg", "who": "lonely_enemies", "n": 5}]),
    "Star's Fury": ("A Wind Dervish in front of each enemy creature and the enemy general.", [{"do": "star_fury"}]),
    "Blood of Air": ("The closest enemy creature becomes your Wind Dervish (it isn't Ephemeral).",
                     [{"do": "steal", "who": "near_enemy"}, {"do": "transform_stolen", "name": "Wind Dervish"}]),
    "Autarch's Gifts": ("Equip 2 random Vetruvian artifacts.", [{"do": "equip_random", "n": 2}]),
    "Auroras Tears": ("For 8 s your punches deal +2 for each artifact you have.", [{"do": "wiz_timer", "key": "tears"}]),
    "Droplift": ("Take a random artifact from the enemy general and equip it.", [{"do": "droplift"}]),
    "Psychic Conduit": ("Take the closest enemy creature with 2 or less attack until it respawns.", [{"do": "threaten", "who": "near_enemy", "max_p": 2}]),
    # Abyssian
    "Darkfire Sacrifice": ("Destroy your closest creature; for 5 s the next creature you cast costs 2 less. Stacks.",
                           [{"do": "destroy", "who": "near_friend"}, {"do": "next", "key": "darkfire"}]),
    "Aphotic Drain": ("Destroy your closest creature; you heal 5.", [{"do": "destroy", "who": "near_friend"}, {"do": "heal", "who": "own_wiz", "n": 5}]),
    "Ritual Banishing": ("Destroy your closest creature to destroy the closest enemy creature.",
                         [{"do": "destroy", "who": "near_friend"}, {"do": "destroy", "who": "near_enemy"}]),
    "Dark Transformation": ("Destroy the closest enemy creature; a 1/1 Wraithling by you.",
                            [{"do": "destroy", "who": "near_enemy"}, {"do": "summon", "n": 1, "name": "Wraithling", "where": "near_wiz"}]),
    "Corporeal Cadence": ("Destroy your closest creature: its attack in damage to the enemy general.", [{"do": "cadence", "who": "near_friend"}]),
    "Necrotic Sphere": ("Destroy every creature near you; a Wraithling of yours for each.", [{"do": "necrotic"}]),
    "Wraithling Fury": ("Your closest Wraithling gets +4/+4 for good.", [{"do": "buff", "who": "near_friend", "p": 4, "t": 4, "name_is": "Wraithling"}]),
    "Deathfire Crescendo": ("Your closest creature gains Deathwatch: +2/+2 (whenever another creature dies).",
                            [{"do": "gwatch", "who": "near_friend", "effects": [{"do": "buff", "who": "self", "p": 2, "t": 2}]}]),
    "Void Steal": ("The closest enemy creature gets -3 attack until it respawns; your creatures near it +3 for good.",
                   [{"do": "tpow", "who": "near_enemy", "n": -3}, {"do": "buff", "who": "area_friends", "p": 3, "t": 0}]),
    "Echoing Shriek": ("Every creature that costs 2 or less becomes a 1/1 Wraithling (same owner).", [{"do": "transform", "who": "all_minions", "name": "Wraithling", "max_cost": 2}]),
    "Shadowstalk": ("A Wraithling in front of each enemy creature and the enemy general.", [{"do": "star_fury", "name": "Wraithling"}]),
    "Daemonic Lure": ("1 damage to the closest enemy creature and it's thrown to a random spot on your half.",
                      [{"do": "dmg", "who": "near_enemy", "n": 1}, {"do": "lure", "who": "near_enemy"}]),
    "Grasp of Agony": ("Mark the closest enemy creature: when it dies, 3 damage to its side near it.",
                       [{"do": "gdw", "who": "near_enemy", "effects": [{"do": "dmg", "who": "near_friends", "n": 3}]}]),
    "Consuming Rebirth": ("Your closest creature turns into an Egg that hatches back with +1/+1.", [{"do": "egg_plus", "who": "near_friend", "n": 1}]),
    "Blood Echoes": ("All your creatures turn into Eggs that hatch back.", [{"do": "egg_plus", "who": "all_friends", "n": 0}]),
    "Abhorrent Unbirth": ("Destroy all your creatures: a 1/1 Abomination with all their attack and health.", [{"do": "unbirth"}]),
    "Doom": ("The enemy general dies in 24 s (three of their turns).", [{"do": "doom"}]),
    "Betrayal": ("Enemy creatures near their general hit it for their attack.", [{"do": "betrayal"}]),
    "Inkling Surge": ("A 1/1 Wraithling by you (no card draw here).", [{"do": "summon", "n": 1, "name": "Wraithling", "where": "near_wiz"}]),
    "Deathmark": ("1 damage to the closest enemy creature; the next time it fights, it's destroyed.",
                  [{"do": "dmg", "who": "near_enemy", "n": 1}, {"do": "deathmark", "who": "near_enemy"}]),
})
ARTIFACTS.update({
    "Gold Vitriol": {"on_heal": [{"do": "dmg", "who": "enemy", "n": 2, "random": True}]},
    "Dawn's Eye": {"atk": 4, "every_turn": [{"do": "repair"}]},
    "Crescent Spear": {"atk": 1, "spell_dmg": 1},
    "Thunderclap": {"on_kill": [{"do": "copy_victim"}]},
    "Spinecleaver": {"atk": 1, "on_kill": [{"do": "summon", "n": 1, "name": "Bloodfire Totem", "where": "here", "wall": True,
                                            "token_every": [{"do": "dmg", "who": "own_wiz", "n": 1}]}]},
    "Soul Grimwar": {"grimwar": 2},
    "The Releaser": {"on_break": [{"do": "raise_random"}]},
})


# --- Songhai, round two (2026-11-14; Claude's calls, to confirm) -------------------------------------
# Backstab (N): +N damage when it hits an enemy that's facing away from it (Sim._backstab).
# "Put X into your action bar" = X goes off for free right away ("cast_free" / "cast_random").
# "Return to your action bar at the start of your turn" = it's gone when it would respawn.
UNITS.update({
    "Katara": {"backstab": 1},
    "Kaido Assassin": {"backstab": 1},
    "Scroll Bandit": {"backstab": 1},
    "Dusk Rigger": {"backstab": 2},
    "Scarlet Viper": {"kw": ["Flying"], "backstab": 4},
    "Gore Horn": {"backstab": 2, "on_fight": [{"do": "buff", "who": "self", "p": 1, "t": 1}]},
    "Tusk Boar": {"kw": ["Rush"], "dies_on_respawn": 1},
    "Lantern Fox": {"on_hurt": [{"do": "cast_free", "name": "Phoenix Fire"}]},
    "Sparrowhawk": {"bond": [{"do": "cast_free", "name": "Mist Dragon Seal"}]},
    "Wildfire Tenketsu": {"surge": [{"do": "cast_free", "name": "Eight Gates"}]},
    "Xho": {"dw": [{"do": "cast_random"}]},
    "Twilight Fox": {"surge": [{"do": "behind_wiz", "who": "near_enemy", "random": True}]},
    "Calligrapher": {"kw": ["Rush"], "on_fight": [{"do": "cast_random"}, {"do": "cast_random"}, {"do": "cast_random"}]},
})
SPELLS.update({
    "Mist Dragon Seal": ("Your closest creature gets +1/+1 for good and jumps in front of the closest enemy creature.",
                         [{"do": "buff", "who": "near_friend", "p": 1, "t": 1}, {"do": "to_foe", "who": "near_friend"}]),
    "Juxtaposition": ("Your closest creature and the closest enemy creature switch places.", [{"do": "swap_pos"}]),
    "Substitution": ("You and your closest creature switch places.", [{"do": "swap_wiz", "who": "near_friend"}]),
    "Mist Walking": ("You jump forward (about two spaces).", [{"do": "wiz_jump", "n": 110}]),
    "Flicker": ("You jump to just behind the closest enemy creature.", [{"do": "flicker"}]),
    "Obscuring Blow": ("Your closest creature gains Backstab (2) for good.", [{"do": "grant_bs", "who": "near_friend", "n": 2}]),
    "Crimson Coil": ("2 damage to the closest enemy creature (no Battle Pets here).", [{"do": "dmg", "who": "near_enemy", "n": 2}]),
    "Pandamonium": ("Every creature is a 0/2 until it respawns.", [{"do": "morph", "who": "all_minions", "p": 0, "t": 2}]),
    "Firestorm Mantra": ("Drain 2 from the enemy general for each sorcery you cast in the last 8 s (this one too).", [{"do": "mantra"}]),
})
ARTIFACTS.update({
    "Mask of Shadows": {"atk": 1, "gen_backstab": 4},
    "Unbounded Energy Amulet": {"atk": 1, "fast": 3},
})


# Threshold (Empowered) Bloodbound spells (the user, 2026-11-14): each Bloodbound spell has a
# stronger version that's cast instead when you have BLOODBOUND_UP_COST or more mana (like the old
# multi-spells, Data.cast_form). Claude's designs, roughly double the base spell.
BLOODBOUND_UP_COST = 4
BLOODBOUND_UP = {
    "Roar": ("Your creature closest to you gets +4/+2 for good.", [{"do": "buff", "who": "near_friend", "p": 4, "t": 2}]),
    "Afterglow": ("Heal 6 damage from your creature closest to you, and you heal 3.",
                  [{"do": "mend", "who": "near_friend", "n": 6}, {"do": "heal", "who": "own_wiz", "n": 3}]),
    "KingsGuardBBS": ("Summon two 1/2 Crestfallen with Provoke by you.", [{"do": "summon", "n": 2, "name": "Crestfallen", "provoke": True, "where": "near_wiz"}]),
    "Blink": ("Your creature closest to you gets +2 attack for good and jumps in front of the closest enemy creature.",
              [{"do": "buff", "who": "near_friend", "p": 2, "t": 0}, {"do": "to_foe", "who": "near_friend"}]),
    "ArcaneHeart": ("Summon two Heartseekers (1/1 Ranged) by you.", [{"do": "summon", "n": 2, "name": "Heartseeker", "where": "near_wiz"}]),
    "WindShroud": ("Summon two 2/2 Iron Dervishes by you.", [{"do": "summon", "n": 2, "name": "Iron Dervish", "where": "near_wiz"}]),
    "PsionicStrike": ("For 16 s your punches deal double damage to creatures.", [{"do": "wiz_timer", "key": "psionic", "turns": 2}]),
    "DebuffBBS": ("The closest enemy creature gets -4 attack until it respawns.", [{"do": "tpow", "who": "near_enemy", "n": -4}]),
    "Shadowspawn": ("Summon four 1/1 Wraithlings by you.", [{"do": "summon", "n": 4, "name": "Wraithling", "where": "near_wiz"}]),
    "AbyssalScar": ("3 damage to the closest enemy creature.", [{"do": "dmg", "who": "near_enemy", "n": 3}]),
    "SacrificeBBS": ("Destroy your creature closest to you to summon a 4/4 Husk by you (no damage to you).",
                     [{"do": "destroy", "who": "near_friend"}, {"do": "summon", "n": 1, "name": "Husk", "where": "near_wiz"}]),
    "Overload": ("Your punches deal +1 for good.", [{"do": "punch", "n": 1}]),  # The only permanent punch boost (not an artifact).
    "EggBBS": ("Two Ripper Eggs by you.", [{"do": "egg", "of": "Ripper", "where": "near_wiz"}, {"do": "egg", "of": "Ripper", "where": "near_wiz"}]),
    "Warbird": ("4 damage to the enemy general and every enemy creature near them.",
                [{"do": "dmg", "who": "enemy_wiz", "n": 4}, {"do": "dmg", "who": "around_enemy_wiz", "n": 4}]),
    "KineticSurge": ("Your creatures get +1/+1 for good, and for 8 s the ones you cast come in with +1/+1.",
                     [{"do": "buff", "who": "all_friends", "p": 1, "t": 1}, {"do": "wiz_timer", "key": "kinetic"}]),
    "StunBBS": ("Stun the closest enemy creature and the enemy creatures near it.", [{"do": "stun", "who": "enemy_area"}]),
}


# The two Bloodbound spells that needed the action bar / drawing, in this game's terms (every
# general is a caster now, so each needs its own).
BLOODBOUND.update({
    "SwordsBBS": ("For 8 s your punches deal +2.", [{"do": "wiz_timer", "key": "falcius"}]),
    "SeekingEye": ("Both generals gain 1 mana.", [{"do": "mana_gain", "n": 1, "foe": 1}]),
})
BLOODBOUND_UP.update({
    "SwordsBBS": ("For 16 s your punches deal +2.", [{"do": "wiz_timer", "key": "falcius", "turns": 2}]),
    "SeekingEye": ("You gain 2 mana.", [{"do": "mana_gain", "n": 2, "foe": 0}]),
})
BLOODBOUND_FX.update({"SwordsBBS": "fx_f2_bbs_spellsword", "SeekingEye": "fx_f5_bbs_seekingeye"})


# The user's rules (2026-11-14): the general's punch is only boosted for good by artifacts and by
# Empowered Overload (which needs 5+ mana); other boosts last one punch ("punch_once"). Greater
# Fortitude and Primordial Gazer last until the creature respawns ("tbuff").
BLOODBOUND_UP_COSTS = {"Overload": 5}
SPELLS["Greater Fortitude"] = ("Your closest creature gets +2/+2 until it respawns.", [{"do": "tbuff", "who": "near_friend", "n": 2}])
UNITS["Primordial Gazer"] = {"og": [{"do": "tbuff", "who": "near_friend", "n": 2}]}


# The user's Vanar rules (2026-11-15): Infiltrate works like Backstab (it comes in at the enemy's back
# line, level with its general, and heads for the enemy). Circulus is a backliner: while it's in
# play your sorceries cost 1 more, and each one you cast summons a 2/1 Illusion by you.
UNITS.update({
    "Circulus": {"backliner": 1, "spell_tax": 1, "here": "A backliner. While it's in play your sorceries cost 1 more, and each one you cast summons a 2/1 Illusion by you.",
                 "on_spell": [{"do": "summon", "n": 1, "name": "Illusion", "p": 2, "t": 1, "where": "near_wiz"}]},
    "Shivers": {"kw": ["Flying"], "on_fight": [{"do": "crystal"}]},
})


# --- Vanar and Lyonar, round two (2026-11-15) -------------------------------------------------------
# Home Ground (the user's mechanic, from Crystal Arbiter): +N attack while it's on its own half.
# "Reactivate after a kill" = Rampage: it doesn't respawn after winning a fight, it goes on.
# "Return to your action bar when it dies" = it comes back once, at its portal.
UNITS.update({
    "Crystal Arbiter": {"home_pow": 3, "here": "Home Ground: +3 attack while it's on your half of the court."},
    "Cryoblade": {"stun_double": 1},
    "Sleet Dasher": {"rampage": 1},
    "Snow Chaser": {"return_once": 1},
    "Matron Elveiti": {"guard_gen": 1},
    "Grandmaster Embla": {"og": [
        {"do": "summon", "n": 1, "name": "Gravity Well", "where": "around_foe", "wall": True},
        {"do": "summon", "n": 1, "name": "Bonechill Barrier", "where": "around_foe", "wall": True},
        {"do": "summon", "n": 1, "name": "Blazing Spines", "where": "around_foe", "wall": True},
        {"do": "summon", "n": 1, "name": "Gravity Well", "where": "around_foe", "wall": True}],
        "here": "When cast: four of your Walls appear round the enemy general (two 0/1 Gravity Wells with Provoke, a 0/2 Bonechill Barrier, a 3/3 Blazing Spines)."},
    "Ghost Seraphim": {"seraph": 5},
    "Hearth-Sister": {"og": [{"do": "swap_self"}]},
    # Lyonar
    "Grandmaster Z'ir": {"zir": 1},
    "War Judicator": {"judicator": 1},
})
SPELLS.update({
    "Mesmerize": ("The closest enemy creature is shoved back toward its own side.", [{"do": "shove", "who": "near_enemy", "n": 70}]),
    "Icebreak Ambush": ("Three random Vanar infiltrators come in at the enemy's back line.", [{"do": "ambush", "n": 3}]),
    "Vespyric Call": ("A random Vespyr creature with +1/+1 by you.", [{"do": "summon_random", "tribe": "Vespyr", "bonus": 1, "where": "near_wiz"}]),
    "Essence Sculpt": ("A copy (yours) of the closest stunned creature, by you.", [{"do": "copy_stunned"}]),
    # Lyonar
    "Aegis Barrier": ("Your closest creature can't be picked by enemy spells (no card draw here).", [{"do": "grant", "who": "near_friend", "kw": "Hexproof"}]),
    "Aerial Rift": ("For 8 s the creatures you cast land at the enemy's back line (Airdrop).", [{"do": "wiz_timer", "key": "rift"}]),
    "Trinity Oath": ("You heal 3 (no card draw here).", [{"do": "heal", "who": "own_wiz", "n": 3}]),
})
ARTIFACTS.update({
    "Sunbond Pavise": {"pavise": 2},
    "Halo Bulwark": {"every_turn": [{"do": "grant", "who": "near_friends", "kw": "Forcefield", "until_respawn": True}]},
})


# Frenzy (the user's rule, 2026-11-15): it goes for the enemy's backliners first; if its backliner
# target dies (for any reason) it respawns at once. What's in its way it fights first (then respawns
# as usual). Not like Trample. Units get it from their text ("frenzy" flag, tools/duelyst_cards.py).
UNITS.update({
    "Warpup": {"kw": ["Forcefield"]},
    "Makantor Warbeast": {"kw": ["Rush"]},
    "Grandmaster Kraigon": {"kw": ["Forcefield"], "grow": 7},
    "Peacekeeper": {"kw": ["Forcefield", "Provoke", "Celerity"]},
    "Portal Guardian": {"ally": [{"do": "buff", "who": "self", "p": 1, "t": 0}]},
    "Deepfire Devourer": {"og": [{"do": "devour"}]},
})
SPELLS.update({
    "Diretide Frenzy": ("Your closest creature gets +1 attack and Frenzy for good.",
                        [{"do": "buff", "who": "near_friend", "p": 1, "t": 0}, {"do": "grant", "who": "near_friend", "kw": "Frenzy"}]),
})
ARTIFACTS.update({
    "Furor Chakram": {"chakram": 2},
})


# Sentinel (the user's go-ahead, 2026-11-15: like a Hearthstone secret). It comes into play disguised
# as its faction's 3/3 Watchful Sentinel; when the enemy does its hidden condition ("summon": casts a
# creature, "attack": punches, "spell": casts a sorcery) it turns into the real card and its
# "reveal" effects go off ("summoned" = the creature that set it off). "on_enemy_spell": whenever the
# enemy casts a sorcery (once revealed).
SENTINEL_SPRITES = {"Songhai": "f2_songhaisentinel", "Abyssian": "f4_abyssiansentinel", "Vanar": "f6_vanarsentinel"}
UNITS.update({
    "Hundred-Handed Rakushi": {"sentinel": "summon", "reveal": [{"do": "dmg", "who": "summoned", "n": 2}]},
    "Mizuchi": {"sentinel": "attack", "kw": ["Flying"], "backstab": 2},
    "Mind-Cage Oni": {"sentinel": "spell", "reveal": [{"do": "copy_spell"}], "on_enemy_spell": [{"do": "copy_spell"}],
                      "here": "Sentinel: it comes in disguised as a 3/3 Watchful Sentinel and turns into this card when the enemy casts a sorcery. From then on (that one included), every sorcery the enemy casts goes off for you too, for free."},
    "Skullprophet": {"sentinel": "attack", "skullprophet": 1},
    "Bound Tormentor": {"sentinel": "summon", "reveal": [{"do": "copy_summoned"}]},
    "Xerroloth": {"sentinel": "spell", "reveal": [{"do": "summon", "n": 1, "name": "Fiend", "where": "near_wiz"}],
                  "on_enemy_spell": [{"do": "summon", "n": 1, "name": "Fiend", "where": "near_wiz"}]},
    "Freeblade": {"sentinel": "summon", "reveal": [{"do": "swap_summoned"}]},
    "Drake Dowager": {"sentinel": "attack", "kw": ["Ranged"], "reveal": [{"do": "summon", "n": 1, "name": "Whyte Drake", "where": "near"}]},
    "Moonlit Basilysk": {"sentinel": "spell", "basilysk": 3},
})


# Bloodbound swaps: Sunbreaker (while it's in play your Bloodbound spell casts Tempest instead) and
# Geomancer (its Opening Gambit makes your Bloodbound spell Phoenix Fire for the rest of the duel).
UNITS.update({
    "Sunbreaker": {"kw": ["Forcefield"], "bb_swap": "Tempest",
                   "here": "Forcefield (the first hit does nothing). While it's in play, your Bloodbound spell casts Tempest instead (2 damage to every creature and both generals)."},
    "Geomancer": {"og": [{"do": "bb_set", "name": "Phoenix Fire"}],
                  "here": "When cast: for the rest of the duel your Bloodbound spell casts Phoenix Fire instead (3 damage to the closest enemy)."},
})


# Shadow Waltz (the user's version, 2026-11-15): switches on "the next Backstab creature you cast
# costs 1 less and gets +1/+1"; it doesn't stack (it can't be cast again while it's on).
SPELLS["Shadow Waltz"] = ("For 5 s, the next Backstab creature you cast costs 1 less and gets +1/+1 for good. Stacks (cast it again: 2 less, +2/+2...).",
                          [{"do": "next", "key": "waltz"}])
# The user's numbers (2026-11-15): Shadow Waltz costs 2; every "the next one you cast" boost lasts 5 s
# (Data.NEXT_CAST) and stacks.
SPELL_COSTS = {"Shadow Waltz": 2}


# --- Draw = Enable (the user's draw mechanic, 2026-11-17) ---------------------------------------------
# Duelyst's "draw a card" is "enable a random card of your book" here ("enable", n; "foe": the enemy
# enables that many too). The cards that had their draw dropped get it back.
def _with_enable(name, text, n=1):
    here, effs = SPELLS[name]
    SPELLS[name] = (here.replace(" (no card draw here)", "").rstrip(".") + ". " + text, effs + [{"do": "enable", "n": n}])


_with_enable("Cryogenesis", "Enable a random card.")
_with_enable("Frigid Corona", "Enable a random card.")
_with_enable("Gotatsu", "Enable a random card.")
_with_enable("Twin Strike", "Enable a random card.")
_with_enable("Scion's First Wish", "Enable a random card.")
_with_enable("Inner Oasis", "Enable a random card.")
_with_enable("Aegis Barrier", "Enable a random card.")
_with_enable("Aerial Rift", "Enable a random card.")
_with_enable("Trinity Oath", "Enable 3 random cards.", 3)
SPELLS.update({
    "Divine Spark": ("Enable 2 random cards.", [{"do": "enable", "n": 2}]),
    "Heaven's Eclipse": ("Enable 3 random cards.", [{"do": "enable", "n": 3}]),
    "Ancestral Divination": ("Enable a random card for each creature you have.", [{"do": "enable_per", "who": "all_friends"}]),
    "Fealty": ("Enable a random card for each of your creatures near you.", [{"do": "enable_per", "who": "near_friends"}]),
    "Vellumscry": ("Destroy your closest creature to enable 3 random cards.",
                   [{"do": "destroy", "who": "near_friend"}, {"do": "enable", "n": 3}]),
    "Burden of Knowledge": ("You take 3 damage. Enable a random card.", [{"do": "dmg", "who": "own_wiz", "n": 3}, {"do": "enable", "n": 1}]),
    "Embryotic Insight": ("If you have an Egg, enable 2 random cards.", [{"do": "enable", "n": 2, "if_egg": True}]),
    "Entropic Gaze": ("2 damage to the enemy general. Both generals enable a random card.",
                      [{"do": "dmg", "who": "enemy_wiz", "n": 2}, {"do": "enable", "n": 1, "foe": 1}]),
    "Tectonic Spikes": ("Both generals enable 3 random cards. 3 damage to both generals.",
                        [{"do": "enable", "n": 3, "foe": 3}, {"do": "dmg", "who": "both_wiz", "n": 3}]),
    "Rite Of The Undervault": ("Enable 4 random cards.", [{"do": "enable", "n": 4}]),
    "Dance of Dreams": ("For 5 s, each time one of your creatures dies, enable a random card.", [{"do": "next", "key": "dreams"}]),
    "Lionheart Blessing": ("Your closest creature gains: whenever it starts a fight near your general, enable a random card.",
                           [{"do": "gfight", "who": "near_friend", "effects": [{"do": "enable", "n": 1, "zeal": True}]}]),
})
UNITS.update({
    "Sun Wisp": {"og": [{"do": "enable", "n": 1}]},
    "Dreamshaper": {"bond": [{"do": "enable", "n": 2}]},
    "Nekomata": {"dw": [{"do": "enable", "n": 2}]},
    "Wind Shrike": {"kw": ["Flying"], "dw": [{"do": "enable", "n": 1}]},
    "Solarius": {"end": [{"do": "enable", "n": 2, "zeal": True}]},
    "Fate Watcher": {"fate_watch": 1},
})
ARTIFACTS.update({
    "Ornate Hiogi": {"on_spell": [{"do": "enable", "n": 1}]},
})
