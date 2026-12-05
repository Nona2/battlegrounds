class_name Data
## Every gameplay number: the five colours, the cards, wizard and creature tuning.
## Times are in sim frames (60 a second), distances in pixels unless the name says SUB.

enum { WHITE, BLUE, BLACK, RED, GREEN }
## Winds of Fate cards are colourless: every wizard can cast them, paying from any of their mana.
const COLORLESS := 5
## The six Duelyst factions: colours of their own (Duelyst mode only), after colourless. Duelyst's
## neutral cards are colourless and a group of their own: no faction's book holds them (they'll
## probably come in on the winds).
const LYONAR := 6
const SONGHAI := 7
const VETRUVIAN := 8
const ABYSSIAN := 9
const MAGMAR := 10
const VANAR := 11
const MAGIC_COLORS := [WHITE, BLUE, BLACK, RED, GREEN]
const DUELYST_FACTIONS := [LYONAR, SONGHAI, VETRUVIAN, ABYSSIAN, MAGMAR, VANAR]
const COLOR_NAMES := ["WHITE", "BLUE", "BLACK", "RED", "GREEN", "COLORLESS", "LYONAR", "SONGHAI", "VETRUVIAN", "ABYSSIAN", "MAGMAR", "VANAR"]
const COLOR_COUNT := 12
## How many colours a wizard may take (the original game allowed two).
## The most colours any mode allows (Plus South); each mode's own limit is max_colors(mode).
const MAX_COLORS := 4

## Creature roles (the "role" field; attacker if missing):
##   ATTACKER: walks at the enemy wizard, fights what it meets, re-forms at its portal after a fight;
##   DEFENDER: stays on its summoning spot and fights anything that comes into reach;
##   BACKLINE: its portal is at the back wall of its owner's half, level with the caster; it walks
##     back there and uses its ability from that spot (ranged ones shoot across the court).
enum { ATTACKER, DEFENDER, BACKLINE }
const ROLE_NAMES := ["attacker", "defender", "backliner"]

## Card types, which are also the spell menu's three categories (X / A / B on a pad).
enum { SORCERY, CREATURE, ENCHANTMENT }
const KIND_NAMES := ["SORCERY", "CREATURE", "ENCHANTMENT"]
## The Winds of Fate: a pool of colourless cards per type (sorcery, creature, enchantment). At the
## start of each duel each wind direction is dealt one of each type, the same for both wizards; the
## page (Y on the spell menu) shows the ones for the way the wind is blowing.
const WINDS_POOL := [
	["Fate Sorcery 1", "Fate Sorcery 2", "Fate Sorcery 3", "Fate Sorcery 4", "Fate Sorcery 5",
		"Fate Sorcery 6", "Fate Sorcery 7", "Fate Sorcery 8", "Fate Sorcery 9", "Fate Sorcery 10"],
	["Fate Creature 1", "Fate Creature 2", "Fate Creature 3", "Fate Creature 4", "Fate Creature 5",
		"Fate Creature 6", "Fate Creature 7", "Fate Creature 8", "Fate Creature 9", "Fate Creature 10"],
	["Fate Enchantment 1", "Fate Enchantment 2", "Fate Enchantment 3", "Fate Enchantment 4",
		"Fate Enchantment 5", "Fate Enchantment 6", "Fate Enchantment 7", "Fate Enchantment 8"],
]
## Which card types the Winds of Fate deal for now (just creatures; the sorcery and enchantment
## pools stay defined for later). The others' slots are empty (-1).
const WINDS_TYPES := [CREATURE]
## Seasons: every character has one of the four, chosen when a caster is built (Spell Books; a
## pre-made character can name one, else it's Spring) and kept hidden from the opponent. A season
## gives every Winds of Fate card a second cast: with SEASON_AVATARS' cost or more mana, it summons
## that season's Avatar instead. Only Spring has its Avatar and Warden so far ("" = none yet).
const SEASONS := ["SPRING", "SUMMER", "AUTUMN", "WINTER"]
const SEASON_AVATARS := ["Avatar of Spring", "", "", ""]
## After a player's Avatar is summoned, every Winds card they're offered becomes this (legendary),
## until one of them has been summoned and has died.
const SEASON_WARDENS := ["Warden of Spring", "", "", ""]
## The Avatar of Elves' four shards (Sim._avatar_slot deals them one at a time).
const AVATAR_SHARDS := ["Shard of the Body", "Shard of the Scream", "Shard of Despair", "Shard of Hate"]
## Multani's shields, in the order his slot cycles through them.
const MULTANI_CYCLE := ["Multani's Arm", "Multani's Hand", "Multani's Shoulder"]
## The four cardinal winds, in order (each is dealt one card of each type, see winds_deal).
const CARDINALS := ["NORTH", "EAST", "SOUTH", "WEST"]
## The wind blows from any of 16 directions, clockwise from north (0 north, 4 east, 8 south,
## 12 west). Between two cardinals it mixes their cards (see Sim._wind_cards).
const WIND_NAMES := ["NORTH", "NORTH-NORTHEAST", "NORTHEAST", "EAST-NORTHEAST", "EAST", "EAST-SOUTHEAST",
	"SOUTHEAST", "SOUTH-SOUTHEAST", "SOUTH", "SOUTH-SOUTHWEST", "SOUTHWEST", "WEST-SOUTHWEST", "WEST",
	"WEST-NORTHWEST", "NORTHWEST", "NORTH-NORTHWEST"]
const WIND_SHORT := ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
## The wind changes to another direction after a random 10-30 s (never longer than 30 s).
const WIND_MIN_FRAMES := 600
const WIND_MAX_FRAMES := 1800
## What regenerating costs (mana of the creature's colour) unless a card says otherwise.
const REGEN_COST := 2
## Cards shown per page of a category, and pages per category (the triggers flip pages, wrapping
## round both ways), so up to SLOTS * PAGES cards of one type in a book.
const SLOTS := 3
const PAGES := 3
## Cards in a spell book: split evenly between the chosen colours (12, 6 + 6 or 4 + 4 + 4).
const BOOK_SIZE := 12


## The most cards of one colour a built spell book can hold: BOOK_SIZE split between its colours
## (12 mono, 6 each with two, 4 with three, 3 with four). Any mix of types.
static func color_cap(colors: int) -> int:
	return BOOK_SIZE / maxi(colors, 1)


## The colours card id needs: a gold card's ("pay"), else its own.
static func card_colors(id: int) -> Array:
	if CARDS[id].has("hybrid"):
		return CARDS[id]["hybrid"].duplicate()  # Red or green: either colour pays.
	if CARDS[id].has("pay"):
		return CARDS[id]["pay"].map(func(pc): return pc[0])
	return [CARDS[id]["c"]]


## True if a book of colours `order` can hold card id (a gold card needs all its colours).
static func fits_order(id: int, order: Array) -> bool:
	if CARDS[id].get("duelyst", false) and CARDS[id]["c"] == COLORLESS:
		return false  # Duelyst's neutral units are a group of their own (for the winds, later).
	if CARDS[id].has("hybrid"):
		return CARDS[id]["hybrid"].any(func(c): return c in order)  # Either of its colours will do.
	return card_colors(id).all(func(c): return c in order)


## True if a book of `colors` colours could ever pay for card id: no colour line holds more than
## line_cap(colors) mana (12 / 6 / 4 / 3), so a card needing more of one colour can never be cast
## (Havoc Demon's 7 in a three-colour book). A multi-spell counts its cheapest form, Avatar of
## Might its price while behind.
static func payable(id: int, colors: int, mode := -1) -> bool:
	var cap := line_cap(colors, mode)
	if CARDS[id].has("pay"):
		return CARDS[id]["pay"].all(func(pc): return pc[1] <= cap)
	if CARDS[id].has("behind") and CARDS[id]["behind"][1] <= cap:
		return true  # Avatar of Might: its cheaper price while behind on creatures.
	if CARDS[id].has("low_form_id") and payable(CARDS[id]["low_form_id"], colors, mode):
		return true
	if CARDS[id].has("hybrid") and colors > 1:
		# Red or green: both lines can pay together (a mono book still has only the one).
		return CARDS[id]["cost"] <= cap * mini(CARDS[id]["hybrid"].size(), colors)
	return CARDS[id]["cost"] <= cap


## True for a gold card (fixed shares of colours) or an either-colour card (any mix of its pair):
## the book builders show both in gold (a gold card counts toward no colour, an either-colour card
## half toward each of its two: color_counts).
static func is_gold(id: int) -> bool:
	return CARDS[id].has("pay") or CARDS[id].has("hybrid")


## A gold card's cost as text ("2G 2B 1W"), an either-colour card's ("5 R/G"), else its cost.
static func cost_text(id: int) -> String:
	if CARDS[id].has("hybrid"):
		return "%d %s" % [CARDS[id]["cost"], "/".join(CARDS[id]["hybrid"].map(func(c): return "WUBRG"[c]))]
	if not CARDS[id].has("pay"):
		return str(CARDS[id]["cost"])
	return " ".join(CARDS[id]["pay"].map(func(pc): return "%d%s" % [pc[1], "WUBRG"[pc[0]]]))


## How many of the cards called `names` are of each colour in `order` (same order). Gold cards
## count toward none; an either-colour card (Demigod of Revenge: black or red) counts half toward
## each of its two colours. So the counts can be halves (floats).
static func color_counts(names: Array, order: Array) -> Array:
	var per := []
	for c in order:
		per.append(0.0)
	for n in names:
		var id := card_id_any(str(n))
		if id < 0:
			continue
		if CARDS[id].has("hybrid"):
			for c in CARDS[id]["hybrid"]:
				if c in order:
					per[order.find(c)] += 1.0 / CARDS[id]["hybrid"].size()
		elif CARDS[id]["c"] in order and not CARDS[id].has("pay"):
			per[order.find(CARDS[id]["c"])] += 1.0
	return per


## Traditional Battlegrounds' books: at most this many cards, at most TRAD_TYPE_CAPS of each type
## ([sorceries, creatures, enchantments]), and at most TRAD_COLORS colours (no per-colour split).
const TRAD_BOOK_SIZE := 10
const TRAD_TYPE_CAPS := [9, 7, 4]
const TRAD_COLORS := 2


## The most colours a book for play mode `mode` can have: Traditional 2, Plus South 4, else 3.
static func max_colors(mode: int) -> int:
	match mode:
		MODE_TRADITIONAL:
			return TRAD_COLORS
		MODE_SOUTH, MODE_SOUTH_PLUS:
			return 4
		MODE_DUELYST:
			return 1  # One faction.
	return 3


## True if the cards called `names` fit a built book of colours `order` for play mode `mode`: at
## most color_cap of each colour (Traditional: TRAD_BOOK_SIZE in all, TRAD_TYPE_CAPS of each type,
## TRAD_COLORS colours).
## How many Bloodbound spells a book (card names) holds; a Duelyst book needs exactly one.
static func bloodbound_count(names: Array) -> int:
	var n := 0
	for nm in names:
		var id := card_id_any(str(nm))
		if id >= 0 and CARDS[id].get("bloodbound", false):
			n += 1
	return n


## The cards that count toward a book's 12 and its colour caps: all but the Bloodbound spell (the
## user's, 2026-12-04: a Duelyst general's own spell comes on top of the 12).
static func counted(names: Array) -> Array:
	return names.filter(func(nm):
		var id := card_id_any(str(nm))
		return id < 0 or not CARDS[id].get("bloodbound", false))


static func book_ok(names: Array, order: Array, mode := MODE_NEW, sprite := "") -> bool:
	if mode == MODE_TRADITIONAL:
		if names.size() > TRAD_BOOK_SIZE or order.size() > TRAD_COLORS:
			return false
		var per := [0, 0, 0]
		for n in names:
			var id := card_id_any(str(n))
			if id >= 0:
				per[page_of(id)] += 1
		for k in 3:
			if per[k] > TRAD_TYPE_CAPS[k]:
				return false
		return true
	if mode == MODE_DUELYST and bloodbound_count(names) > 1:
		return false  # One Bloodbound spell per general.
	if mode == MODE_DUELYST and sprite != "" and not general_of_sprite(sprite).is_empty():
		var bb: int = general_of_sprite(sprite)["bloodbound"]
		for nm in names:
			var id := card_id_any(str(nm))
			if id >= 0 and CARDS[id].get("bloodbound", false) and id != bb:
				return false  # Only that general's own Bloodbound spell.
	names = counted(names)  # (The Bloodbound spell is on top.)
	if names.size() > BOOK_SIZE:
		return false  # Gold cards don't count toward a colour, but they do toward the 12.
	for n in color_counts(names, order):
		# Half a card over is allowed (an either-colour card on top of a full colour: 6.5 / 6).
		if n > color_cap(order.size()) + 0.51:
			return false
	return true


## "Green 5/6 · Red 3/6": a built book's cards per colour against the cap (Traditional: the
## 10-card and 9 / 7 / 4 type limits instead).
static func color_count_text(names: Array, order: Array, mode := MODE_NEW) -> String:
	if mode == MODE_TRADITIONAL:
		return "%d/%d cards, max %d sorceries · %d creatures · %d enchantments, %d colours" % [names.size(), TRAD_BOOK_SIZE, TRAD_TYPE_CAPS[0], TRAD_TYPE_CAPS[1], TRAD_TYPE_CAPS[2], TRAD_COLORS]
	var per := color_counts(counted(names), order)
	var parts := []
	for k in order.size():
		var n: float = per[k]
		var shown := str(int(n)) if is_equal_approx(n, roundf(n)) else ("%.1f" % n)  # "6.5" with half cards.
		parts.append("%s %s/%d" % [str(COLOR_NAMES[order[k]]).capitalize(), shown, color_cap(order.size())])
	return " · ".join(parts)

# Card effects (the "fx" field).
enum {
	FX_NONE,
	# Creatures.
	FX_RANGED, FX_RETURNS, FX_DRAIN_MANA, FX_GROWS, FX_MANA_ELF,
	# Every v frames: 1 mana of its colour for each Elf in play (Priestess of Titania).
	FX_ELF_MANA,
	# A permanent +1/+1 every time it respawns at its portal (Rushwood Elemental).
	FX_RESPAWN_GROW,
	# Until the creature respawns: your nearest creature gains trample and regenerate v (Run Wild);
	# all your creatures get +v/+v, trample, and become attackers (Overrun).
	FX_RUN_WILD, FX_OVERRUN,
	# Whatever damages it takes the same amount back: a creature, or the wizard behind a spell or
	# a punch (Tephraderm).
	FX_REFLECT,
	# v damage straight onto the closest enemy (creature or wizard), no projectile (Engulfing Flame).
	FX_FLAME,
	# v homing missiles of 1 damage at the enemy wizard, one after the other (Scorching Missile).
	FX_MISSILES,
	# Your creature closest to you gets +v/+0 and haste until it respawns (Reckless Charge).
	FX_RECKLESS,
	# Until it respawns: the closest enemy creature (Threaten) or all of them (Insurrection) fight for
	# the caster, with haste, as attackers going for their own wizard.
	FX_THREATEN, FX_INSURRECTION,
	# Winds of Fate sorceries: v aura (extra life that soaks up damage), a large crystal, the wind
	# turning now, the wind holding for v frames, the enemy's crystal destroyed.
	FX_ESHIELD, FX_GAIN_CRYSTAL, FX_WIND_CHANGE, FX_WIND_FREEZE, FX_CRYSTAL_BREAK,
	# A large crystal of the card's colour placed just in front of the caster, to pick up
	# (Untamed Wilds). It's extra: the usual crystals keep coming as before.
	FX_PLACE_CRYSTAL,
	# When it damages the enemy wizard: a 1/1 Insect token for each point of damage, behind its
	# portal (Dwarvish Dragoon).
	FX_HIVE,
	# Each wizard's life becomes the number of creatures they control (Biorhythm).
	FX_BIORHYTHM,
	# Goblin King (Goblins +1/+1, not other Kings); Magma Giant (v damage to everything when it's
	# summoned); Retromancer (a sorcery that targets it deals v to its caster).
	FX_GOBLIN_KING, FX_MAGMA, FX_RETRO,
	# Goblin Arsonist (when it dies, an Engulfing Flame from where it fell); Foundry Street Goblin
	# (+1/+0 until it respawns whenever another red creature of yours is summoned).
	FX_DEATH_FLAME, FX_FOUNDRY,
	# Enthralling Victor: when it's summoned, Threaten on the closest enemy creature with v or less
	# power.
	FX_ENTHRALL,
	# Ember Maw: while it's in play, every red source (either side's) deals +v damage.
	FX_EMBER,
	# Scab-Clan Berserker: whoever casts a non-creature spell while it's in play takes v (even its
	# owner). Subterranean Scout: when it's summoned, your closest other creature with v or less
	# power becomes unblockable until it respawns.
	FX_SCAB, FX_SCOUT,
	# Elven Archers: when it fights a flyer, +v/+0 until it respawns.
	FX_ARCHERS,
	# Elvish Prosperity: +v maximum mana of its colour while it's in play. King of Prosperity: 1/X (see
	# its card); each fight round he strikes, shards behind him = health left.
	FX_PROSPERITY, FX_KING_PROSPERITY,
	# Elvish Tranquility: also takes up one of the enemy's podiums (Sim._seal). King of Tranquility:
	# X/1 like King of Prosperity's 1/X; sorcery damage to him is 0.
	FX_ELF_TRANQ, FX_KING_TRANQ,
	# Elvish Obsession: your Elves +v/+v to their base. King of Obsession: counts as one more (not for
	# himself); see Sim._obsession.
	FX_OBSESSION, FX_KING_OBSESSION,
	# Avatar of Elves (+v/+v per different Elf summoned, 2v per King; bolts like Avatar of Spring),
	# Elvish Memory (deals an Avatar shard), Shard of the Scream (v to every non-Elf creature).
	FX_ELF_AVATAR, FX_ELF_MEMORY, FX_SCREAM,
	# Shard of Despair: the enemy loses up to v mana. Shard of Hate: every enemy enchantment goes.
	FX_DESPAIR, FX_HATE,
	# Avatar Reconstituted: the end of the Avatar of Elves' cycle (see its card).
	FX_RECONSTITUTED,
	# Forbidden Focus: +X/+X (X = the mana paid) on our nearest creature without a Focus as big.
	FX_FOCUS,
	# Forced Return: the nearest enemy creature respawns now; a card off the top of our graveyard for
	# each point of its power.
	FX_FORCE_RESPAWN,
	# Tarmogoyf: base power = the card types in both graveyards, toughness that + 1 (Sim._goyf).
	FX_GOYF,
	# Serenity: the enemy's podium enchantments are off for v frames (Sim.ench_off).
	FX_SERENITY,
	# White: Guided Strike (+v/+0 and first strike), Spiritualize (lifesteal), Warrior's Honor (+v/+v
	# to all), Blessed Orator (others +0/+v), Venerable Monk (v life), Test of Endurance (win at v
	# life + aura), Divine Presence (damage over v cut to v); all "until it respawns" where it says so.
	FX_GUIDED, FX_SPIRITUALIZE, FX_HONOR, FX_ORATOR, FX_MONK, FX_ENDURANCE, FX_DIVINE,
	# Serra Avatar: base power and toughness = its owner's life + aura, all the time.
	FX_SERRA_AVATAR,
	# Siege Rhino: v damage to the enemy wizard when it's summoned, v life for its owner when it dies.
	FX_RHINO,
	# Loxodon Hierarch: v life when it's summoned; its owner's creatures regenerate for 1 white + 1
	# green while it's in play (Sim._kill_creature).
	FX_HIERARCH,
	# Dragonstorm: the most expensive Dragon in the caster's book comes into play, 1 + storm times.
	FX_DRAGONSTORM,
	# Bogardan Hellkite: v damage split at random among the enemy's creatures and wizard on arrival.
	FX_HELLKITE,
	# Sower of Temptation (steals the closest enemy creature while it lives), Thoughtseize (locks the
	# enemy's last-cast card while it's on its podium), Cascade (Bloodbraid Elf: a free cheaper card).
	FX_SOWER, FX_THOUGHTSEIZE, FX_CASCADE,
	# Spreading Seas: the enemy's newest non-blue crystal turns blue while it's in play; each one
	# already up makes the next cost v more.
	FX_SEAS,
	# Primeval Titan: v large crystals behind it when it's summoned and each time it respawns.
	FX_TITAN,
	# Inferno Titan: v damage split at random on arrival and respawn; eats its owner's red mana for
	# +1/+0 each until it respawns. Slagstorm: v to every creature, or (caster has none) each wizard.
	FX_INFERNO_TITAN, FX_SLAGSTORM,
	# Eternal Dragon (the book card): with enough white (7, or 5 once one has died) its creature comes
	# into play; with less, for 2, v small mana crystals ("summons": the creature card).
	FX_ETERNAL,
	# Glare of Subdual: an enemy creature on its owner's half and one of the owner's own respawn
	# now; then v frames' cooldown (each copy its own).
	FX_GLARE,
	# Ink Shield: the next unguarded hit on its owner is prevented, and it leaves: a 2/1 flying
	# Inkling token per point prevented ("token_card").
	FX_INK_SHIELD,
	# Vraska's Stoneglare: destroy the nearest enemy creature, gain life equal to its toughness; its
	# mana shards land behind the caster.
	FX_STONEGLARE,
	# Deus of Calamity: each time it damages the enemy wizard, one of their mana crystals is destroyed.
	FX_CALAMITY,
	# Thrash: your creature closest to you deals damage equal to its power to the enemy's farthest
	# target (a creature, or the wizard if they're farthest).
	FX_THRASH,
	# A token comes into play in front of the caster ("token_card"; Threat's 4/4 Beast).
	FX_TOKEN,
	# Demigod of Revenge: when it's cast, one copy from your graveyard comes back with it; a copy that
	# came back goes to the Remembrance pile if it dies again.
	FX_REVENGE,
	# Esper Charm: gain v life, destroy the enemy's newest enchantment (like Disenchant), and every
	# gold creature and enchantment in your graveyard comes back into play.
	FX_ESPER_CHARM,
	# Jund Charm: a random creature from your spell book comes into play with +5/+5 for good, 3 damage
	# to the closest enemy, the enemy's most expensive creature or enchantment is destroyed, 2 damage
	# to every creature, and the enemy's graveyard is removed (to their Remembrance pile).
	FX_JUND_CHARM,
	# Golgari Charm: Consumption: destroy the enemy's oldest enchantment on a podium (not equipment).
	FX_CONSUMPTION,
	# Golgari Charm: Dominance: every creature of yours gets one free regenerate ("regen_charge"),
	# kept through respawns until it's used.
	FX_GOLGARI_DOMINANCE,
	# Blessed Wind: its caster's life becomes v.
	FX_SET_LIFE,
	# Blue: Mage's Guile (hexproof until respawn), Counterspell, Deluge (freeze ground creatures v
	# frames), Spelljack, Clone, Pendrell Mists (respawning costs mana), Cowardice (targeted
	# creatures respawn instead).
	FX_GUILE, FX_COUNTER, FX_DELUGE, FX_SPELLJACK, FX_CLONE, FX_MISTS, FX_COWARDICE,
	# Time Stretch: the enemy wizard stopped for v frames (Sim._tick_wizard).
	FX_TIME_STRETCH,
	# Dwarvish Remembrance: v creature cards from the top of its caster's graveyard into their
	# Remembrance pile.
	FX_REMEMBRANCE,
	# +pp/+pt on your closest creature until it respawns (Dwarvish Arm Day / Leg Day).
	FX_PUMP,
	# Dwarvish Tranquility: Tranquility, and its caster loses v life per enchantment destroyed.
	# Dwarven Podium: your Dwarves +v/+v; when it's destroyed, life = your Dwarves.
	FX_DWARF_TRANQ, FX_DWARF_PODIUM,
	# Every creature, both sides, gets -v/-v until it respawns; any brought to 0 toughness dies (Infest).
	FX_INFEST,
	# Destroy every non-black creature (both sides, no regenerating); the caster loses v + 1 for each
	# one destroyed (Hellfire).
	FX_HELLFIRE,
	# Destroy every creature, both sides, no regenerating (Plague Winds).
	FX_PLAGUE_WINDS,
	# Each time it re-forms at its portal (not when it's first summoned), its controller loses v
	# (Carnophage).
	FX_CARNOPHAGE,
	# While it's in play, every v frames every creature (itself too) gets a permanent -1/-1
	# (Harbinger of Night).
	FX_HARBINGER,
	# Every creature -v/-v until it respawns, as a Deathrattle (Death's-Head Buzzard, Havoc Demon).
	# Deathrattle is a trigger type, not a creature type: a card with "deathrattle": true does
	# something when it dies (a creature) or is destroyed (an enchantment): Sim._deathrattle.
	FX_DEATH_SHRINK,
	# A creature it kills comes back whole under its controller's control for good (Krovikan Vampire).
	FX_KROVIKAN,
	# Reaver Demon: when it's summoned, every non-black creature is destroyed. Liability: while it's in
	# play, whenever a creature dies its owner loses v (tokens don't count).
	FX_REAVER, FX_LIABILITY,
	# No Mercy: a creature whose damage gets through to its controller is destroyed.
	FX_NO_MERCY,
	# Ezuri, Renegade Leader: when it's summoned your other Elves get +v/+v, trample and attack until they
	# respawn; while it's in play, another Elf of yours that dies regenerates for 1 green.
	FX_RENEGADE,
	# Avatar of Spring: summoned as 1/1 +1/+1 for each different creature its owner has summoned this
	# duel, and fires that many 1-damage unblockable homing bolts at random enemies.
	FX_SPRING,
	# v damage to every creature and both wizards, the caster's side too (Inferno).
	FX_INFERNO,
	# Sorceries.
	FX_GAIN_LIFE, FX_EXILE, FX_BOUNCE, FX_FREEZE, FX_HYMN, FX_TERROR, FX_SHIELD,
	FX_DRAIN, FX_BOLT, FX_FIREBALL, FX_PYROCLASM, FX_GROWTH, FX_HURRICANE,
	FX_DISENCHANT, FX_TRANQUILITY, FX_MANA_SHORT,
	# Enchantments (permanent until dispelled).
	FX_CRUSADE, FX_CONTROL, FX_PESTILENCE, FX_FERVOR, FX_WILD_GROWTH,
	FX_PROTECTION, FX_IVORY_TOWER, FX_LEVITATION, FX_CAST_PAIN, FX_BAD_MOON, FX_UNHOLY,
	FX_VIOLENCE, FX_REGEN, FX_CROSSROADS,
	# Items: enchantments that equip the caster, one per slot (a new one replaces the old).
	# v is the amount: weapon +v melee damage, armor -v damage from every hit, shield widens the
	# block by v (4 = all the way round).
	FX_WEAPON, FX_ARMOR, FX_SHIELD_ITEM,
	# A Card Workshop sorcery: "eff" names the effect (SPELL_EFFECTS), v the amount, aim the tags.
	FX_SPELL,
	# A Duelyst spell: "spell" is its effect list (Sim._duelyst_effects, aimed from the caster),
	# "spell_fx" the pack's animation for it.
	FX_DUELYST_SPELL,
	# A Duelyst artifact: equipment (no podium, up to DUELYST_ARTIFACTS at once) with fields Sim reads
	# through ench_field ("atk", "armor", "kill_heal", "no_die", "stun_hit", "hex_hit", "aura_atk",
	# "grow_all", "on_hit", "on_spell"); 3 durability, 1 lost each time its wizard takes damage.
	FX_ARTIFACT,
	# Irencrag Feat: +v of its colour now, then a FEAT_FRAMES lock (Sim._feat).
	FX_IRENCRAG,
}

## Card Workshop sorcery effects: name -> [default target tags, text]. Text placeholders: {n} the
## amount, {t} the targets.
const SPELL_EFFECTS := {
	"damage": [["enemy", "closest"], "{n} damage to {t}."],
	"heal": [["caster"], "Heal {n}: {t}."],
	"destroy": [["enemy", "creature", "closest"], "Destroy {t}."],
	"return": [["enemy", "creature", "closest"], "Return {t} (it leaves play)."],
	"freeze": [["enemy", "closest"], "Freeze {t} for {n} s."],
	"pump": [["ally", "creature", "closest"], "+{n}/+{n} to {t} for 10 s."],
	"drain": [["enemy", "wizard"], "Drain {n} from {t}; you gain it."],
	"mana": [[], "Gain {n} mana of this colour."],
	"protect": [[], "Take no damage for {n} s."],
}
## Card Workshop enchantment effects: id -> [effect, what the amount is, label, text]. The amount is
## a bonus ("bonus"), seconds between ticks ("seconds"), an item amount ("item"), or unused ("none").
const ENCHANT_EFFECTS := {
	"crusade": [FX_CRUSADE, "bonus", "Your creatures +X/+X", "Your creatures get +{n}/+{n}."],
	"power": [FX_UNHOLY, "bonus", "Your creatures +X power", "Your creatures get +{n}/+0."],
	"fly": [FX_LEVITATION, "none", "Your creatures fly", "Your creatures fly."],
	"faster": [FX_FERVOR, "none", "Your creatures have haste", "Your creatures have haste."],
	"violence": [FX_VIOLENCE, "none", "Your creatures deal double damage", "Your creatures deal double damage."],
	"protection": [FX_PROTECTION, "bonus", "-X creature damage to you", "Creatures deal {n} less damage to you."],
	"life": [FX_IVORY_TOWER, "seconds", "Gain 1 life every X s", "Gain 1 life every {n} s."],
	"mana": [FX_WILD_GROWTH, "seconds", "1 mana every X s", "+1 mana of this colour every {n} s."],
	"regen": [FX_REGEN, "seconds", "Creatures heal 1 every X s", "Your creatures heal 1 every {n} s."],
	"crossroads": [FX_CROSSROADS, "none", "Creatures re-form at once", "Your creatures re-form at their portals at once."],
	"pain": [FX_CAST_PAIN, "item", "Enemy loses X life per cast", "Enemy loses {n} life whenever they cast."],
	"pestilence": [FX_PESTILENCE, "seconds", "1 damage to all every X s", "Every {n} s: 1 damage to every creature and wizard. Ends when no creatures are left."],
	"weapon": [FX_WEAPON, "item", "Equipment: weapon +X", "Equipment. Weapon: your attacks deal +{n} damage."],
	"armor": [FX_ARMOR, "item", "Equipment: armor +X", "Equipment. Armor: you take {n} less damage from every hit."],
	"shield": [FX_SHIELD_ITEM, "item", "Equipment: shield +X", "Equipment. Shield: your block covers {n} more."],
}
## Older Workshop names for legendary slot spells, mapped to SPELL_EFFECTS (with their tags).
const LEGACY_SPELLS := {
	"bolt": ["damage", []], "growth": ["pump", []], "unsummon": ["return", []],
	"pyroclasm": ["damage", ["enemy", "creature", "near"]], "hurricane": ["damage", ["enemy", "flying", "all"]],
}
## Automatic targeting (no aiming, no missing): a spell's "aim" is a mask of tags.
##   Who:   T_ENEMY, T_ALLY, T_CASTER (your own wizard). Enemy if none.
##   What:  T_CREATURE, T_WIZARD (both if neither), T_FLYING / T_GROUND (creatures only).
##   Which: T_CLOSEST (default: the first thing in front of the caster), T_FARTHEST (farthest
##          creature, else the wizard), T_NEAR (everything within NEAR_RANGE), T_ALL (everything).
const T_ENEMY := 1
const T_ALLY := 1 << 1
const T_CASTER := 1 << 2
const T_CREATURE := 1 << 3
const T_WIZARD := 1 << 4
const T_FLYING := 1 << 5
const T_GROUND := 1 << 6
const T_CLOSEST := 1 << 7
const T_FARTHEST := 1 << 8
const T_NEAR := 1 << 9
const T_ALL := 1 << 10
## [bit, name] in the order the workshop lists them.
const TARGET_TAGS := [
	[T_ENEMY, "enemy"], [T_ALLY, "ally"], [T_CASTER, "caster"], [T_CREATURE, "creature"],
	[T_WIZARD, "wizard"], [T_FLYING, "flying"], [T_GROUND, "ground"], [T_CLOSEST, "closest"],
	[T_FARTHEST, "farthest"], [T_NEAR, "near"], [T_ALL, "all"],
]
const NEAR_RANGE := 260


static func tag_mask(names: Array) -> int:
	var m := 0
	for t in TARGET_TAGS:
		if t[1] in names:
			m |= t[0]
	return m


static func tag_names(mask: int) -> Array:
	var out := []
	for t in TARGET_TAGS:
		if mask & t[0]:
			out.append(t[1])
	return out

## Item slots, by the name the workshop and JSON use.
const ITEM_SLOTS := {"weapon": FX_WEAPON, "armor": FX_ARMOR, "shield": FX_SHIELD_ITEM}

## Creature keywords (the "kw" field, a bit mask). Flying is its own field ("fly").
const KW_FIRST_STRIKE := 1
const KW_HASTE := 1 << 1
const KW_REACH := 1 << 2
const KW_UNBLOCKABLE := 1 << 3
const KW_LIFESTEAL := 1 << 4
const KW_DIVINE_SHIELD := 1 << 5
const KW_TRAMPLE := 1 << 6
const KW_DEATHTOUCH := 1 << 7
const KW_DOUBLE_STRIKE := 1 << 8
const KW_TAUNT := 1 << 9
const KW_HEXPROOF := 1 << 10
const KW_REBORN := 1 << 11
const KW_PROVOKE := 1 << 12
## [bit, name, what it does], in the order they're listed on cards.
const KEYWORDS := [
	[KW_FIRST_STRIKE, "First strike", "Strikes first in each round of combat."],
	[KW_HASTE, "Haste", "Moves 50% faster."],
	[KW_REACH, "Reach", "Can fight flyers."],
	[KW_UNBLOCKABLE, "Unblockable", "Ignores creatures and goes for the wizard; no creature can stop it."],
	[KW_LIFESTEAL, "Lifesteal", "Damage it deals heals its owner."],
	[KW_DIVINE_SHIELD, "Divine shield", "The first damage it would take is stopped instead."],
	[KW_TRAMPLE, "Trample", "If it kills the creature it fights, it doesn't respawn: it keeps going for the enemy wizard and respawns after hitting them."],
	[KW_DEATHTOUCH, "Deathtouch", "Any damage it deals to a creature kills it."],
	[KW_DOUBLE_STRIKE, "Double strike", "Strikes in the first-strike step and again in the normal step."],
	[KW_TAUNT, "Taunt", "Enemy attackers that come near must fight it."],
	[KW_HEXPROOF, "Hexproof", "Enemy spells can't target it."],
	[KW_REBORN, "Reborn", "The first time it dies, it comes back at its portal with 1 toughness left."],
	[KW_PROVOKE, "Provoke", "Enemy attackers go for it first, wherever it is, instead of your wizard (flyers too); while it's fighting one, the rest wait their turn round it."],
]
## The generic trait pool (traits are what the game calls keywords): a creature card with
## "random_traits": n gets n of these at random when it's summoned, for good, never one it already
## has. Flying is a trait here too (it isn't a keyword bit: TRAIT_FLYING).
const TRAIT_FLYING := -1
const TRAIT_POOL := [KW_DIVINE_SHIELD, KW_FIRST_STRIKE, KW_HASTE, TRAIT_FLYING, KW_REBORN]
## Creature abilities a card can have (the "fx" field), by the name the workshop and JSON use.
const ABILITIES := {
	"none": FX_NONE, "ranged": FX_RANGED, "returns": FX_RETURNS, "drain mana": FX_DRAIN_MANA,
	"grows": FX_GROWS, "mana": FX_MANA_ELF, "grows on respawn": FX_RESPAWN_GROW, "reflects damage": FX_REFLECT,
}
const ABILITY_TEXT := {
	"none": "", "ranged": "Pings at range.", "returns": "Comes back once.",
	"drain mana": "Hits drain 1 mana.", "grows": "+1/+1 per kill.", "mana": "+1 mana every 5 s.",
	"grows on respawn": "Permanent +1/+1 every time it respawns.",
	"reflects damage": "Whatever damages it takes that much back.",
}

## n name, c colour, cost (mana of that colour only), k type; creatures: p power, t toughness,
## fly, kw keywords, spd (see CREATURE_SPEED_DIV), sprite size (0 small wrestler, 1 kaiju,
## 2 big kaiju), role, "types" (creature types like "Elf"), "regen" (Regenerate N: when it dies,
## pay N of its colour to re-form whole at its portal), and optionally an empowered cast: up_cost / up_p / up_t (with that much mana
## the same card is cast as the bigger creature), and "legend" with "alt" (the id of the spell its
## slot becomes while it's on the board: legendary creatures are unique);
## fx, v (effect value), txt (card text).
## Within a colour the list is in priority order: a book with fewer than 12 cards of a colour
## takes them from the top (so each colour's first 4 and first 6 are a sensible mix of types).
const BASE_CARDS := [
	# White.
	{"n": "Savannah Lions", "c": WHITE, "cost": 1, "k": CREATURE, "p": 2, "t": 1, "fly": false, "spd": 12, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Cat"], "txt": "2/1. Quick."},
	{"n": "Disenchant", "c": WHITE, "cost": 2, "k": SORCERY, "fx": FX_DISENCHANT, "v": 0, "txt": "Destroy the enemy's newest enchantment."},
	{"n": "White Knight", "c": WHITE, "cost": 2, "k": CREATURE, "p": 2, "t": 2, "fly": false, "kw": KW_FIRST_STRIKE | KW_DIVINE_SHIELD, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Knight"], "txt": "2/2. First strike, divine shield."},
	{"n": "Crusade", "c": WHITE, "cost": 2, "k": ENCHANTMENT, "fx": FX_CRUSADE, "v": 0, "txt": "Your creatures get +1/+1."},
	{"n": "Serra Angel", "c": WHITE, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": true, "spd": 9, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Angel"], "txt": "4/4. Flying."},
	{"n": "Swords to Plowshares", "c": WHITE, "cost": 1, "k": SORCERY, "fx": FX_EXILE, "v": 0, "txt": "Exile nearest enemy creature. Its owner gains life = power."},
	{"n": "Wall of Swords", "c": WHITE, "cost": 3, "k": CREATURE, "p": 3, "t": 5, "fly": true, "spd": 8, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "types": ["Wall"], "txt": "3/5. Flying. Defender."},
	{"n": "Healing Salve", "c": WHITE, "cost": 1, "k": SORCERY, "fx": FX_GAIN_LIFE, "v": 3, "txt": "Gain 3 life."},
	{"n": "Aura of Light", "c": WHITE, "cost": 1, "k": SORCERY, "fx": FX_ESHIELD, "v": 4, "txt": "Gain 4 aura (extra life above 20 that takes damage first and slowly fades; guarding stops it fading)."},
	{"n": "Mesa Pegasus", "c": WHITE, "cost": 2, "k": CREATURE, "p": 1, "t": 1, "fly": true, "spd": 11, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Pegasus"], "txt": "1/1. Flying."},
	{"n": "Circle of Protection", "c": WHITE, "cost": 2, "k": ENCHANTMENT, "fx": FX_PROTECTION, "v": 1, "txt": "Creatures deal 1 less damage to you."},
	{"n": "Ivory Tower", "c": WHITE, "cost": 1, "k": ENCHANTMENT, "fx": FX_IVORY_TOWER, "v": 480, "txt": "Gain 1 life every 8 s."},
	# The original game's white pool (costs as listed: 1W is one white).
	{"n": "Guided Strike", "c": WHITE, "cost": 1, "k": SORCERY, "fx": FX_GUIDED, "v": 1, "txt": "Your creature closest to you gets +1/+0 and first strike until it respawns."},
	{"n": "Spiritualize", "c": WHITE, "cost": 2, "k": SORCERY, "fx": FX_SPIRITUALIZE, "v": 0, "txt": "Your creature closest to you gains you life equal to the damage it deals (lifesteal) until it respawns."},
	{"n": "Warrior's Honor", "c": WHITE, "cost": 2, "k": SORCERY, "fx": FX_HONOR, "v": 1, "txt": "Each of your creatures gets +1/+1 until it respawns."},
	{"n": "Demystify", "c": WHITE, "cost": 3, "k": SORCERY, "fx": FX_DISENCHANT, "v": 0, "txt": "Destroy the enemy's last-cast enchantment."},
	{"n": "Blessed Wind", "c": WHITE, "cost": 9, "k": SORCERY, "fx": FX_SET_LIFE, "v": 20, "txt": "Your life becomes 20 (up or down)."},
	{"n": "Wrath of God", "c": WHITE, "cost": 5, "k": SORCERY, "fx": FX_PLAGUE_WINDS, "v": 0, "txt": "Destroy every creature, both sides (no regenerating)."},
	{"n": "Suntail Hawk", "c": WHITE, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": true, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Bird"], "txt": "1/1. Flying."},
	{"n": "Youthful Knight", "c": WHITE, "cost": 2, "k": CREATURE, "p": 2, "t": 1, "fly": false, "kw": KW_FIRST_STRIKE, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Knight"], "txt": "2/1. First strike."},
	{"n": "Thunder Spirit", "c": WHITE, "cost": 3, "k": CREATURE, "p": 2, "t": 2, "fly": true, "kw": KW_FIRST_STRIKE, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Spirit"], "txt": "2/2. Flying, first strike."},
	{"n": "Blessed Orator", "c": WHITE, "cost": 4, "k": CREATURE, "p": 1, "t": 4, "fly": false, "spd": 10, "size": 1, "fx": FX_ORATOR, "v": 1, "role": DEFENDER, "types": ["Cleric"], "txt": "1/4 defender. Your other creatures get +0/+1 while it lives."},
	{"n": "Venerable Monk", "c": WHITE, "cost": 4, "k": CREATURE, "p": 2, "t": 2, "fly": false, "spd": 10, "size": 0, "fx": FX_MONK, "v": 2, "types": ["Monk"], "txt": "2/2. When it's summoned you gain 2 life."},
	{"n": "Warrior Angel", "c": WHITE, "cost": 5, "k": CREATURE, "p": 3, "t": 4, "fly": true, "kw": KW_LIFESTEAL, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Angel"], "txt": "3/4. Flying. You gain life equal to the damage it deals."},
	{"n": "Angel of Retribution", "c": WHITE, "cost": 6, "k": CREATURE, "p": 5, "t": 5, "fly": true, "kw": KW_FIRST_STRIKE, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Angel"], "txt": "5/5. Flying, first strike."},
	{"n": "Serra Avatar", "c": WHITE, "cost": 9, "k": CREATURE, "p": 0, "t": 0, "fly": false, "spd": 10, "size": 2, "fx": FX_SERRA_AVATAR, "v": 0, "types": ["Avatar"], "txt": "*/*: its power and toughness are always your life plus aura (it shrinks as you take damage)."},
	{"n": "Test of Endurance", "c": WHITE, "cost": 4, "k": ENCHANTMENT, "fx": FX_ENDURANCE, "v": 50, "txt": "While it's in play, a wizard with 50 or more life (life plus aura) wins."},
	{"n": "Divine Presence", "c": WHITE, "cost": 5, "k": ENCHANTMENT, "fx": FX_DIVINE, "v": 3, "txt": "While it's in play, any damage of 4 or more (to anything, either side) is cut to 3."},
	# Gold (multicolour) cards: "pay" is [colour, amount] per colour (its "c" is the first, "cost" the
	# total); a book only has it with all those colours, and it doesn't count toward any one
	# colour's share of the book. "only": the play modes it's in.
	{"n": "Siege Rhino", "c": GREEN, "cost": 5, "k": CREATURE, "p": 4, "t": 5, "fly": false, "kw": KW_TRAMPLE, "spd": 9, "size": 2, "fx": FX_RHINO, "v": 3, "pay": [[GREEN, 2], [BLACK, 2], [WHITE, 1]], "only": [MODE_SOUTH], "deathrattle": true, "types": ["Rhino"], "txt": "4/5 trample. Gold: 2 green, 2 black, 1 white. When it's summoned the enemy wizard takes 3 damage. Deathrattle: when it dies you gain 3 life."},
	{"n": "Loxodon Hierarch", "c": GREEN, "cost": 4, "k": CREATURE, "p": 4, "t": 4, "fly": false, "spd": 8, "size": 2, "fx": FX_HIERARCH, "v": 4, "role": DEFENDER, "pay": [[GREEN, 2], [WHITE, 2]], "only": [MODE_SOUTH], "types": ["Loxodon"], "txt": "4/4 defender. Gold: 2 green, 2 white. When it's summoned you gain 4 life. While it's in play your creatures can regenerate for 1 white and 1 green (with their own regenerate too: theirs while you have more green than white, else this one)."},
	{"n": "Lightning Helix", "c": RED, "cost": 2, "k": SORCERY, "fx": FX_FLAME, "v": 1, "heal": 1, "aim": T_ENEMY | T_CLOSEST, "pay": [[RED, 1], [WHITE, 1]], "only": [MODE_SOUTH], "txt": "Gold: 1 red, 1 white. 1 damage to the closest enemy, creature or wizard (like Engulfing Flame), and you gain 1 life."},
	# "storm": the most extra copies Storm can make (Sim: one per spell its caster cast in the last
	# Data.STORM_FRAMES before it).
	{"n": "Bogardan Hellkite", "c": RED, "cost": 8, "k": CREATURE, "p": 5, "t": 5, "fly": true, "spd": 10, "size": 2, "fx": FX_HELLKITE, "v": 5, "ct": 30, "only": [MODE_SOUTH], "types": ["Dragon"], "txt": "5/5 flying Dragon. Casts in 0.5 s. When it comes into play (cast or Dragonstorm), 5 damage split at random among enemy creatures and the enemy wizard (all to the wizard if they have no creatures)."},
	{"n": "Dragonstorm", "c": RED, "cost": 9, "k": SORCERY, "fx": FX_DRAGONSTORM, "v": 0, "storm": 3, "only": [MODE_SOUTH], "txt": "The most expensive Dragon in your spell book comes into play. Storm: it happens once more for each spell (creature, sorcery or enchantment) you cast in the 5 s before it (up to 3 more)."},
	{"n": "Sower of Temptation", "c": BLUE, "cost": 4, "k": CREATURE, "p": 2, "t": 2, "fly": true, "spd": 10, "size": 0, "fx": FX_SOWER, "v": 0, "role": BACKLINE, "only": [MODE_SOUTH], "types": ["Faerie"], "txt": "2/2 flying backliner. When it's summoned you take the closest enemy creature for as long as the Sower is in play (like Threaten, but it lasts)."},
	{"n": "Thoughtseize", "c": BLACK, "cost": 1, "k": ENCHANTMENT, "fx": FX_THOUGHTSEIZE, "v": 2, "page": SORCERY, "only": [MODE_SOUTH], "txt": "Goes on a podium and locks the card the enemy last cast (only that version of a two-way card): they can't cast it while this is in play. You lose 2 life."},
	{"n": "Bloodbraid Elf", "c": RED, "cost": 4, "k": CREATURE, "p": 3, "t": 2, "fly": false, "kw": KW_HASTE, "spd": 10, "size": 0, "fx": FX_CASCADE, "v": 0, "pay": [[RED, 2], [GREEN, 2]], "only": [MODE_SOUTH], "types": ["Elf"], "txt": "3/2 haste. Gold: 2 red, 2 green. Cascade: when it's summoned, a random card from your spell book costing less than 4 is cast with it for free."},
	# "cascade": after it goes off, a random card from your book costing less is cast free (Sim._cascade).
	{"n": "Bituminous Blast", "c": RED, "cost": 5, "k": SORCERY, "fx": FX_FLAME, "v": 4, "cascade": true, "aim": T_ENEMY | T_CREATURE | T_FARTHEST, "pay": [[RED, 3], [BLACK, 2]], "only": [MODE_SOUTH], "txt": "Gold: 3 red, 2 black. 4 damage to the farthest enemy creature (it just hits, like Engulfing Flame). Cascade: a random card from your spell book costing less than 5 is cast with it for free."},
	{"n": "Spreading Seas", "c": BLUE, "cost": 2, "k": ENCHANTMENT, "fx": FX_SEAS, "v": 2, "only": [MODE_SOUTH], "txt": "The enemy's newest mana crystal (not a blue one) turns blue while this is in play: it's gone from its line (and added to their blue line, if they play blue). Costs 2 more for each Spreading Seas you already have up (2, 4, 6)."},
	{"n": "Primeval Titan", "c": GREEN, "cost": 6, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_TRAMPLE, "spd": 8, "size": 2, "fx": FX_TITAN, "v": 2, "types": ["Giant"], "txt": "6/6 trample. When it's summoned and each time it respawns, twice: a large mana crystal of the colour you need next appears just behind it, or, once your mana is maxed out, 3 damage to the farthest enemy (creature or general)."},
	{"n": "Inferno Titan", "c": RED, "cost": 6, "k": CREATURE, "p": 6, "t": 6, "fly": false, "spd": 8, "size": 2, "fx": FX_INFERNO_TITAN, "v": 3, "only": [MODE_SOUTH], "types": ["Giant"], "txt": "6/6. When it's summoned and each time it respawns: 3 damage split at random among up to 3 enemy targets (creatures and the wizard), and it eats all your red mana for +1/+0 each until it respawns."},
	{"n": "Slagstorm", "c": RED, "cost": 3, "k": SORCERY, "fx": FX_SLAGSTORM, "v": 3, "only": [MODE_SOUTH], "txt": "If you have any creatures: 3 damage to every creature, both sides. If you have none: 3 damage to each wizard. Plus South+: a charge spell: X instead of 3, from 3 red up as long as you hold the button."},
	{"n": "Eternal Dragon", "c": WHITE, "cost": 2, "k": SORCERY, "fx": FX_ETERNAL, "v": 3, "summons": "Eternal Dragon", "big": 7, "big_after": 5, "only": [MODE_SOUTH], "txt": "With 7 white (5 once one of yours has died): pays that and a 5/5 flying Eternal Dragon comes into play. With less: pays 2 and 3 small mana crystals appear by you."},
	{"n": "Eternal Dragon", "c": WHITE, "cost": 7, "k": CREATURE, "p": 5, "t": 5, "fly": true, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "eternal": true, "hidden": true, "types": ["Dragon"], "txt": "5/5 flying Dragon."},
	{"n": "Glare of Subdual", "c": GREEN, "cost": 4, "k": ENCHANTMENT, "fx": FX_GLARE, "v": 300, "pay": [[GREEN, 2], [WHITE, 2]], "only": [MODE_SOUTH], "txt": "Gold: 2 green, 2 white; goes on a green or white podium. Whenever an enemy creature crosses onto your half, it respawns (like Unsummon), and so does your creature closest to it, if you have one. Then it rests for 5 s."},
	{"n": "Ink Shield", "c": BLACK, "cost": 5, "k": ENCHANTMENT, "fx": FX_INK_SHIELD, "v": 0, "pay": [[BLACK, 3], [WHITE, 2]], "token_card": "Inkling", "only": [MODE_SOUTH], "txt": "Gold: 3 black, 2 white; goes on a black or white podium. The next time you take damage with no shield and no guard up, all of it is prevented and this goes to the graveyard: a 2/1 flying Inkling token appears by you for each 1 damage prevented."},
	{"n": "Vraska's Stoneglare", "c": BLACK, "cost": 6, "k": SORCERY, "fx": FX_STONEGLARE, "v": 0, "pay": [[BLACK, 3], [GREEN, 3]], "only": [MODE_SOUTH], "txt": "Gold: 3 black, 3 green. Destroy the nearest enemy creature (it can't regenerate). You gain life equal to its toughness, and its mana shards drop behind you."},
	{"n": "Trestle Troll", "c": BLACK, "cost": 3, "k": CREATURE, "p": 1, "t": 4, "fly": false, "kw": KW_REACH, "spd": 7, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "pay": [[BLACK, 2], [GREEN, 1]], "regen": 3, "regen_pay": [[GREEN, 2], [BLACK, 1]], "only": [MODE_SOUTH], "types": ["Troll"], "txt": "1/4. Troll. Gold: 2 black, 1 green. Defender, reach. Regenerate: 2 green and 1 black."},
	{"n": "Esper Charm", "c": BLUE, "cost": 9, "k": SORCERY, "fx": FX_ESPER_CHARM, "v": 5, "pay": [[WHITE, 3], [BLUE, 3], [BLACK, 3]], "only": [MODE_SOUTH], "txt": "Gold: 3 white, 3 blue, 3 black. All three: you gain 5 life; destroy the enemy's newest enchantment (like Disenchant); and every gold (multicoloured) creature and enchantment in your graveyard comes back into play."},
	{"n": "Jund Charm", "c": RED, "cost": 9, "k": SORCERY, "fx": FX_JUND_CHARM, "v": 3, "pay": [[BLACK, 3], [RED, 3], [GREEN, 3]], "only": [MODE_SOUTH], "txt": "Gold: 3 black, 3 red, 3 green. In order: a random creature from your spell book comes into play with +5/+5 for good; 3 damage to the closest enemy; the enemy's most expensive creature or enchantment is destroyed; 2 damage to every creature; and the enemy's graveyard is removed (to their Remembrance pile)."},
	{"n": "Golgari Charm: Withering", "c": BLACK, "cost": 2, "k": SORCERY, "fx": FX_INFEST, "v": 1, "pay": [[BLACK, 1], [GREEN, 1]], "only": [MODE_NORTH, MODE_SOUTH, MODE_NEW], "txt": "Gold: 1 black, 1 green. Every creature (both sides) gets -1/-1 until it respawns. Any left with no toughness dies."},
	{"n": "Golgari Charm: Consumption", "c": BLACK, "cost": 2, "k": SORCERY, "fx": FX_CONSUMPTION, "v": 0, "pay": [[BLACK, 1], [GREEN, 1]], "only": [MODE_NORTH, MODE_SOUTH, MODE_NEW], "txt": "Gold: 1 black, 1 green. Destroy the enemy's oldest enchantment on a podium (not equipment)."},
	{"n": "Golgari Charm: Consumption 2", "c": BLACK, "cost": 4, "k": SORCERY, "fx": FX_CONSUMPTION, "v": 0, "pay": [[BLACK, 2], [GREEN, 2]], "only": [MODE_NORTH, MODE_SOUTH, MODE_NEW], "txt": "Gold: 2 black, 2 green. Destroy the enemy's oldest enchantment on a podium (not equipment)."},
	{"n": "Golgari Charm: Dominance", "c": GREEN, "cost": 6, "k": SORCERY, "fx": FX_GOLGARI_DOMINANCE, "v": 0, "pay": [[BLACK, 3], [GREEN, 3]], "only": [MODE_NORTH, MODE_SOUTH, MODE_NEW], "txt": "Gold: 3 black, 3 green. Every creature of yours gets one free regenerate: the next time it would die it regenerates at no cost. It keeps the charge (through respawns) until it's used."},
	{"n": "Inkling", "c": BLACK, "cost": 0, "k": CREATURE, "p": 2, "t": 1, "fly": true, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Inkling"], "hidden": true, "token": true, "txt": "2/1 white and black Inkling token with flying."},
	{"n": "Holy Day", "c": WHITE, "cost": 1, "k": SORCERY, "fx": FX_SHIELD, "v": 240, "txt": "Take no damage for 4 s."},
	# Blue.
	{"n": "Prodigal Sorcerer", "c": BLUE, "cost": 3, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 8, "size": 0, "fx": FX_RANGED, "v": 0, "role": BACKLINE, "types": ["Wizard"], "txt": "1/1. Backliner: pings 1 damage across the court."},
	{"n": "Unsummon", "c": BLUE, "cost": 1, "k": SORCERY, "fx": FX_BOUNCE, "v": 0, "txt": "The nearest enemy creature respawns now (it vanishes and re-forms at its portal, losing its until-it-respawns buffs)."},
	{"n": "Phantom Warrior", "c": BLUE, "cost": 3, "k": CREATURE, "p": 2, "t": 2, "fly": false, "kw": KW_UNBLOCKABLE, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Illusion"], "txt": "2/2. Unblockable: hunts the wizard."},
	{"n": "Levitation", "c": BLUE, "cost": 3, "k": ENCHANTMENT, "fx": FX_LEVITATION, "v": 0, "txt": "Your creatures fly."},
	{"n": "Air Elemental", "c": BLUE, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": true, "spd": 11, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Elemental"], "txt": "4/4. Flying."},
	{"n": "Frost Breath", "c": BLUE, "cost": 3, "k": SORCERY, "fx": FX_FREEZE, "v": 120, "txt": "Freeze the enemy wizard 2 s and two creatures 4 s."},
	{"n": "Wall of Air", "c": BLUE, "cost": 2, "k": CREATURE, "p": 1, "t": 5, "fly": true, "spd": 8, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "types": ["Wall"], "txt": "1/5. Flying. Defender."},
	{"n": "Psionic Blast", "c": BLUE, "cost": 3, "k": SORCERY, "fx": FX_BOLT, "v": 4, "aim": T_ENEMY | T_WIZARD, "txt": "4 damage to the enemy wizard."},
	{"n": "Wind Drake", "c": BLUE, "cost": 3, "k": CREATURE, "p": 2, "t": 2, "fly": true, "spd": 11, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Drake"], "txt": "2/2. Flying."},
	{"n": "Control Magic", "c": BLUE, "cost": 5, "k": ENCHANTMENT, "fx": FX_CONTROL, "v": 0, "txt": "Take the nearest enemy creature (back if dispelled)."},
	{"n": "Mana Short", "c": BLUE, "cost": 5, "k": SORCERY, "fx": FX_MANA_SHORT, "v": 0, "txt": "Empty all the enemy wizard's mana."},
	# The original game's blue pool (costs as listed: 1U is one blue). Spelljack goes off almost at
	# once ("ct") so it can catch a spell being cast; Counterspell takes the usual 1 s.
	{"n": "Mage's Guile", "c": BLUE, "cost": 1, "k": SORCERY, "fx": FX_GUILE, "v": 0, "txt": "Your creature closest to you can't be targeted by enemy spells until it respawns (spells that hit several creatures still hit it)."},
	{"n": "Counterspell", "c": BLUE, "cost": 2, "k": SORCERY, "fx": FX_COUNTER, "v": 0, "txt": "Cancels the spell the enemy wizard is casting right now (their mana is spent). Plus South+: only a sorcery (not creatures or enchantments)."},
	{"n": "Deluge", "c": BLUE, "cost": 3, "k": SORCERY, "fx": FX_DELUGE, "v": 300, "txt": "Every creature on the ground, both sides, is frozen for 5 s."},
	{"n": "Spelljack", "c": BLUE, "cost": 4, "k": SORCERY, "fx": FX_SPELLJACK, "v": 0, "ct": 6, "txt": "Steals the spell the enemy wizard is casting right now: it goes off for you instead."},
	{"n": "Clone", "c": BLUE, "cost": 5, "k": SORCERY, "fx": FX_CLONE, "v": 0, "txt": "Summons a copy of the creature closest to you (either side; not a legendary one) for you."},
	{"n": "Horned Turtle", "c": BLUE, "cost": 2, "k": CREATURE, "p": 1, "t": 4, "fly": false, "spd": 8, "size": 0, "fx": FX_NONE, "v": 0, "role": DEFENDER, "types": ["Turtle"], "txt": "1/4 defender."},
	{"n": "Winged Drake", "c": BLUE, "cost": 3, "k": CREATURE, "p": 2, "t": 2, "fly": true, "spd": 11, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Drake"], "txt": "2/2. Flying."},
	{"n": "Fighting Drake", "c": BLUE, "cost": 4, "k": CREATURE, "p": 2, "t": 4, "fly": true, "spd": 11, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Drake"], "txt": "2/4. Flying."},
	{"n": "Mahamoti Djinn", "c": BLUE, "cost": 6, "k": CREATURE, "p": 5, "t": 6, "fly": true, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "types": ["Djinn"], "txt": "5/6. Flying."},
	{"n": "Tidal Kraken", "c": BLUE, "cost": 9, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_UNBLOCKABLE, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "types": ["Kraken"], "txt": "6/6. Unblockable: no creature can fight it; it goes straight for the enemy wizard."},
	{"n": "Time Stretch", "c": BLUE, "cost": 12, "k": SORCERY, "fx": FX_TIME_STRETCH, "v": 600, "txt": "The enemy wizard is stopped in time for 10 s: they can't move or act, their mana doesn't refill and the spell they're casting waits (it carries on after)."},
	{"n": "Pendrell Mists", "c": BLUE, "cost": 4, "k": ENCHANTMENT, "fx": FX_MISTS, "v": 1, "txt": "Every creature, both sides, takes 1 mana from its controller each time it respawns; with none to take, it's destroyed."},
	{"n": "Cowardice", "c": BLUE, "cost": 5, "k": ENCHANTMENT, "fx": FX_COWARDICE, "v": 0, "txt": "Any creature a spell targets (either side's) respawns instead, and the spell does nothing to it."},
	{"n": "Feedback", "c": BLUE, "cost": 2, "k": ENCHANTMENT, "fx": FX_CAST_PAIN, "v": 1, "txt": "Enemy loses 1 life whenever they cast."},
	# Black.
	{"n": "Drudge Skeletons", "c": BLACK, "cost": 2, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 8, "size": 0, "fx": FX_RETURNS, "v": 0, "types": ["Skeleton"], "txt": "1/1. Comes back once."},
	{"n": "Hymn to Tourach", "c": BLACK, "cost": 2, "k": SORCERY, "fx": FX_HYMN, "v": 2, "txt": "Enemy wizard loses 2 mana."},
	{"n": "Hypnotic Specter", "c": BLACK, "cost": 3, "k": CREATURE, "p": 2, "t": 2, "fly": true, "spd": 10, "size": 0, "fx": FX_DRAIN_MANA, "v": 0, "types": ["Specter"], "txt": "2/2. Flying. Hits drain 1 mana."},
	{"n": "Bad Moon", "c": BLACK, "cost": 2, "k": ENCHANTMENT, "fx": FX_BAD_MOON, "v": 0, "txt": "Your black creatures get +1/+1."},
	{"n": "Sengir Vampire", "c": BLACK, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": true, "spd": 9, "size": 1, "fx": FX_GROWS, "v": 0, "types": ["Vampire"], "txt": "4/4. Vampire. Flying. Each enemy creature it destroys in combat gives it +1/+1 for good."},
	{"n": "Terror", "c": BLACK, "cost": 2, "k": SORCERY, "fx": FX_TERROR, "v": 0, "txt": "Destroy nearest non-black enemy creature."},
	{"n": "Wall of Bone", "c": BLACK, "cost": 2, "k": CREATURE, "p": 1, "t": 4, "fly": false, "spd": 7, "size": 0, "fx": FX_RETURNS, "v": 0, "role": DEFENDER, "types": ["Wall"], "txt": "1/4. Defender. Comes back once."},
	{"n": "Soul Feast", "c": BLACK, "cost": 7, "k": SORCERY, "fx": FX_DRAIN, "v": 4, "txt": "Drain 4 from the enemy wizard: they lose 4 (no block, armor or shield stops it), you gain 4."},
	{"n": "Black Knight", "c": BLACK, "cost": 2, "k": CREATURE, "p": 2, "t": 2, "fly": false, "kw": KW_FIRST_STRIKE | KW_LIFESTEAL, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Knight"], "txt": "2/2. First strike, lifesteal."},
	{"n": "Pestilence", "c": BLACK, "cost": 4, "k": ENCHANTMENT, "fx": FX_PESTILENCE, "v": 120, "txt": "Every 2 s: 1 damage to every creature and wizard. Ends when no creatures are left."},
	{"n": "Unholy Strength", "c": BLACK, "cost": 1, "k": ENCHANTMENT, "fx": FX_UNHOLY, "v": 2, "amt": 2, "txt": "Your creatures get +2/+0."},
	{"n": "Drain Life", "c": BLACK, "cost": 2, "k": SORCERY, "fx": FX_DRAIN, "v": 2, "txt": "Enemy wizard loses 2 life. You gain 2."},
	{"n": "Vicious Hunger", "c": BLACK, "cost": 4, "k": SORCERY, "fx": FX_SPELL, "eff": "drain", "v": 2, "aim": T_ENEMY | T_CREATURE | T_CLOSEST, "txt": "Drain 2 from the closest enemy creature: it takes 2, you gain what it took."},
	{"n": "Dark Banishing", "c": BLACK, "cost": 5, "k": SORCERY, "fx": FX_TERROR, "v": 0, "txt": "Destroy the closest non-black enemy creature (it can't regenerate)."},
	{"n": "Plague Winds", "c": BLACK, "cost": 7, "k": SORCERY, "fx": FX_PLAGUE_WINDS, "v": 0, "txt": "Destroy every creature, both sides (no regenerating)."},
	{"n": "Carnophage", "c": BLACK, "cost": 2, "k": CREATURE, "p": 2, "t": 2, "fly": false, "spd": 10, "size": 0, "fx": FX_CARNOPHAGE, "v": 1, "types": ["Zombie"], "txt": "2/2. Each time it respawns, you lose 1 life (nothing stops it; not when first summoned)."},
	{"n": "Harbinger of Night", "c": BLACK, "cost": 3, "k": CREATURE, "p": 2, "t": 3, "fly": false, "spd": 9, "size": 0, "fx": FX_HARBINGER, "v": 180, "role": BACKLINE, "types": ["Spirit"], "txt": "2/3. Backliner. While it's in play, every 3 s every creature (itself too) gets a permanent -1/-1."},
	{"n": "Death's-Head Buzzard", "c": BLACK, "cost": 3, "k": CREATURE, "p": 2, "t": 1, "fly": true, "spd": 10, "size": 0, "fx": FX_DEATH_SHRINK, "v": 1, "deathrattle": true, "types": ["Bird"], "txt": "2/1. Bird. Flying. Deathrattle: when it dies, every creature gets -1/-1 until it respawns."},
	{"n": "Krovikan Vampire", "c": BLACK, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "spd": 10, "size": 1, "fx": FX_KROVIKAN, "v": 0, "types": ["Vampire"], "txt": "3/3. Vampire. A creature it kills dies as usual; the next time the vampire respawns, that creature is cast for free for you at its own portal (where its owner summoned it). It stays yours while the vampire lives: when the vampire dies, so does it."},
	{"n": "Juzam Djinn", "c": BLACK, "cost": 4, "k": CREATURE, "p": 5, "t": 5, "fly": false, "spd": 9, "size": 2, "fx": FX_CARNOPHAGE, "v": 1, "types": ["Djinn"], "txt": "5/5. Djinn. Each time it respawns, you lose 1 life (nothing stops it; not when first summoned)."},
	{"n": "Havoc Demon", "c": BLACK, "cost": 7, "k": CREATURE, "p": 5, "t": 5, "fly": true, "spd": 9, "size": 2, "fx": FX_DEATH_SHRINK, "v": 5, "deathrattle": true, "types": ["Demon"], "txt": "5/5. Demon. Flying. Deathrattle: when it dies, every creature gets -5/-5 until it respawns."},
	{"n": "Reaver Demon", "c": BLACK, "cost": 8, "k": CREATURE, "p": 6, "t": 6, "fly": true, "spd": 9, "size": 2, "fx": FX_REAVER, "v": 0, "types": ["Demon"], "txt": "6/6. Demon. Flying. When it's summoned (not on respawn), every non-black creature is destroyed."},
	{"n": "Liability", "c": BLACK, "cost": 4, "k": ENCHANTMENT, "fx": FX_LIABILITY, "v": 1, "txt": "Whenever a creature dies, its owner loses 1 life (both sides; nothing stops it)."},
	{"n": "No Mercy", "c": BLACK, "cost": 5, "k": ENCHANTMENT, "fx": FX_NO_MERCY, "v": 0, "txt": "Any creature that damages you is destroyed (not if you shielded the hit)."},
	{"n": "Hellfire", "c": BLACK, "cost": 6, "k": SORCERY, "fx": FX_HELLFIRE, "v": 3, "txt": "Destroy every non-black creature (both sides, no regenerating). You lose 3 life, +1 for each one destroyed."},
	{"n": "Infest", "c": BLACK, "cost": 4, "k": SORCERY, "fx": FX_INFEST, "v": 2, "txt": "Every creature (both sides) gets -2/-2 until it respawns. Any left with no toughness dies."},
	# Red.
	{"n": "Raging Goblin", "c": RED, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "kw": KW_HASTE, "spd": 13, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Goblin"], "txt": "1/1. Goblin. Haste."},
	{"n": "Death's Shadow", "c": BLACK, "cost": 1, "k": CREATURE, "p": 13, "t": 13, "fly": false, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "shadow": true, "types": ["Avatar"], "txt": "13/13, minus your life total from both (-X/-X, X = your life, always up to date). With 13 or more life it dies at once."},
	{"n": "Irencrag Feat", "c": RED, "cost": 4, "k": SORCERY, "fx": FX_IRENCRAG, "v": 7, "txt": "Your red mana goes up by 7 (no higher than your red maximum). For the next 5 s: you can cast only one more spell (any colour), your red mana doesn't refill and you can't pick up red crystals or shards (your other colours carry on as usual). After the 5 s, your red mana drops back to what you had when the Feat went off (if you have more)."},
	{"n": "Lightning Bolt", "c": RED, "cost": 1, "k": SORCERY, "fx": FX_BOLT, "v": 3, "txt": "3 damage to the first thing in front of you."},
	{"n": "Hill Giant", "c": RED, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "spd": 8, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Giant"], "txt": "3/3."},
	{"n": "Fervor", "c": RED, "cost": 4, "k": ENCHANTMENT, "fx": FX_FERVOR, "v": 0, "txt": "Your creatures have haste."},
	{"n": "Deus of Calamity", "c": RED, "cost": 5, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_TRAMPLE, "spd": 8, "size": 2, "fx": FX_CALAMITY, "v": 0, "hybrid": [RED, GREEN], "only": [MODE_SOUTH, MODE_NEW], "types": ["Avatar"], "txt": "6/6 trample. Costs 5 red or green (paid from whichever you have more of). Each time it damages the enemy wizard, one of their mana crystals is destroyed."},
	{"n": "Thrash", "c": RED, "cost": 2, "k": SORCERY, "fx": FX_THRASH, "v": 0, "hybrid": [RED, GREEN], "hidden": true, "txt": "2 red or green. Your creature closest to you deals damage equal to its power to the enemy's farthest target (a creature, or the wizard if they're farthest). You need a creature in play."},
	{"n": "Threat", "c": RED, "cost": 4, "k": SORCERY, "fx": FX_TOKEN, "v": 0, "pay": [[RED, 2], [GREEN, 2]], "token_card": "Beast", "hidden": true, "txt": "Gold: 2 red, 2 green. A 4/4 Beast token with trample comes into play (a token: it never goes to the graveyard)."},
	{"n": "Thrash / Threat", "c": RED, "cost": 2, "k": SORCERY, "fx": FX_NONE, "v": 0, "hybrid": [RED, GREEN], "multi": ["Thrash", "Threat"], "only": [MODE_SOUTH, MODE_NEW], "txt": "Two-way. With 2 red and 2 green to spend: Threat (a 4/4 trample Beast token). Otherwise, for 2 red or green: Thrash (your nearest creature deals its power to the enemy's farthest target)."},
	{"n": "Beast", "c": GREEN, "cost": 0, "k": CREATURE, "p": 4, "t": 4, "fly": false, "kw": KW_TRAMPLE, "spd": 8, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Beast"], "hidden": true, "token": true, "txt": "4/4 Beast token with trample."},
	{"n": "Deity of Scars", "c": BLACK, "cost": 5, "k": CREATURE, "p": 5, "t": 5, "fly": false, "kw": KW_TRAMPLE, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "hybrid": [GREEN, BLACK], "regen": 1, "regen_grow": 1, "only": [MODE_SOUTH, MODE_NEW], "types": ["Avatar"], "txt": "5/5 trample. Costs 5 green or black (paid from whichever you have more of). Regenerate: 1 green or black, 1 more each time it regenerates (1, 2, 3...), and every regenerate gives it +1/+1 for good."},
	{"n": "Demigod of Revenge", "c": BLACK, "cost": 5, "k": CREATURE, "p": 5, "t": 4, "fly": true, "kw": KW_HASTE, "spd": 10, "size": 1, "fx": FX_REVENGE, "v": 0, "hybrid": [BLACK, RED], "only": [MODE_SOUTH, MODE_NEW], "types": ["Avatar"], "txt": "5/4 flying, haste. Costs 5 black or red (paid from whichever you have more of). When you cast it, a Demigod of Revenge in your graveyard comes back into play with it. One that came back that way goes to your Remembrance pile if it dies again."},
	{"n": "Divinity of Pride", "c": WHITE, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": true, "kw": KW_LIFESTEAL, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "hybrid": [WHITE, BLACK], "pride": 15, "pride_buff": 4, "only": [MODE_SOUTH, MODE_NEW], "types": ["Avatar"], "txt": "4/4 flying, lifelink. Costs 5 white or black (any mix). While you have 15 or more life it gets +4/+4 (an 8/8)."},
	{"n": "Oversoul of Dusk", "c": GREEN, "cost": 5, "k": CREATURE, "p": 5, "t": 5, "fly": false, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "hybrid": [GREEN, WHITE], "protect": [BLUE, BLACK, RED], "only": [MODE_SOUTH, MODE_NEW], "types": ["Spirit"], "txt": "5/5. Costs 5 green or white (any mix). Protection from blue, black and red: spells and enchantments of those colours can't target, damage, destroy or shrink it."},
	{"n": "Nobilis of War", "c": RED, "cost": 5, "k": CREATURE, "p": 3, "t": 4, "fly": true, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "hybrid": [RED, WHITE], "nobilis": 2, "only": [MODE_SOUTH, MODE_NEW], "types": ["Avatar"], "txt": "3/4 flying. Costs 5 red or white (any mix). While it lives, your creatures on the enemy's half get +2/+0 (itself too)."},
	{"n": "World Ravager", "c": RED, "cost": 8, "k": CREATURE, "p": 10, "t": 10, "fly": false, "kw": KW_TRAMPLE, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "cost_dead": 5, "only": [MODE_SOUTH, MODE_NEW], "types": ["Ravager"], "txt": "10/10 trample. Once one of yours has died this duel, it costs only 5."},
	{"n": "Shivan Dragon", "c": RED, "cost": 6, "k": CREATURE, "p": 5, "t": 5, "fly": true, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "types": ["Dragon"], "txt": "5/5. Dragon. Flying."},
	{"n": "Pyroclasm", "c": RED, "cost": 2, "k": SORCERY, "fx": FX_PYROCLASM, "v": 2, "txt": "2 damage to every creature near you."},
	{"n": "Goblin Balloon Brigade", "c": RED, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": true, "spd": 11, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Goblin"], "txt": "1/1. Flying."},
	{"n": "Fireball", "c": RED, "cost": 4, "k": SORCERY, "fx": FX_FIREBALL, "v": 5, "aim": T_ENEMY | T_FARTHEST, "txt": "5 damage to the farthest enemy creature (else the wizard), 2 to all nearby."},
	{"n": "Wall of Fire", "c": RED, "cost": 2, "k": CREATURE, "p": 2, "t": 4, "fly": false, "spd": 7, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "types": ["Wall"], "txt": "2/4. Defender."},
	{"n": "Gratuitous Violence", "c": RED, "cost": 5, "k": ENCHANTMENT, "fx": FX_VIOLENCE, "v": 0, "txt": "Your creatures deal double damage (fights, hits, shots, Tephraderm's reflection)."},
	{"n": "Manabarbs", "c": RED, "cost": 2, "k": ENCHANTMENT, "fx": FX_CAST_PAIN, "v": 1, "txt": "Enemy loses 1 life whenever they cast."},
	{"n": "Shock", "c": RED, "cost": 1, "k": SORCERY, "fx": FX_BOLT, "v": 2, "txt": "2 damage to the first thing in front of you."},
	# Maraxus's deck (the user's list, card by card).
	{"n": "Goblin Hero", "c": RED, "cost": 2, "k": CREATURE, "p": 2, "t": 2, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Goblin"], "txt": "2/2. Goblin."},
	{"n": "Goblin Sky Raider", "c": RED, "cost": 3, "k": CREATURE, "p": 1, "t": 2, "fly": true, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Goblin"], "txt": "1/2. Goblin. Flying."},
	{"n": "Volcanic Dragon", "c": RED, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": true, "kw": KW_HASTE, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "types": ["Dragon"], "txt": "4/4. Dragon. Flying, haste."},
	{"n": "Goblin Arsonist", "c": RED, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_DEATH_FLAME, "v": 1, "deathrattle": true, "types": ["Goblin"], "txt": "1/1. Goblin. Deathrattle: when it dies, it casts Engulfing Flame from where it fell (1 damage to the closest enemy)."},
	{"n": "Foundry Street Goblin", "c": RED, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_FOUNDRY, "v": 1, "types": ["Goblin"], "txt": "1/1. Goblin. Whenever another red creature of yours is summoned, +1/+0 until it respawns."},
	# "renown": n: the first time it damages the enemy wizard it gets +n/+n for good (once only).
	{"n": "Akroan Sergeant", "c": RED, "cost": 3, "k": CREATURE, "p": 2, "t": 2, "fly": false, "kw": KW_FIRST_STRIKE, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "renown": 1, "types": ["Soldier"], "txt": "2/2. First strike. Renown 1: the first time it damages the enemy wizard, +1/+1 for good."},
	{"n": "Enthralling Victor", "c": RED, "cost": 4, "k": CREATURE, "p": 3, "t": 2, "fly": false, "spd": 10, "size": 1, "fx": FX_ENTHRALL, "v": 2, "types": ["Giant"], "txt": "3/2. When it's summoned: Threaten the closest enemy creature with 2 or less power (it fights for you until it respawns)."},
	{"n": "Skyraker Giant", "c": RED, "cost": 4, "k": CREATURE, "p": 4, "t": 3, "fly": false, "kw": KW_REACH, "spd": 9, "size": 2, "fx": FX_NONE, "v": 0, "types": ["Giant"], "txt": "4/3. Giant. Reach (it can fight flyers). An attacker."},
	# "legend_alt": a legendary creature; while it's in play its book slot casts that card instead.
	{"n": "Ember Maw", "c": RED, "cost": 4, "k": CREATURE, "p": 4, "t": 5, "fly": false, "spd": 9, "size": 1, "fx": FX_EMBER, "v": 1, "role": BACKLINE, "legend_alt": "Unruly Wilds", "types": ["Hellion"], "txt": "4/5. Legendary backliner. While it's in play, every red spell and creature (both sides) deals +1 damage. Its slot casts Unruly Wilds meanwhile."},
	{"n": "Unruly Wilds", "c": RED, "cost": 3, "k": SORCERY, "fx": FX_PLACE_CRYSTAL, "v": 0, "hidden": true, "txt": "Ember Maw's slot spell. A large red mana crystal appears just in front of you (an extra one: your usual crystals keep coming)."},
	{"n": "Scab-Clan Berserker", "c": RED, "cost": 3, "k": CREATURE, "p": 2, "t": 2, "fly": false, "kw": KW_HASTE, "spd": 10, "size": 0, "fx": FX_SCAB, "v": 2, "renown": 1, "types": ["Berserker"], "txt": "2/2. Haste. Renown 1. While it's in play, whoever casts a non-creature spell takes 2 (you too)."},
	{"n": "Subterranean Scout", "c": RED, "cost": 2, "k": CREATURE, "p": 2, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_SCOUT, "v": 2, "types": ["Goblin"], "txt": "2/1. Goblin. When it's summoned, your closest other creature with 2 or less power becomes unblockable until it respawns."},
	{"n": "Goblin King", "c": RED, "cost": 3, "k": CREATURE, "p": 2, "t": 2, "fly": false, "spd": 10, "size": 0, "fx": FX_GOBLIN_KING, "v": 0, "types": ["Goblin"], "txt": "2/2. Goblin. Every other Goblin gets +1/+1 while it's alive (Goblin Kings never get it)."},
	{"n": "Retromancer", "c": RED, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "spd": 10, "size": 1, "fx": FX_RETRO, "v": 3, "types": ["Viashino"], "txt": "3/3. Whenever a sorcery targets it, it deals 3 damage to that sorcery's caster (even you)."},
	{"n": "Magma Giant", "c": RED, "cost": 5, "k": CREATURE, "p": 5, "t": 5, "fly": false, "spd": 9, "size": 2, "fx": FX_MAGMA, "v": 2, "charge_from": 3, "types": ["Giant"], "txt": "5/5. When it's summoned, 2 damage to every creature (itself too) and both wizards. Plus South+: a charge spell from 3 red: it comes in X/X for X red, as high as your red goes (still 2 damage; the enemy wizard can guard it, its caster can't)."},
	{"n": "Tephraderm", "c": RED, "cost": 7, "k": CREATURE, "p": 4, "t": 5, "fly": false, "spd": 10, "size": 2, "fx": FX_REFLECT, "v": 0, "types": ["Beast"], "txt": "4/5. Whatever damages it takes that much damage back (a creature, or the caster of the spell)."},
	{"n": "Engulfing Flame", "c": RED, "cost": 1, "k": SORCERY, "fx": FX_FLAME, "v": 1, "aim": T_ENEMY | T_CLOSEST, "txt": "1 damage to the closest enemy, creature or wizard. No projectile: it just hits (a shield can block it)."},
	{"n": "Scorching Missile", "c": RED, "cost": 4, "k": SORCERY, "fx": FX_MISSILES, "v": 4, "aim": T_ENEMY | T_WIZARD, "txt": "A homing missile of 4 damage at the enemy wizard. Can't be dodged, only blocked (guarding halves it). Plus South+: a charge spell: X damage instead of 4: from 4 red, 2 more for every step you hold the button (always even)."},
	{"n": "Reckless Charge", "c": RED, "cost": 1, "k": SORCERY, "fx": FX_RECKLESS, "v": 3, "txt": "Your creature closest to you gets +3/+0 and haste and becomes an attacker until it respawns."},
	# Winds of Fate pool (colourless, costs 1-10; dealt by winds_deal, never in a colour's list):
	# the user's sorceries, creatures and enchantments.
	{"n": "Fate Sorcery 1", "c": COLORLESS, "cost": 1, "k": SORCERY, "fx": FX_BOLT, "v": 1, "aim": T_ENEMY | T_CREATURE | T_CLOSEST, "winds": true, "txt": "1 damage to the nearest enemy creature."},
	{"n": "Fate Sorcery 2", "c": COLORLESS, "cost": 2, "k": SORCERY, "fx": FX_ESHIELD, "v": 2, "winds": true, "txt": "Gain 2 aura (extra life above 20 that soaks up damage and slowly fades)."},
	{"n": "Fate Sorcery 3", "c": COLORLESS, "cost": 3, "k": SORCERY, "fx": FX_BOLT, "v": 3, "aim": T_ENEMY | T_CLOSEST, "winds": true, "txt": "3 damage to the nearest enemy."},
	{"n": "Fate Sorcery 4", "c": COLORLESS, "cost": 4, "k": SORCERY, "fx": FX_GAIN_CRYSTAL, "v": 0, "winds": true, "txt": "Gain a large mana crystal (+1 maximum and +1 mana)."},
	{"n": "Fate Sorcery 5", "c": COLORLESS, "cost": 5, "k": SORCERY, "fx": FX_BOLT, "v": 5, "aim": T_ENEMY | T_FARTHEST, "winds": true, "txt": "5 damage to the farthest enemy."},
	{"n": "Fate Sorcery 6", "c": COLORLESS, "cost": 6, "k": SORCERY, "fx": FX_GAIN_LIFE, "v": 4, "winds": true, "txt": "Heal yourself for 4."},
	{"n": "Fate Sorcery 7", "c": COLORLESS, "cost": 7, "k": SORCERY, "fx": FX_BOLT, "v": 2, "aim": T_ENEMY | T_ALL, "winds": true, "txt": "2 damage to every enemy (creatures and wizard)."},
	{"n": "Fate Sorcery 8", "c": COLORLESS, "cost": 8, "k": SORCERY, "fx": FX_WIND_CHANGE, "v": 0, "winds": true, "txt": "The wind changes now."},
	{"n": "Fate Sorcery 9", "c": COLORLESS, "cost": 9, "k": SORCERY, "fx": FX_WIND_FREEZE, "v": 1800, "winds": true, "txt": "The wind holds where it is for 30 s."},
	{"n": "Fate Sorcery 10", "c": COLORLESS, "cost": 10, "k": SORCERY, "fx": FX_CRYSTAL_BREAK, "v": 0, "winds": true, "txt": "Destroy the enemy's large mana crystal (a new one comes after its usual wait)."},
	# The seasons' Avatars (hidden: reached through a Winds card's second cast).
	{"n": "Warden of Spring", "c": COLORLESS, "cost": 7, "k": CREATURE, "p": 7, "t": 9, "fly": false, "kw": KW_REACH, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "role": DEFENDER, "unique": true, "elusive": true, "hidden": true, "types": ["Avatar"], "txt": "7/9. Legendary defender. Reach. After your Avatar of Spring, the Winds only offer this until it has been summoned and has died."},
	{"n": "Avatar of Spring", "c": COLORLESS, "cost": 10, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 2, "fx": FX_SPRING, "v": 1, "hidden": true, "types": ["Avatar"], "txt": "1/1, +1/+1 for each different creature you've summoned this duel. When it's summoned, it fires a 1-damage homing bolt at a random enemy (creature or wizard) for each point of power; they can't be blocked."},
	{"n": "Fate Creature 1", "c": COLORLESS, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "role": DEFENDER, "winds": true, "types": ["Construct"], "txt": "1/1. Defender."},
	{"n": "Fate Creature 2", "c": COLORLESS, "cost": 2, "k": CREATURE, "p": 2, "t": 2, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "role": ATTACKER, "winds": true, "types": ["Construct"], "txt": "2/2. Attacker."},
	{"n": "Fate Creature 3", "c": COLORLESS, "cost": 3, "k": CREATURE, "p": 3, "t": 3, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "role": ATTACKER, "winds": true, "types": ["Construct"], "txt": "3/3. Attacker."},
	{"n": "Fate Creature 4", "c": COLORLESS, "cost": 4, "k": CREATURE, "p": 4, "t": 4, "fly": false, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "winds": true, "types": ["Construct"], "txt": "4/4. Defender."},
	{"n": "Fate Creature 5", "c": COLORLESS, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": true, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "winds": true, "types": ["Construct"], "txt": "4/4. Defender, flying."},
	{"n": "Fate Creature 6", "c": COLORLESS, "cost": 6, "k": CREATURE, "p": 6, "t": 6, "fly": false, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "role": ATTACKER, "winds": true, "types": ["Construct"], "txt": "6/6. Attacker."},
	{"n": "Fate Creature 7", "c": COLORLESS, "cost": 7, "k": CREATURE, "p": 5, "t": 5, "fly": false, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "role": BACKLINE, "types": ["All"], "winds": true, "txt": "5/5. Backliner, every creature type."},
	{"n": "Fate Creature 8", "c": COLORLESS, "cost": 8, "k": CREATURE, "p": 6, "t": 6, "fly": true, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "role": ATTACKER, "winds": true, "types": ["Construct"], "txt": "6/6. Attacker, flying."},
	{"n": "Fate Creature 9", "c": COLORLESS, "cost": 9, "k": CREATURE, "p": 9, "t": 9, "fly": false, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "role": DEFENDER, "winds": true, "types": ["Construct"], "txt": "9/9. Defender."},
	{"n": "Fate Creature 10", "c": COLORLESS, "cost": 10, "k": CREATURE, "p": 10, "t": 10, "fly": false, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "role": ATTACKER, "winds": true, "types": ["Construct"], "txt": "10/10. Attacker."},
	# The user's Winds of Fate enchantments. Equipment (weapon / armor / shield) is worn; the rest stand
	# on a podium. Extra fields: "dur" (weapon breaks after that many hits), "armor" (wizard armor),
	# "slow" (wizard speed -10% each), "sorc_tax" (every sorcery costs that much more, both wizards),
	# "block_heal" (life per blocked hit), "dshield" (the wizard's next hit does nothing),
	# "kill_crystal" (a kill with it gives a large crystal), "lifesteal" (punches heal the wizard for
	# what they deal), "one_power" (all creatures' base power is 1).
	{"n": "Fate Enchantment 1", "c": COLORLESS, "cost": 1, "k": ENCHANTMENT, "fx": FX_WEAPON, "v": 1, "dur": 1, "winds": true, "txt": "Equip: sword, +1 damage. Breaks after 1 hit."},
	{"n": "Fate Enchantment 2", "c": COLORLESS, "cost": 2, "k": ENCHANTMENT, "fx": FX_NONE, "v": 0, "armor": 2, "slow": 1, "winds": true, "txt": "+2 armor, -1 speed (10% slower)."},
	{"n": "Fate Enchantment 3", "c": COLORLESS, "cost": 3, "k": ENCHANTMENT, "fx": FX_NONE, "v": 0, "sorc_tax": 1, "winds": true, "txt": "Every sorcery costs 1 more (both wizards)."},
	{"n": "Fate Enchantment 4", "c": COLORLESS, "cost": 4, "k": ENCHANTMENT, "fx": FX_SHIELD_ITEM, "v": 0, "block_heal": 1, "winds": true, "txt": "Equip: shield. +1 life each time you block a hit."},
	{"n": "Fate Enchantment 5", "c": COLORLESS, "cost": 5, "k": ENCHANTMENT, "fx": FX_ARMOR, "v": 2, "dshield": true, "winds": true, "txt": "Equip: armor, +2 armor, and a divine shield (your next hit does nothing)."},
	{"n": "Fate Enchantment 6", "c": COLORLESS, "cost": 6, "k": ENCHANTMENT, "fx": FX_WEAPON, "v": 0, "dur": 2, "lifesteal": 1, "winds": true, "txt": "Equip: weapon with lifesteal (your punches heal you for what they deal). Breaks after 2 hits."},
	{"n": "Fate Enchantment 7", "c": COLORLESS, "cost": 7, "k": ENCHANTMENT, "fx": FX_WEAPON, "v": 2, "kill_crystal": 1, "winds": true, "txt": "Equip: weapon, +2 damage. A kill with it gives you a large mana crystal."},
	{"n": "Fate Enchantment 8", "c": COLORLESS, "cost": 8, "k": ENCHANTMENT, "fx": FX_NONE, "v": 0, "one_power": 1, "winds": true, "txt": "All creatures have base power 1 (buffs still add on top)."},
	{"n": "Threaten", "c": RED, "cost": 4, "k": SORCERY, "fx": FX_THREATEN, "v": 0, "hidden": true, "txt": "Take the closest enemy creature until it respawns. It gets haste and attacks its owner."},
	{"n": "Insurrection", "c": RED, "cost": 8, "k": SORCERY, "fx": FX_INSURRECTION, "v": 0, "hidden": true, "txt": "Take every enemy creature until they respawn. They get haste and attack their owner."},
	{"n": "Threaten / Insurrection", "c": RED, "cost": 4, "k": SORCERY, "fx": FX_NONE, "v": 0, "multi": ["Threaten", "Insurrection"], "txt": "Multi-spell. 4-7 red: Threaten. 8+ red: Insurrection."},
	{"n": "Inferno", "c": RED, "cost": 6, "k": SORCERY, "fx": FX_INFERNO, "v": 6, "charge_from": 3, "txt": "6 damage to every creature and both wizards, yours too. Plus South+: a charge spell costing 3: X instead of 6, from 3 red up as long as you hold the button."},
	# Green.
	{"n": "Llanowar Elves", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 9, "size": 0, "fx": FX_MANA_ELF, "v": 300, "role": BACKLINE, "types": ["Elf"], "hidden": true, "txt": "1/1. Elf. Backliner: every 5 s drops a green mana shard in front of it."},
	{"n": "Tranquility", "c": GREEN, "cost": 4, "k": SORCERY, "fx": FX_TRANQUILITY, "v": 0, "txt": "Destroy every enchantment in play (not equipment)."},
	# Plus South+ (the user's, 2026-11-27): Tranquility as a legendary artifact, the Book of Tranquility
	# (SOUTH_PLUS_SWAP).
	{"n": "Book of Tranquility", "c": GREEN, "cost": 4, "k": ENCHANTMENT, "fx": FX_ARTIFACT, "v": 0, "dur": 2, "legend_alt": "Tranquility", "artifact": true, "breaks_into": "Tranquility Placeholder", "wear_guard": true, "wear_punch": true, "breaks_book": ["High King of Prosperity", "High King of Combat", "High King of Obsession", "High King of the Pact"], "only": [MODE_SOUTH_PLUS], "txt": "Legendary artifact (once a game), Plus South+ only. Lasts 2 (3 if it was enabled when cast): it loses 1 for each hit you take that gets through your guard, each hit you block, and each punch of yours that lands. While you have it on, its slot casts Tranquility (4: destroy every enchantment in play, not equipment), as often as you like. When it breaks, the four High Kings (of Prosperity, Combat, Obsession and the Pact) join your spell book's enchantment page (4 each, legendary), and its own slot becomes a placeholder."},
	{"n": "Tranquility Placeholder", "c": GREEN, "cost": 4, "k": SORCERY, "fx": FX_NONE, "v": 0, "hidden": true, "placeholder": true, "txt": "Placeholder: what the Book of Tranquility's slot becomes once it breaks (still to be designed). It can be enabled, but can't be cast yet."},
	{"n": "Grizzly Bears", "c": GREEN, "cost": 2, "k": CREATURE, "p": 2, "t": 3, "fly": false, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Beast"], "txt": "2/3. Beast."},
	{"n": "Wild Growth", "c": GREEN, "cost": 1, "k": ENCHANTMENT, "fx": FX_WILD_GROWTH, "v": 360, "txt": "+1 green mana every 6 s. Overgrown (your green line at its full maximum): it takes all your green mana instead and summons a random Winds of Fate creature that isn't in this duel's Winds, costing that much or less."},
	{"n": "Craw Wurm", "c": GREEN, "cost": 6, "k": CREATURE, "p": 6, "t": 4, "fly": false, "spd": 7, "size": 2, "fx": FX_NONE, "v": 0, "types": ["Wurm"], "txt": "6/4."},
	# A multi-spell: it comes out as the biggest form your green affords (2, 4 or 6), so casting the
	# small one means not sitting on mana.
	{"n": "Monstrous Growth +3", "c": GREEN, "cost": 2, "k": SORCERY, "fx": FX_GROWTH, "v": 3, "hidden": true, "txt": "Your creature closest to you gets +3/+3 until it respawns."},
	{"n": "Monstrous Growth +6", "c": GREEN, "cost": 4, "k": SORCERY, "fx": FX_GROWTH, "v": 6, "hidden": true, "txt": "Your creature closest to you gets +6/+6 until it respawns."},
	{"n": "Monstrous Growth +9", "c": GREEN, "cost": 6, "k": SORCERY, "fx": FX_GROWTH, "v": 9, "hidden": true, "txt": "Your creature closest to you gets +9/+9 until it respawns."},
	{"n": "Monstrous Growth +12", "c": GREEN, "cost": 8, "k": SORCERY, "fx": FX_GROWTH, "v": 12, "hidden": true, "txt": "Your creature closest to you gets +12/+12 until it respawns."},
	{"n": "Monstrous Growth +15", "c": GREEN, "cost": 10, "k": SORCERY, "fx": FX_GROWTH, "v": 15, "hidden": true, "txt": "Your creature closest to you gets +15/+15 until it respawns."},
	{"n": "Monstrous Growth +18", "c": GREEN, "cost": 12, "k": SORCERY, "fx": FX_GROWTH, "v": 18, "hidden": true, "txt": "Your creature closest to you gets +18/+18 until it respawns."},
	{"n": "Monstrous Growth", "c": GREEN, "cost": 2, "k": SORCERY, "fx": FX_NONE, "v": 0, "multi": ["Monstrous Growth +3", "Monstrous Growth +6", "Monstrous Growth +9", "Monstrous Growth +12", "Monstrous Growth +15", "Monstrous Growth +18"], "txt": "Multi-spell. 2-3 green: +3/+3. 4-5: +6/+6. 6-7: +9/+9. 8-9: +12/+12. 10-11: +15/+15. 12: +18/+18 (your closest creature, until it respawns)."},
	{"n": "Giant Growth", "c": GREEN, "cost": 2, "k": SORCERY, "fx": FX_GROWTH, "v": 3, "txt": "Your creature closest to you gets +3/+3 until it respawns."},
	{"n": "Giant Spider", "c": GREEN, "cost": 4, "k": CREATURE, "p": 2, "t": 4, "fly": false, "kw": KW_REACH, "spd": 7, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "types": ["Spider"], "txt": "2/4. Reach: fights flyers. Defender."},
	{"n": "Dwarven Knights", "c": GREEN, "cost": 4, "k": CREATURE, "p": 2, "t": 4, "fly": false, "kw": KW_REACH, "spd": 7, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "types": ["Dwarf"], "hidden": true, "txt": "2/4. Dwarf. Reach: fights flyers. Defender."},
	{"n": "Stream of Life", "c": GREEN, "cost": 2, "k": SORCERY, "fx": FX_GAIN_LIFE, "v": 5, "txt": "Gain 5 life."},
	{"n": "Ironroot Treefolk", "c": GREEN, "cost": 5, "k": CREATURE, "p": 3, "t": 5, "fly": false, "spd": 6, "size": 2, "fx": FX_NONE, "v": 0, "types": ["Treefolk"], "txt": "3/5."},
	{"n": "Hurricane", "c": GREEN, "cost": 3, "k": SORCERY, "fx": FX_HURRICANE, "v": 4, "txt": "4 damage to every flyer, 1 to each wizard."},
	{"n": "Regeneration", "c": GREEN, "cost": 2, "k": ENCHANTMENT, "fx": FX_REGEN, "v": 180, "txt": "Your creatures heal 1 every 3 s."},
	{"n": "Concordant Crossroads", "c": GREEN, "cost": 1, "k": ENCHANTMENT, "fx": FX_CROSSROADS, "v": 0, "txt": "Your creatures re-form at their portals at once."},
	# Test equipment (one of each slot). "dur": uses before it breaks; "absorb": armor soaks up to
	# that much of a hit; "nullify": a shield cancels a blocked hit completely. Each use costs 1.
	{"n": "Thornblade", "c": GREEN, "cost": 1, "k": ENCHANTMENT, "fx": FX_WEAPON, "v": 1, "dur": 2, "txt": "Equip: weapon, +1 punch damage. Each punch that hits uses 1 durability (2)."},
	{"n": "Barkhide Armor", "c": GREEN, "cost": 1, "k": ENCHANTMENT, "fx": FX_ARMOR, "v": 0, "absorb": 4, "dur": 2, "txt": "Equip: armor. When you're hit it soaks up to 4 of that hit and uses 1 durability (2)."},
	# Multani's cycle (Data.MULTANI_CYCLE, one book slot): Arm -> Hand -> Shoulder -> Arm... Each is a
	# legendary 3 green shield; casting one turns the slot to the next. "arm" / "hand" / "shoulder":
	# what each does (Sim.arm_count, Sim._respawn_grow and the Hand's grant, Sim.hurt_wizard).
	{"n": "Multani's Arm", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_SHIELD_ITEM, "v": 0, "arm": 1, "dur": 3, "txt": "Legendary shield (its slot then casts Multani's Hand). When it's cast it notes every card in both wizards' spell books (not the Winds); each comes off as its owner casts it. N = those left. A guarded hit loses N damage and N goes back at the creature that dealt it. Uses 1 durability per guarded hit (3)."},
	{"n": "Multani's Hand", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_SHIELD_ITEM, "v": 0, "hand": 1, "dur": 3, "hidden": true, "txt": "Legendary shield (its slot then casts Multani's Shoulder). Creatures that grow on respawn grow +2/+2 instead of +1/+1. A creature you summon while holding guard grows on respawn too, and the Hand uses 1 durability (3)."},
	{"n": "Multani's Shoulder", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_SHIELD_ITEM, "v": 0, "shoulder": 1, "dur": 3, "hidden": true, "txt": "Legendary shield (its slot then casts Multani's Arm again). A guarded hit gives you twice its damage (before guarding halves it) as green mana straight away, up to your maximum. Uses 1 durability per guarded hit (3)."},
	# "dwarf_arm": the Dwarves' legendary shield (name to come), like the first Multani's Arm: N = the
	# cards in both spell books not cast yet this duel, halved (Sim.dwarf_arm_count). Only a guarded
	# creature's hit counts: N off it, N back at the creature, 1 durability. Spells and punches it
	# guards don't trigger it and cost no durability. "legend" without "alt": once a game, no other side.
	{"n": "Dwarven Artifact", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_SHIELD_ITEM, "v": 0, "dwarf_arm": 1, "dur": 3, "legend": true, "artifact": true, "breaks_into": "Dwarven War Axe", "txt": "Legendary artifact shield (once a game). N = half (rounded down) the cards in both wizards' spell books (not the Winds) not cast yet. When you guard a creature's hit, it takes N off and deals N back to that creature, and uses 1 durability (3). Guarding spells or punches doesn't use it. An artifact: nothing that destroys enchantments touches it. When it breaks, its slot becomes Dwarven War Axe."},
	{"n": "Dwarven War Axe", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_WEAPON, "v": 3, "dur": 2, "artifact": true, "hidden": true, "txt": "Artifact weapon: your swings deal +3 damage. Breaks after 2 hits. (The Dwarven Artifact's slot casts it once the shield has broken.)"},
	{"n": "Oakheart Shield", "c": GREEN, "cost": 1, "k": ENCHANTMENT, "fx": FX_SHIELD_ITEM, "v": 0, "nullify": 1, "dur": 2, "txt": "Equip: shield. When you block a hit it cancels all of it and uses 1 durability (2)."},
	# Multani's deck (the user's list, card by card).
	# "elf_scaling": each Elf you summon while it's equipped raises the weapon's bonus to half that
	# Elf's base power, rounded up (if higher); "elf_mail": the same for armor, from half its
	# toughness; "wear_on_hit": durability goes when you're hit, not when you punch.
	{"n": "Silver Sword", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_WEAPON, "v": 0, "dur": 3, "elf_scaling": 1, "wear_on_hit": 1, "txt": "Equip: weapon, +0 punch damage. Each Elf you summon raises it to half that Elf's base power (rounded up), if higher. 3 durability, used when you're hit."},
	{"n": "Silver Mail", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_ARMOR, "v": 0, "dur": 3, "elf_mail": 1, "wear_on_hit": 1, "txt": "Equip: armor, takes 0 off each hit. Each Elf you summon raises it to half that Elf's toughness (rounded up), if higher. 3 durability, used when you're hit."},
	{"n": "Elven Archers", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "kw": KW_REACH | KW_FIRST_STRIKE, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "role": DEFENDER, "types": ["Elf"], "txt": "1/1. Elf. Defender with reach and first strike."},
	{"n": "Defiant Elf", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "kw": KW_TRAMPLE, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Elf"], "hidden": true, "txt": "1/1. Elf. Trample."},
	# "unique": a legendary form; while one is in play the card comes out as a smaller form instead.
	# Legendaries can be played once a game; "elusive" ones (Ezuri) again after they die.
	{"n": "Ezuri, Renegade Leader", "c": GREEN, "cost": 8, "k": CREATURE, "p": 2, "t": 2, "fly": false, "spd": 10, "size": 1, "fx": FX_RENEGADE, "v": 3, "unique": true, "elusive": true, "hidden": true, "types": ["Elf"], "txt": "2/2. Legendary Elf. When it's summoned and each time it respawns: your Elves, itself included, get +3/+3 and trample and attack until they respawn. While it's in play, another Elf of yours that dies regenerates for 1 green (not itself)."},
	{"n": "Defiant Elf / Ezuri, Renegade Leader", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "multi": ["Defiant Elf", "Ezuri, Renegade Leader"], "txt": "Multi-spell. 1-7 green: Defiant Elf (1/1 Elf, trample). 8+ green: Ezuri, Renegade Leader (legendary 2/2 that rallies your Elves; only one at a time)."},
	{"n": "Priestess of Titania", "c": GREEN, "cost": 3, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 9, "size": 0, "fx": FX_ELF_MANA, "v": 300, "role": BACKLINE, "hidden": true, "types": ["Elf", "Druid"], "txt": "1/1. Elf Druid. Backliner: every 5 s drops a mana shard in front of it for each of your other Elves in play (not Priestesses)."},
	# A multi-spell: one card, cast as the biggest of its forms you can afford.
	{"n": "Llanowar Elves / Priestess of Titania", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 9, "size": 0, "fx": FX_NONE, "v": 0, "multi": ["Llanowar Elves", "Priestess of Titania"], "txt": "Multi-spell. 1-2 green: Llanowar Elves. 3+ green: Priestess of Titania."},
	{"n": "Elvish Warrior", "c": GREEN, "cost": 2, "k": CREATURE, "p": 2, "t": 3, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Elf", "Warrior"], "txt": "2/3. Elf Warrior."},
	# Multani's Dwarves: copies of the Elf cards above. "tribe": the creature type a leader rallies
	# or a Foreman counts (Data.tribe; Elf when not given).
	{"n": "Exploring Dwarf", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "kw": KW_TRAMPLE, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Dwarf"], "hidden": true, "txt": "1/1. Dwarf. Trample."},
	{"n": "Invading King", "c": GREEN, "cost": 8, "k": CREATURE, "p": 2, "t": 2, "fly": false, "spd": 10, "size": 1, "fx": FX_RENEGADE, "v": 3, "tribe": "Dwarf", "unique": true, "elusive": true, "hidden": true, "types": ["Dwarf"], "txt": "2/2. Legendary Dwarf. When it's summoned and each time it respawns: your Dwarves, itself included, get +3/+3 and trample and attack until they respawn. While it's in play, another Dwarf of yours that dies regenerates for 1 green (not itself)."},
	{"n": "Exploring Dwarf / Invading King", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "multi": ["Exploring Dwarf", "Invading King"], "txt": "Multi-spell. 1-7 green: Exploring Dwarf (1/1 Dwarf, trample). 8+ green: Invading King (legendary 2/2 that rallies your Dwarves; only one at a time)."},
	{"n": "Apprentice Craftsman", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 9, "size": 0, "fx": FX_MANA_ELF, "v": 300, "role": BACKLINE, "types": ["Dwarf"], "hidden": true, "txt": "1/1. Dwarf. Backliner: every 5 s drops a green mana shard in front of it."},
	{"n": "Foreman Craftsman", "c": GREEN, "cost": 3, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 9, "size": 0, "fx": FX_ELF_MANA, "v": 300, "tribe": "Dwarf", "role": BACKLINE, "types": ["Dwarf"], "hidden": true, "txt": "1/1. Dwarf. Backliner: every 5 s drops a mana shard in front of it for each of your other Dwarves in play (not Foremen)."},
	{"n": "Apprentice Craftsman / Foreman Craftsman", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 9, "size": 0, "fx": FX_NONE, "v": 0, "multi": ["Apprentice Craftsman", "Foreman Craftsman"], "txt": "Multi-spell. 1-2 green: Apprentice Craftsman. 3+ green: Foreman Craftsman."},
	{"n": "Dwarvish Warrior", "c": GREEN, "cost": 2, "k": CREATURE, "p": 2, "t": 3, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Dwarf"], "txt": "2/3. Dwarf."},
	{"n": "Run Wild", "c": GREEN, "cost": 1, "k": SORCERY, "fx": FX_RUN_WILD, "v": REGEN_COST, "hidden": true, "txt": "Your creature closest to you gains trample and regenerate 2 and becomes an attacker until it respawns."},
	{"n": "Overrun", "c": GREEN, "cost": 6, "k": SORCERY, "fx": FX_OVERRUN, "v": 3, "hidden": true, "txt": "Your creatures get +3/+3 and trample, and become attackers, until they respawn."},
	# Flip cards: "flip" names the card its slot casts next time once this one is cast; casting that
	# one turns the slot back (Sim.slot_card, p["flipped"]). Both sides always cost the same.
	{"n": "Dwarvish Expansion", "c": GREEN, "cost": 1, "k": SORCERY, "fx": FX_RUN_WILD, "v": REGEN_COST, "flip": "Dwarvish Remembrance", "txt": "Your creature closest to you gains trample and regenerate 2 and becomes an attacker until it respawns. Then the slot flips to Dwarvish Remembrance."},
	{"n": "Dwarvish Remembrance", "c": GREEN, "cost": 1, "k": SORCERY, "fx": FX_REMEMBRANCE, "v": 1, "hidden": true, "txt": "The newest creature card in your graveyard goes to your Remembrance pile (out of the graveyard for good: graveyard cards can't touch it). Then the slot flips back to Dwarvish Expansion."},
	# "pp" / "pt": a FX_PUMP's +power / +toughness on your closest creature until it respawns.
	{"n": "Dwarvish Arm Day", "c": GREEN, "cost": 2, "k": SORCERY, "fx": FX_PUMP, "v": 0, "pp": 4, "pt": 0, "flip": "Dwarvish Leg Day", "txt": "Your creature closest to you gets +4/+0 until it respawns. Then the slot flips to Dwarvish Leg Day."},
	{"n": "Dwarvish Leg Day", "c": GREEN, "cost": 2, "k": SORCERY, "fx": FX_PUMP, "v": 0, "pp": 0, "pt": 4, "hidden": true, "txt": "Your creature closest to you gets +0/+4 until it respawns. Then the slot flips back to Dwarvish Arm Day."},
	{"n": "Dwarvish Mining", "c": GREEN, "cost": 3, "k": SORCERY, "fx": FX_PLACE_CRYSTAL, "v": 0, "flip": "Dwarvish Refining", "txt": "A large green mana crystal appears just in front of you (an extra one: your usual crystals keep coming). Then the slot flips to Dwarvish Refining."},
	{"n": "Dwarvish Refining", "c": GREEN, "cost": 3, "k": SORCERY, "fx": FX_NONE, "v": 0, "hidden": true, "txt": "To come (something with artifacts): does nothing yet. Then the slot flips back to Dwarvish Mining."},
	{"n": "Dwarven Podium", "c": GREEN, "cost": 4, "k": ENCHANTMENT, "fx": FX_DWARF_PODIUM, "v": 1, "page": SORCERY, "flip": "Dwarvish Tranquility", "deathrattle": true, "txt": "On a podium: your Dwarves get +1/+1. Deathrattle: when it\'s destroyed you gain life equal to the Dwarves you control. Then the slot flips to Dwarvish Tranquility."},
	{"n": "Dwarvish Tranquility", "c": GREEN, "cost": 4, "k": SORCERY, "fx": FX_DWARF_TRANQ, "v": 1, "hidden": true, "txt": "Destroy every enchantment in play (not equipment); you lose 1 life for each one destroyed. Castable with none in play. Then the slot flips back to Dwarven Podium."},
	{"n": "Run Wild / Overrun", "c": GREEN, "cost": 1, "k": SORCERY, "fx": FX_NONE, "v": 0, "multi": ["Run Wild", "Overrun"], "txt": "Multi-spell. 1-5 green: Run Wild. 6+ green: Overrun."},
	{"n": "Rushwood Elemental", "c": GREEN, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": false, "kw": KW_TRAMPLE, "spd": 8, "size": 2, "fx": FX_RESPAWN_GROW, "v": 0, "types": ["Elemental"], "txt": "4/4. Elemental. Trample. Permanent +1/+1 every time it respawns."},
	{"n": "Gorilla Chieftain", "c": GREEN, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "spd": 9, "size": 1, "fx": FX_NONE, "v": 0, "regen": 2, "types": ["Ape"], "hidden": true, "txt": "3/3. Ape. Regenerate 2: when it dies, pay 2 green to re-form at its portal."},
	{"n": "Ancient Silverback", "c": GREEN, "cost": 6, "k": CREATURE, "p": 6, "t": 5, "fly": false, "spd": 9, "size": 2, "fx": FX_NONE, "v": 0, "regen": 2, "types": ["Ape"], "hidden": true, "txt": "6/5. Ape. Regenerate 2: when it dies, pay 2 green to re-form at its portal."},
	{"n": "Gorilla Chieftain / Ancient Silverback", "c": GREEN, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "spd": 9, "size": 1, "fx": FX_NONE, "v": 0, "regen": 2, "types": ["Ape"], "multi": ["Gorilla Chieftain", "Ancient Silverback"], "txt": "Multi-spell. 4-5 green: Gorilla Chieftain (3/3). 6+ green: Ancient Silverback (6/5). Both Apes with regenerate 2."},
	{"n": "Rolling Boulder Elemental", "c": GREEN, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": false, "kw": KW_TRAMPLE, "spd": 8, "size": 2, "fx": FX_RESPAWN_GROW, "v": 0, "types": ["Elemental"], "hidden": true, "txt": "4/4. Elemental. Trample. Permanent +1/+1 every time it respawns."},
	{"n": "Cave Ogre Emissary", "c": GREEN, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "spd": 9, "size": 1, "fx": FX_NONE, "v": 0, "regen": 2, "types": ["Ogre"], "hidden": true, "txt": "3/3. Ogre. Regenerate 2: when it dies, pay 2 green to re-form at its portal."},
	{"n": "Ancient Cave Troll", "c": GREEN, "cost": 6, "k": CREATURE, "p": 6, "t": 5, "fly": false, "spd": 9, "size": 2, "fx": FX_NONE, "v": 0, "regen": 2, "types": ["Ogre"], "hidden": true, "txt": "6/5. Ogre. Regenerate 2: when it dies, pay 2 green to re-form at its portal."},
	{"n": "Cave Ogre Emissary / Ancient Cave Troll", "c": GREEN, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "spd": 9, "size": 1, "fx": FX_NONE, "v": 0, "regen": 2, "types": ["Ogre"], "multi": ["Cave Ogre Emissary", "Ancient Cave Troll"], "txt": "Multi-spell. 4-5 green: Cave Ogre Emissary (3/3). 6+ green: Ancient Cave Troll (6/5). Both Ogres with regenerate 2."},
	{"n": "Untamed Wilds", "c": GREEN, "cost": 3, "k": SORCERY, "fx": FX_PLACE_CRYSTAL, "v": 0, "txt": "A large green mana crystal appears just in front of you (an extra one: your usual crystals keep coming)."},
	{"n": "Living Hive", "c": GREEN, "cost": 7, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_TRAMPLE, "spd": 9, "size": 2, "fx": FX_HIVE, "v": 0, "types": ["Insect"], "token_card": "Insect", "txt": "6/6. Insect. Trample. When it damages the enemy wizard, a 1/1 Insect token appears behind its portal for each point of damage."},
	{"n": "Dwarvish Dragoon", "c": GREEN, "cost": 7, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_TRAMPLE | KW_REACH, "spd": 9, "size": 2, "fx": FX_HIVE, "v": 0, "types": ["Dwarf"], "token_card": "Dwarven Cavalry", "hidden": true, "txt": "6/6. Dwarf. Trample, reach. When it damages the enemy wizard, a 1/1 Dwarven Cavalry token appears behind its portal for each point of damage."},
	{"n": "Dwarven Knights / Dwarvish Dragoon", "c": GREEN, "cost": 4, "k": CREATURE, "p": 2, "t": 4, "fly": false, "spd": 7, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Dwarf"], "multi": ["Dwarven Knights", "Dwarvish Dragoon"], "txt": "Multi-spell. 4-6 green: Dwarven Knights (2/4 reach defender). 7+ green: Dwarvish Dragoon (6/6 trample; Dwarven Cavalry tokens when it hits the wizard)."},
	# A token: made by another card, never in a book; drops no mana shards when it dies.
	# "remembered": when it dies it goes to its owner's Remembrance pile (tokens otherwise leave nothing).
	{"n": "Insect", "c": GREEN, "cost": 0, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Insect"], "hidden": true, "token": true, "txt": "1/1 Insect token."},
	{"n": "Dwarven Cavalry", "c": GREEN, "cost": 0, "k": CREATURE, "p": 1, "t": 1, "fly": false, "kw": KW_REACH, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Dwarf"], "hidden": true, "token": true, "remembered": true, "txt": "1/1 Dwarf token with reach. When it dies it goes to your Remembrance pile."},
	{"n": "Biorhythm", "c": GREEN, "cost": 9, "k": SORCERY, "fx": FX_BIORHYTHM, "v": 0, "txt": "Each wizard's life becomes the number of creatures they control (0 creatures: 0 life)."},
	# "behind": [n, cost]: it costs `cost` instead while the enemy has n or more creatures more than you.
	{"n": "Avatar of Might", "c": GREEN, "cost": 7, "k": CREATURE, "p": 8, "t": 8, "fly": false, "kw": KW_TRAMPLE, "spd": 9, "size": 2, "fx": FX_NONE, "v": 0, "behind": [4, 2], "types": ["Avatar"], "txt": "8/8. Avatar. Trample. Costs 2 while the enemy has 4 or more creatures more than you."},
	{"n": "Element of Honor", "c": GREEN, "cost": 7, "k": CREATURE, "p": 8, "t": 8, "fly": false, "kw": KW_TRAMPLE, "spd": 9, "size": 2, "fx": FX_NONE, "v": 0, "behind": [4, 2], "types": ["Elemental"], "hidden": true, "txt": "8/8. Elemental. Trample. Costs 2 while the enemy has 4 or more creatures more than you."},
	# "low_form": a form cast only below the multi-spell's own forms, at its cheaper "behind" price
	# (Sim._form): Element of Honor at 2-4 green while the enemy has 4+ creatures more than you.
	{"n": "Rolling Boulder Elemental / Element of Honor", "c": GREEN, "cost": 5, "k": CREATURE, "p": 4, "t": 4, "fly": false, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "types": ["Elemental"], "multi": ["Rolling Boulder Elemental"], "low_form": "Element of Honor", "txt": "Multi-spell. 5+ green: Rolling Boulder Elemental (4/4 trample, +1/+1 every respawn). While the enemy has 4 or more creatures more than you, 2-4 green: Element of Honor (8/8 trample) for 2."},
	# Legendary-making enchantments. "king": while one of these is on a podium (and the king isn't on the
	# board), its book slot casts that creature instead; while the king lives it casts this again.
	{"n": "Elvish Prosperity", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_PROSPERITY, "v": 1, "king": "King of Prosperity", "txt": "While it's in play you have +1 maximum green mana. While one is on a podium, this slot casts King of Prosperity (until he dies)."},
	{"n": "King of Prosperity", "c": GREEN, "cost": 3, "k": CREATURE, "p": 1, "t": 1, "fly": false, "kw": KW_REACH, "spd": 10, "size": 0, "fx": FX_KING_PROSPERITY, "v": 0, "role": DEFENDER, "unique": true, "elusive": true, "hidden": true, "types": ["Elf"], "txt": "1/X legendary Elf defender with reach: X is your other Elves in play - 3 + your Elvish Prosperities when he's cast (at least 1, no cap). Each round he deals his damage in a fight, he drops mana shards behind him equal to his health left."},
	{"n": "Elvish Tranquility", "c": GREEN, "cost": 4, "k": ENCHANTMENT, "fx": FX_ELF_TRANQ, "v": 0, "king": "King of Tranquility", "txt": "Also takes up one of the enemy's podiums while it's in play (a free one, else it destroys their oldest enchantment); they can't cast anything onto that podium. While one is on a podium, this slot casts King of Tranquility (until he dies)."},
	{"n": "King of Tranquility", "c": GREEN, "cost": 4, "k": CREATURE, "p": 1, "t": 1, "fly": false, "kw": KW_REACH, "spd": 10, "size": 0, "fx": FX_KING_TRANQ, "v": 0, "role": DEFENDER, "unique": true, "elusive": true, "hidden": true, "types": ["Elf"], "txt": "X/1 legendary Elf defender with reach: X is your other Elves in play - 3 + your Elvish Tranquilities when he's cast (at least 1). Sorcery damage to him is 0."},
	{"n": "Elvish Obsession", "c": GREEN, "cost": 3, "k": ENCHANTMENT, "fx": FX_OBSESSION, "v": 1, "king": "King of Obsession", "txt": "Your Elves get +1/+1 to their base power and toughness while it's in play. While one is on a podium, this slot casts King of Obsession (until he dies)."},
	{"n": "King of Obsession", "c": GREEN, "cost": 3, "k": CREATURE, "p": 1, "t": 1, "fly": false, "kw": KW_REACH, "spd": 10, "size": 0, "fx": FX_KING_OBSESSION, "v": 0, "role": DEFENDER, "unique": true, "elusive": true, "hidden": true, "types": ["Elf"], "txt": "X/Y legendary Elf defender with reach: X is your highest-power Elf's power - 3 + your Elvish Obsessions, Y the same from your highest-toughness Elf, when he's cast (at least 1). While he's in play your other Elves get +1/+1 to their base, like another Elvish Obsession; Obsessions don't pump him."},
	# The Avatar of Elves' cycle (Sim._avatar_slot): her slot casts her, then Elvish Memory; once she has
	# died, each Memory you cast deals one random shard (one not cast yet) into the slot while it
	# lives; when Memory dies with all four shards cast, the slot is the Avatar again.
	{"n": "Avatar of Elves", "c": GREEN, "cost": 8, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 2, "fx": FX_ELF_AVATAR, "v": 1, "unique": true, "elusive": true, "types": ["Elf"], "txt": "1/1 legendary Elf Avatar: +1/+1 for each different Elf card in your graveyard (died this duel), +2/+2 for each different King there. When she's summoned she fires a 1-damage bolt per point of power at random enemies. Her slot then casts Elvish Memory; when she dies she splits into four shards."},
	{"n": "Elvish Memory", "c": GREEN, "cost": 8, "k": CREATURE, "p": 6, "t": 6, "fly": true, "spd": 10, "size": 1, "fx": FX_ELF_MEMORY, "v": 0, "role": DEFENDER, "unique": true, "elusive": true, "hidden": true, "types": ["Elf"], "txt": "6/6 legendary flying Elf defender. Casting it deals a random Avatar shard into its slot (once the Avatar has died; castable while it lives). When it dies with all four shards cast, the slot is Avatar of Elves again."},
	{"n": "Shard of the Body", "c": GREEN, "cost": 5, "k": CREATURE, "p": 7, "t": 9, "fly": false, "kw": KW_REACH | KW_PROVOKE, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "hidden": true, "avatar_shard": true, "types": ["Avatar"], "txt": "7/9 defender with reach and provoke (enemy creatures go for it instead of your wizard). An Avatar shard."},
	{"n": "Shard of the Scream", "c": GREEN, "cost": 5, "k": SORCERY, "fx": FX_SCREAM, "v": 3, "hidden": true, "avatar_shard": true, "txt": "3 damage to every creature that isn't an Elf, both sides (not wizards). An Avatar shard."},
	{"n": "Shard of Despair", "c": GREEN, "cost": 5, "k": SORCERY, "fx": FX_DESPAIR, "v": 7, "hidden": true, "avatar_shard": true, "txt": "The enemy wizard loses up to 7 mana (the fullest lines first). An Avatar shard."},
	{"n": "Shard of Hate", "c": GREEN, "cost": 5, "k": SORCERY, "fx": FX_HATE, "v": 0, "hidden": true, "avatar_shard": true, "txt": "Destroys every enemy enchantment (not their equipment). An Avatar shard."},
	{"n": "Avatar Reconstituted", "c": GREEN, "cost": 1, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_TRAMPLE, "regen": 3, "spd": 10, "size": 2, "fx": FX_RECONSTITUTED, "v": 1, "unique": true, "hidden": true, "types": ["Elf"], "txt": "6/6 legendary Elf Avatar with trample and regenerate 3 (neither can be taken away). +1/+1 for each different Elf card you've summoned this duel (+2/+2 for a King). Summoned and each time it respawns: a 1-damage bolt per point of power at random enemies. When it arrives every enchantment on both sides is destroyed, and none can be cast while it's in play (equipment can). Your other Elves get +1/+1 and you get +1 maximum green mana. If it dies, you lose."},
	# Plus South+ (the user's, 2026-11-27): the Dwarves' copies of the Elf cards above ("tribe": Dwarf;
	# SOUTH_PLUS_SWAP puts them in for the Elf ones there).
	{"n": "High King of Prosperity", "c": GREEN, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "kw": KW_REACH | KW_LIFESTEAL, "spd": 10, "size": 0, "fx": FX_KING_PROSPERITY, "v": 0, "role": DEFENDER, "unique": true, "high_king": true, "no_shards": true, "overflow": [GREEN, WHITE], "hidden": true, "types": ["Dwarf", "High King", "Ghost"], "tribe": "Dwarf", "only": [MODE_SOUTH_PLUS], "txt": "3/X legendary Dwarven High King Ghost defender with reach: X is your other Dwarves in play - 3 when he comes into play (at least 3, no cap). Lifelink: the damage he deals heals you; anything past 20 life refills your green mana first, then white. Legendary: once a game (when he dies, he's gone). While he's in play he puts a throne on one of the enemy's podiums and one of yours (a free one, else that side's oldest enchantment is destroyed for it); nothing can go on them while he lives. One of the four High Kings that join your spell book's enchantment page when the Book of Tranquility breaks."},
	{"n": "High King of Combat", "c": GREEN, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "kw": KW_REACH, "spd": 10, "size": 0, "fx": FX_KING_TRANQ, "v": 0, "role": DEFENDER, "unique": true, "high_king": true, "hidden": true, "types": ["Dwarf", "High King", "Ghost"], "tribe": "Dwarf", "only": [MODE_SOUTH_PLUS], "txt": "X/3 legendary Dwarven High King Ghost defender with reach: X is your other Dwarves in play - 3 when he comes into play (at least 3). Sorcery damage to him is 0. Legendary: once a game (when he dies, he's gone). While he's in play he puts a throne on one of the enemy's podiums and one of yours (a free one, else that side's oldest enchantment is destroyed for it); nothing can go on them while he lives. One of the four High Kings that join your spell book's enchantment page when the Book of Tranquility breaks."},
	{"n": "High King of Obsession", "c": GREEN, "cost": 4, "k": CREATURE, "p": 3, "t": 3, "fly": false, "kw": KW_REACH, "spd": 10, "size": 0, "fx": FX_KING_OBSESSION, "v": 0, "role": DEFENDER, "unique": true, "high_king": true, "hidden": true, "types": ["Dwarf", "High King", "Ghost"], "tribe": "Dwarf", "only": [MODE_SOUTH_PLUS], "txt": "X/Y legendary Dwarven High King Ghost defender with reach: X is your highest-power Dwarf's power - 3, Y the same from your highest-toughness Dwarf, when he comes into play (at least 3). While he's in play your other Dwarves get +1/+1 to their base. Legendary: once a game (when he dies, he's gone). While he's in play he puts a throne on one of the enemy's podiums and one of yours (a free one, else that side's oldest enchantment is destroyed for it); nothing can go on them while he lives. One of the four High Kings that join your spell book's enchantment page when the Book of Tranquility breaks."},
	{"n": "High King of the Pact", "c": GREEN, "cost": 4, "k": CREATURE, "p": 8, "t": 8, "fly": false, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "regen": 2, "respawn_ctr": -1, "unique": true, "high_king": true, "tribe": "Ogre", "lord": 1, "lord_tribes": ["Ogre", "Dwarf"], "lord_self": true, "hidden": true, "types": ["Ogre", "High King"], "breaks_into": "High King of Memory", "only": [MODE_SOUTH_PLUS], "txt": "8/8 legendary Ogre High King. While it's in play every Ogre and Dwarf of yours, itself included, gets +1/+1. Regenerate 2 (pay 2 green when it dies to re-form at its portal). Each time it respawns or regenerates it gets a -1/-1 counter, for good. While it's in play it puts a throne on one of the enemy's podiums and one of yours. When it dies for good, its slot becomes High King of Memory. One of the four High Kings that join your enchantment page when the Book of Tranquility breaks."},
	{"n": "High King of Memory", "c": GREEN, "cost": 12, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_REACH, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "role": DEFENDER, "unique": true, "elusive": true, "high_king": true, "legend_discount": 2, "memory_rattle": true, "hidden": true, "types": ["Spirit"], "only": [MODE_SOUTH_PLUS], "txt": "6/6 legendary Spirit defender with reach. While it's in play it puts a throne on one of the enemy's podiums and one of yours. Costs 12, 2 less for each different legendary creature of yours that has died this duel (High King of the Pact's death makes it 10; with the three other High Kings dead too, 4). Deathrattle: when it dies, everything starts over from the Book of Tranquility: the Book is whole and castable again, and the High Kings leave your enchantment page until it breaks again."},
	{"n": "High King of Grudges", "c": GREEN, "cost": 8, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_REACH | KW_PROVOKE, "role": DEFENDER, "no_bolts": true, "spd": 10, "size": 2, "fx": FX_ELF_AVATAR, "v": 1, "unique": true, "high_king": true, "page": SORCERY, "grudge_cycle": true, "blank": "Grudges Placeholder", "types": ["Dwarf"], "tribe": "Dwarf", "grudge": 2, "hybrid": [GREEN, RED], "only": [MODE_SOUTH_PLUS], "memories": true, "shards": ["Body Grudge", "Scream Grudge", "Despair Grudge", "Hate Grudge"], "txt": "Sits on the sorcery page. Its slot shows one of its four Grudges (Body, Scream, Despair, Hate) at random; each one cast (once each) turns it to another random one, and when the fourth is cast High King of Grudges comes into play on his own (never cast): a 6/6 legendary Dwarf defender with reach and provoke (enemy creatures go for him instead of your wizard), +1/+1 for each different Dwarf card in your graveyard (died this duel; each Thane, and a High King of Grudges that died before, counts +2/+2) and +1/+1 for each Body Grudge cast before him. While he's in play he puts a throne on one of the enemy's podiums and one of yours. While he's out the slot is blank; when he dies it starts over with the four Grudges in a new random order."},
	{"n": "Scream Grudge", "c": GREEN, "cost": 5, "k": SORCERY, "fx": FX_SCREAM, "v": 3, "hidden": true, "avatar_shard": true, "grudge_memory": true, "hybrid": [GREEN, RED], "tribe": "Dwarf", "only": [MODE_SOUTH_PLUS], "txt": "Costs 5 green or red (any mix). 3 damage to every creature that isn't an Dwarf, both sides (not wizards). A Grudge in High King of Grudges' slot (once each; after all four, the High King comes)."},
	{"n": "Body Grudge", "c": GREEN, "cost": 5, "k": CREATURE, "p": 7, "t": 9, "fly": false, "kw": KW_REACH | KW_PROVOKE, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "hidden": true, "avatar_shard": true, "grudge_memory": true, "hybrid": [GREEN, RED], "types": ["Avatar"], "tribe": "Dwarf", "grudge_next": 1, "only": [MODE_SOUTH_PLUS], "txt": "Costs 5 green or red (any mix). 7/9 defender with reach and provoke (enemy creatures go for it instead of your wizard). The next High King of Grudges gets +1/+1. A Grudge in High King of Grudges' slot (once each; after all four, the High King comes)."},
	{"n": "Despair Grudge", "c": GREEN, "cost": 5, "k": SORCERY, "fx": FX_NONE, "v": 0, "next_tax": [SORCERY, 4], "hidden": true, "avatar_shard": true, "grudge_memory": true, "hybrid": [GREEN, RED], "tribe": "Dwarf", "only": [MODE_SOUTH_PLUS], "txt": "Costs 5 green or red (any mix). The next sorcery the enemy casts costs 4 more. A Grudge in High King of Grudges' slot (once each; after all four, the High King comes)."},
	{"n": "Hate Grudge", "c": GREEN, "cost": 5, "k": SORCERY, "fx": FX_NONE, "v": 0, "next_tax": [CREATURE, 4], "hidden": true, "avatar_shard": true, "grudge_memory": true, "hybrid": [GREEN, RED], "tribe": "Dwarf", "only": [MODE_SOUTH_PLUS], "txt": "Costs 5 green or red (any mix). The next creature the enemy casts costs 4 more. A Grudge in High King of Grudges' slot (once each; after all four, the High King comes)."},
	# Plus South+ Avatar of Spring (the user's, 2026-11-27; the colourless Winds one stays as it is): the
	# first three-way either-colour card. Counters from Sim.spring_count, then the old Grudges bolts; when it
	# dies its slot is Spring Caller ("breaks_into"), and when that dies it's the Avatar again ("mends").
	{"n": "Avatar of Spring", "c": GREEN, "cost": 10, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 2, "fx": FX_NONE, "v": 0, "spring_avatar": true, "unique": true, "elusive": true, "hybrid": [WHITE, RED, GREEN], "breaks_into": "Spring Caller", "types": ["Avatar"], "only": [MODE_SOUTH_PLUS], "txt": "Costs 10 white, red or green (any mix). 1/1 legendary Avatar (only one in play at a time, either side; it can come back after Spring Caller). When it's summoned it gets a +1/+1 counter for each type among the cards in both graveyards (sorcery, enchantment, and each different creature type: Goblin, Elf, Dwarf...; Spring Caller counts both of its types), then fires a 1-damage homing bolt at a random enemy (creature or wizard) for each point of power; they can't be blocked. When it dies its slot becomes Spring Caller."},
	{"n": "Spring Caller", "c": GREEN, "cost": 8, "k": CREATURE, "p": 7, "t": 9, "fly": false, "kw": KW_REACH, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "role": DEFENDER, "hybrid": [WHITE, RED, GREEN], "mends": true, "all_types": true, "hidden": true, "types": ["Dryad", "Springkin"], "only": [MODE_SOUTH_PLUS], "txt": "Costs 8 white, red or green (any mix). 7/9 Dryad Springkin defender with reach. In Avatar of Spring's slot once the Avatar has died. In a graveyard it counts as two new types for the next Avatar of Spring (+2). When it dies the slot is Avatar of Spring again."},
	{"n": "Grudges Placeholder", "c": GREEN, "cost": 8, "k": SORCERY, "fx": FX_NONE, "v": 0, "hidden": true, "placeholder": true, "only": [MODE_SOUTH_PLUS], "txt": "Blank: High King of Grudges is out. When he dies the slot starts over with his four Grudges."},
	# Plus South+ Giants (the user's, 2026-11-27; name to come): cost 12, 1 less for each different
	# creature type you've cast this duel ("giant", Sim._cost_mod, p["cast_types"]). All 8/8.
	{"n": "Green Giant", "c": GREEN, "cost": 12, "k": CREATURE, "p": 8, "t": 8, "fly": false, "spd": 8, "size": 2, "fx": FX_NONE, "v": 0, "giant": true, "types": ["Giant"], "only": [MODE_SOUTH_PLUS], "txt": "8/8 Giant. Costs 12, 1 less for each different creature type among the creatures you've cast this duel (Elf, Dwarf, Spider...; every type on a card counts; at least 1). Casting a Giant starts the count again, from its own type (so the next costs 11)."},
	{"n": "Essence Warden", "c": GREEN, "cost": 2, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "role": BACKLINE, "warden_life": 1, "types": ["Elf", "Shaman"], "only": [MODE_SOUTH_PLUS], "txt": "1/1 Elf Shaman. Backliner. While it's in play, whenever another creature comes into play (either side's, tokens too), you gain 1 life."},
	# Shapeshifter (the user's, 2026-11-27): every creature type at once (Data.has_type), and always a new
	# one: each cast counts for a Giant, each one in a graveyard for Tarmogoyf.
	{"n": "Changeling Realm Walker", "c": GREEN, "cost": 3, "k": CREATURE, "p": 2, "t": 3, "fly": false, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Shapeshifter"], "only": [MODE_SOUTH_PLUS], "txt": "2/3 Shapeshifter: it's every creature type at once (an Elf, a Dwarf, a Goblin...), so everything for a type works for it (and Scream Grudge spares it). It always counts as a type of its own: each one you cast makes Green Giant 1 cheaper, and each one in a graveyard is +1 for Tarmogoyf. It's also every colour when that helps it (Bad Moon, red sources hitting harder) and no colour when that would hurt it (non-black creatures being destroyed, Terror)."},
	# Plus South+ Thanes (the user's names, 2026-11-27): the Dwarf set's Kings / upgrades renamed, copies.
	{"n": "Invading Thane", "c": GREEN, "cost": 8, "k": CREATURE, "p": 2, "t": 2, "fly": false, "spd": 10, "size": 1, "fx": FX_RENEGADE, "v": 3, "tribe": "Dwarf", "unique": true, "elusive": true, "hidden": true, "types": ["Dwarf"], "grudge": 2, "only": [MODE_SOUTH_PLUS], "txt": "2/2. Legendary Dwarf. When it's summoned and each time it respawns: your Dwarves, itself included, get +3/+3 and trample and attack until they respawn. While it's in play, another Dwarf of yours that dies regenerates for 1 green (not itself)."},
	{"n": "Exploring Dwarf / Invading Thane", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 1, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "multi": ["Exploring Dwarf", "Invading Thane"], "only": [MODE_SOUTH_PLUS], "txt": "Multi-spell. 1-7 green: Exploring Dwarf (1/1 Dwarf, trample). 8+ green: Invading Thane (legendary 2/2 that rallies your Dwarves; only one at a time)."},
	{"n": "Dwarven Knight", "c": GREEN, "cost": 4, "k": CREATURE, "p": 2, "t": 4, "fly": false, "kw": KW_REACH, "spd": 7, "size": 1, "fx": FX_NONE, "v": 0, "role": DEFENDER, "types": ["Dwarf"], "hidden": true, "only": [MODE_SOUTH_PLUS], "txt": "2/4. Dwarf. Reach: fights flyers. Defender."},
	{"n": "Thane of Knights", "c": GREEN, "cost": 7, "k": CREATURE, "p": 6, "t": 6, "fly": false, "kw": KW_TRAMPLE | KW_REACH, "spd": 9, "size": 2, "fx": FX_HIVE, "v": 0, "types": ["Dwarf"], "token_card": "Dwarven Cavalry", "hidden": true, "grudge": 2, "only": [MODE_SOUTH_PLUS], "txt": "6/6. Dwarf. Trample, reach. When it damages the enemy wizard, a 1/1 Dwarven Cavalry token appears behind its portal for each point of damage."},
	{"n": "Dwarven Knight / Thane of Knights", "c": GREEN, "cost": 4, "k": CREATURE, "p": 2, "t": 4, "fly": false, "spd": 7, "size": 1, "fx": FX_NONE, "v": 0, "types": ["Dwarf"], "multi": ["Dwarven Knight", "Thane of Knights"], "only": [MODE_SOUTH_PLUS], "txt": "Multi-spell. 4-6 green: Dwarven Knight (2/4 reach defender). 7+ green: Thane of Knights (6/6 trample; Dwarven Cavalry tokens when it hits the wizard)."},
	{"n": "Thane of Training", "c": GREEN, "cost": 6, "k": CREATURE, "p": 5, "t": 5, "fly": false, "spd": 10, "size": 1, "fx": FX_NONE, "v": 0, "tribe": "Dwarf", "double_next": 1, "unique": true, "hidden": true, "types": ["Dwarf"], "grudge": 2, "only": [MODE_SOUTH_PLUS], "txt": "5/5. Legendary Dwarf. When he comes into play, the next Dwarf you summon comes in with +3/+3 (three +1/+1 counters, for good)."},
	{"n": "Dwarvish Warrior / Thane of Training", "c": GREEN, "cost": 2, "k": CREATURE, "p": 2, "t": 3, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Dwarf"], "multi": ["Dwarvish Warrior", "Thane of Training"], "only": [MODE_SOUTH_PLUS], "txt": "Multi-spell. 2-5 green: Dwarvish Warrior (2/3 Dwarf). 6+ green: Thane of Training (legendary 5/5; the next Dwarf you summon comes in with +3/+3)."},
	# "x_cost": it takes all the mana of its colour (at least "cost"); X is what was paid (Sim._start_cast).
	{"n": "Forbidden Focus", "c": GREEN, "cost": 1, "k": SORCERY, "fx": FX_FOCUS, "v": 0, "x_cost": true, "txt": "Uses all your green mana (X): your nearest creature gets +X/+X until it dies. Doesn't stack: it replaces a smaller Focus; a creature whose Focus is as big or bigger is skipped for the next nearest. With nobody left it fizzles."},
	{"n": "Forced Return", "c": GREEN, "cost": 1, "k": SORCERY, "fx": FX_FORCE_RESPAWN, "v": 0, "aim": T_ENEMY | T_CREATURE | T_CLOSEST, "txt": "The nearest enemy creature vanishes and re-forms at its portal, losing everything it had until it respawns. For each point of its power, the top (most recent) card of your graveyard is removed."},
	{"n": "Woodland Druid", "c": GREEN, "cost": 1, "k": CREATURE, "p": 1, "t": 2, "fly": false, "spd": 10, "size": 0, "fx": FX_NONE, "v": 0, "types": ["Human"], "dies_on_respawn": true, "txt": "1/2. Human. When it would respawn, it dies instead."},
	{"n": "Tarmogoyf", "c": GREEN, "cost": 2, "k": CREATURE, "p": 0, "t": 1, "fly": false, "spd": 10, "size": 1, "fx": FX_GOYF, "v": 0, "types": ["Goyf"], "txt": "*/1+*: its power is the number of types among the cards in all graveyards (sorcery, enchantment, and each different creature type: Goblin, Elf, Hawk...; not \"creature\" itself), and its toughness that plus 1. No top. Plus South+: instead, when it's summoned it gets a +1/+1 counter (kept for good) for each kind of card put in either graveyard since your last Tarmogoyf: creature, sorcery, enchantment, artifact (at most 4), and the count starts again."},
	{"n": "Serenity", "c": GREEN, "cost": 2, "k": SORCERY, "fx": FX_SERENITY, "v": 180, "txt": "The enemy's podium enchantments do nothing for 3 s (their equipment still works)."},
]

# Match.
const START_LIFE := 20
## Nothing heals a wizard above their starting life (aura can go on top).
const MAX_LIFE := 20
## Aura: extra life above MAX_LIFE that takes damage first. A creature's base power counts double
## against it (buffs on top count once); spells hit it normally. Life + aura up to AURA_FREE_TOTAL
## stays; above that aura fades: with A aura, 1 goes every AURA_DECAY / A frames (10 s with 1, 1 s
## with 10), down to the total, and guarding holds it.
const AURA_DECAY := 600
const AURA_FREE_TOTAL := 30
const MATCH_FRAMES := 600 * 60

# Arena (px). A court: P1 owns the left half, P2 the right; the net is at ARENA_W / 2.
# Deeper and a little narrower than it was (1120 x 520; the user's, 2026-11-28: the original's court
# reads deep, ours felt cramped), the whole court still on screen (View.COURT_ZOOM).
const ARENA_W := 1040
const ARENA_H := 640
const SPAWNS := [[240, 320], [800, 320]]
## Standing on the enemy's half costs LINE_DAMAGE life every LINE_EVERY frames.
const LINE_EVERY := 40
const LINE_DAMAGE := 1

# Mana. Each colour a wizard plays is its own line of mana, and a card costs mana of its colour
# only. Lines start at 0 with no maximum. Each wizard has a large mana crystal on their half: one
# is there at the start; picking it up gives the next line (in the order the colours were picked
# on the select screen, round and round) +1 maximum and +1 mana, and the next crystal appears
# CRYSTAL_STEP * (crystals picked so far) frames later (3 s, then 6 s, 9 s...). Each line refills
# slowly by itself, up to its maximum.
## Crystals in a duel. Each colour's maximum is capped at CRYSTALS_MAX / colours: mono 12,
## two colours 6 each, three colours 4 each (four would be 3 each). Effects that cheat a maximum
## up are meant to push past these.
const CRYSTALS_MAX := 12
## Passive refill: each line gets 1 mana every MANA_TRICKLE frames (5 s), up to its maximum, however
## big that maximum is. (Scaling it with the maximum was tried and gave too much mana too early.)
const MANA_TRICKLE := 300
const CRYSTAL_STEP := 180
const CRYSTAL_PICKUP := 40
## Crystals appear at least this far from the walls and the net (px).
const CRYSTAL_MARGIN := 70
## Enchantment podiums: each wizard has this many along the top of their half (court x of each,
## P1's side; P2's are mirrored), one enchantment on each, of the podium's colour. Mono: all three
## its colour; two colours: the dominant one (picked first, which also gets the first crystal) has
## two, the other one; three colours: one each. Equipment is worn, not placed.
const ENCH_SLOTS := 3
const PODIUM_X := [270, 360, 450]
const PODIUM_Y := 44
## Mana shards: a dying creature bursts into one for each mana of its cost plus each mana of its
## owner's spells on it (Giant Growth until it respawns, Forbidden Focus until it dies), at least 1.
## They fly out of it and bounce to a stop up to SHARD_SCATTER px (more for a big burst) away, and
## can't be picked up for SHARD_FLY frames while they fly. Walking over one gives a part of a mana to
## your emptiest line (never past its maximum); it's left lying while every line is full. Gone
## after SHARD_LIFE.
const SHARD_SCATTER := 30
const SHARD_FLY := 24
const SHARD_PICKUP := 18
const SHARD_LIFE := 900
## A mana shard (a death's or an elf's) is 1 / SHARD_PARTS of a mana (it fills that much of the
## line's refill).
const SHARD_PARTS := 3
## The first crystal is always here, the same for both wizards (mirrored): ahead of the wizard's
## start (toward the net) and higher up the court. Later ones are random.
const FIRST_CRYSTAL := [350, 170]

# Wizard.
const WIZ_R := 26
const WIZ_SPEED := 2 * 256
## Guarding (the guard button; "shield" is the equipment slot) costs 1 mana (from the fullest line)
## for every BLOCK_DRAIN_FRAMES it's held in all, the cost building from the moment it goes up and
## carried over between guards (so tapping isn't free); mana doesn't refill while guarding. A guard
## halves damage from the front, rounded down.
const BLOCK_DRAIN_FRAMES := 90
const BLOCK_SPEED := 160
## Melee: total frames, the frame it hits, reach (px from centre), half arc (angle units).
const ATTACK_FRAMES := 30
const ATTACK_HIT_AT := 8
const ATTACK_REACH := 72
const ATTACK_ARC := 36
const ATTACK_DAMAGE := 1
const ATTACK_PUSH := 14 * 256
const DODGE_FRAMES := 16
const DODGE_INV := 12
const DODGE_SPEED := 6 * 256
const DODGE_COOLDOWN := 50
## Cast time: every spell goes off CAST_FRAMES after the button (1 s, what a 2-mana spell took at
## 0.5 s a mana), unless the card has its own "ct" (frames; the Workshop sets it in half seconds,
## HALF_SECOND each). The wizard can walk while casting.
const CAST_FRAMES := 60
const HALF_SECOND := 30
## The release after the charge-up, on top of half a second per mana (timed casting): 0.3 s (the user's,
## 2026-11-28, from the original's video: Engulfing Flame felt too fast at 0.5 s).
const CAST_RELEASE := 18
const STUN_FRAMES := 14
const HIT_INV := 30
## Block covers this half arc in front (angle units, 64 = 90 degrees).
const BLOCK_ARC := 44
## Within this range an enemy creature takes the wizard's attention (facing / melee) from the wizard.
const THREAT_RANGE := 140

# Creatures. Each one walks out from its summoning portal, fights once, then dematerializes and
# forms again at the portal.
const SUMMON_FRAMES := 40
## Re-forming at the portal after a fight.
const REFORM_FRAMES := 30
const VANISH_FRAMES := 18
## How far from the creature it notices an enemy creature to fight on its way.
const AGGRO := 170
const ATTACK_CYCLE := 40
const WINDUP := 22
## A creature going for a wizard leaps the last stretch: during its windup it closes in at this
## speed (sub units a frame), so the wizard can't just back away from the blow.
const LEAP_SPEED := 6 * 256
const FIRST_STRIKE_WINDUP := 10
const RANGED_RANGE := 240
const RETURN_DELAY := 120
const FLY_HEIGHT := 46
const RETARGET := 15
## Backliners: their portal sits this far (px) from their owner's back wall; ranged ones shoot
## this far. A defender or backliner counts as home within HOME_SLACK px of its portal.
const BACKLINE_MARGIN := 40
const BACKLINE_RANGE := 900
const HOME_SLACK := 6
## Creature against creature is fought in rounds until one dies. A round is a brawl of
## ROUND_PUNCHES punches lasting ROUND_FRAMES (80 frames, ~1.33 s: timed from the original game's video,
## 2026-11-27); at the end of it both deal their power at
## the same moment (first strike resolves first and can win before the other strikes back).
const ROUND_FRAMES := 80
const ROUND_PUNCHES := 3
## Defenders and backliners strike enemy creatures this far (px) past touching.
const GUARD_REACH := 14
## Every creature walks at BASE_SPEED; with haste (its own, or from Fervor) at HASTE_SPEED, 50%
## faster. A speed of 7 is 1 px a frame (speed * 256 * 4 / CREATURE_SPEED_DIV sub units).
const BASE_SPEED := 7
const HASTE_SPEED := 10
const CREATURE_SPEED_DIV := 28

# Spells.
const BOLT_SPEED := 12 * 256
const FIREBALL_SPEED := 6 * 256
## Scorching Missile: its missiles' speed and the frames between one missile and the next.
const MISSILE_SPEED := 8 * 256
const MISSILE_GAP := 10
const PING_SPEED := 9 * 256
const SHOT_LIFE := 110
const FIREBALL_SPLASH := 100
const FIREBALL_SPLASH_DMG := 2
const PYRO_RADIUS := 260
const FREEZE_CREATURES := 240


## Every card in play this run: the built-in cards, then custom creatures from the Creature
## Workshop (see load_cards). Ids are positions in this list, so both players of an online match
## must load the same list.
static var CARDS: Array = BASE_CARDS.duplicate(true)

## Custom creatures saved by the Creature Workshop. The project file ships with the game; the
## local one is for builds that can't write to the project (it stays out of online matches).
const CUSTOM_PROJECT := "res://data/custom_creatures.json"
const CUSTOM_LOCAL := "user://custom_creatures.json"
## Spell books built in the Workshop for particular wizards (same project / local split).
const BOOKS_PROJECT := "res://data/spell_books.json"
const BOOKS_LOCAL := "user://spell_books.json"
## Wizard index -> {"order": [colours in pick order], "cards": [card ids]}. A wizard listed here
## plays this book and these colours instead of the 12 / 6 / 4 cut of the chosen colours.
static var BOOKS := {}

## Pre-constructed decks: named characters picked on the select screen after the HEAD_COUNT
## regular wizards (character HEAD_COUNT + n is PRECONS[n]). Each is {"name", "head" (an art
## folder, e.g. "warhawg"), "order" (colours), "cards" (ids)}, from PRECONS_PATH.
const PRECONS_PATH := "res://data/precons.json"
## Casters built on the Spell Books screen (same format as the precons): saved into the project from
## the editor (they ship with the game), else into the player's own save, which stays out of
## online matches (both players must have the same characters).
const CASTERS_PROJECT := "res://data/casters.json"
const CASTERS_LOCAL := "user://casters.json"
const HEAD_COUNT := 7
static var PRECONS := []

## The final itch.io game (an export with the "final" feature, or run with `-- --final`): one card
## set, the Final Game tab of the spreadsheet (data/final_cards.json, written by
## tools/export_spells.py), no play modes, no flip cards, renamed cards under their final names.
const FINAL_PATH := "res://data/final_cards.json"
static var FINAL_IDS := []
## Duelyst: each general's creature copy by its sprite (Valknu's Seal), built by duelyst_cards.
static var GENERAL_COPIES := {}
## Duelyst: the hidden Egg card (Rebirth leaves one; Sim._make_egg), or -1.
static var EGG_ID := -1


static func is_final() -> bool:
	return OS.has_feature("final") or "--final" in OS.get_cmdline_user_args()


## The Plus South+ build (preset "Web South+", feature south_plus; `-- --southplus` in the editor):
## Battlegrounds Plus South+ only, no other modes, no Card Workshop.
static func is_south_plus_only() -> bool:
	return OS.has_feature("south_plus") or "--southplus" in OS.get_cmdline_user_args()


## Duelyst: the simple units of data/duelyst_cards.json (tools/duelyst_cards.py): those whose text
## is only keywords the game has. Their keywords: Provoke, Flying, Rush (haste), Forcefield (divine
## shield), Ranged (a backliner that shoots), Celerity (double strike), Rebirth (reborn), Grow: +N/+N
## (on every respawn). Each has its Open Duelyst sprite (View, data/duelyst_frames.json).
const DUELYST_PATH := "res://data/duelyst_cards.json"
const DUELYST_FACTION_COLORS := {"Lyonar": LYONAR, "Songhai": SONGHAI, "Vetruvian": VETRUVIAN,
	"Abyssian": ABYSSIAN, "Magmar": MAGMAR, "Vanar": VANAR, "Neutral": COLORLESS}
const DUELYST_KEYWORDS := ["Provoke", "Flying", "Rush", "Forcefield", "Ranged", "Celerity", "Rebirth", "Grow"]


static func duelyst_simple(e: Dictionary) -> bool:
	# tools/duelyst_cards.py marks what the game can play: released units whose text is only
	# keywords it has, or Opening Gambit / Dying Wish effects it can do.
	return e.get("playable", false) and DUELYST_FACTION_COLORS.has(str(e.get("faction", ""))) \
		and e.get("cost") != null and (e.get("attack") != null or e.has("spell") or e.has("artifact"))


## Duelyst cards: each playable unit, plus a hidden token card for each creature an effect summons
## (Wraithling, Ice Drake...). Effects ("og" Opening Gambit, "dw" Dying Wish) are lists of dicts run
## by Sim._duelyst_effects; a summon's token card id is filled in as "card".
static func duelyst_cards() -> Array:
	if not FileAccess.file_exists(DUELYST_PATH):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DUELYST_PATH))
	if not parsed is Array:
		return []
	var out := []
	var names := {}
	for card in CARDS:
		names[card["n"]] = true
	var tokens := {}  # token name -> its card (in `out`)
	# Rebirth's Egg: a 0/1 defender that hatches into what it holds (Sim._make_egg / _hatch).
	EGG_ID = CARDS.size()
	out.append({"n": "Egg", "c": MAGMAR, "cost": 0, "k": CREATURE, "p": 0, "t": 1, "fly": false, "kw": 0, "spd": 0,
		"size": 0, "fx": FX_NONE, "v": 0, "duelyst": true, "token": true, "hidden": true, "egg": true,
		"sprite": "f5_egg", "types": [], "role": DEFENDER,
		"txt": "0/1 Egg. It hatches back into its creature after %d s, unless it's destroyed first." % (EGG_FRAMES / 60)})
	var base := CARDS.size()
	for e in parsed:
		if not e is Dictionary or not duelyst_simple(e):
			continue
		if e.has("artifact"):
			var aname := str(e["name"])
			if names.has(aname):
				aname += " (Duelyst)"
			names[aname] = true
			var afac: int = DUELYST_FACTION_COLORS[e["faction"]]
			var art := {"n": aname, "c": afac, "cost": int(e["cost"]), "k": ENCHANTMENT, "fx": FX_ARTIFACT, "v": 0,
				"dur": DUELYST_ARTIFACT_DUR, "duelyst": true, "duelyst_id": str(e.get("id", "")),
				"txt": "Artifact (%d durability: loses 1 each time you take damage). %s" % [DUELYST_ARTIFACT_DUR, str(e.get("here", e["text"]))]}
			for key in e["artifact"]:
				var val = e["artifact"][key]
				if val is Array:
					art[key] = _duelyst_prep(val, afac, tokens, out, base)
				else:
					art[key] = int(val)
			out.append(art)
			continue
		if e.has("spell"):
			var sname := str(e["name"])
			if names.has(sname):
				sname += " (Duelyst)"
			names[sname] = true
			var sfac: int = DUELYST_FACTION_COLORS[e["faction"]]
			var effs := _duelyst_prep(e["spell"], sfac, tokens, out, base)
			var sc := {"n": sname, "c": sfac, "cost": int(e["cost"]), "k": SORCERY, "fx": FX_DUELYST_SPELL, "v": 0,
				"duelyst": true, "duelyst_id": str(e.get("id", "")), "spell": effs, "spell_fx": str(e.get("spell_fx", "")),
				"txt": str(e["text"])}
			if e.get("bloodbound", false):
				# A general's Bloodbound spell: only its own faction's generals can take it (one per
				# book), and one cast starts a cooldown for all of them.
				sc["bloodbound"] = true
				sc["page"] = ENCHANTMENT  # On the B page, apart from the other spells.
				sc["txt"] = "Bloodbound (%d s cooldown). %s" % [BLOODBOUND_COOLDOWN / 60, str(e.get("bb_text", e["text"]))]
				if e.has("up"):
					# A threshold spell: with enough mana the Empowered form is cast instead (a hidden
					# card right after it; cast_form picks it).
					var up: Dictionary = e["up"]
					var me_id: int = base + out.size()
					var upc := sc.duplicate(true)
					upc["n"] = sname + " +%d" % int(up["cost"])
					upc["cost"] = int(up["cost"])
					upc["spell"] = _duelyst_prep(up["spell"], sfac, tokens, out, base)
					upc["hidden"] = true
					upc["txt"] = "Bloodbound, Empowered (%d+ mana). %s" % [int(up["cost"]), str(up["text"])]
					out.append(sc)
					out.append(upc)
					sc["forms"] = [me_id, me_id + 1]
					continue
			elif e.has("here"):
				sc["txt"] = str(e["here"])  # Written for this game (tools/duelyst_effects.SPELLS).
			out.append(sc)
			continue
		var kws: Array = e.get("kw_list", [])
		var kw := 0
		if "Provoke" in kws:
			kw |= KW_PROVOKE
		if "Rush" in kws:
			kw |= KW_HASTE
		if "Forcefield" in kws:
			kw |= KW_DIVINE_SHIELD
		if "Celerity" in kws:
			kw |= KW_DOUBLE_STRIKE
		if "Rebirth" in kws:
			kw |= KW_REBORN
		if "Hexproof" in kws:
			kw |= KW_HEXPROOF
		if "Deathtouch" in kws:
			kw |= KW_DEATHTOUCH
		if "Trample" in kws:
			kw |= KW_TRAMPLE
		var name := str(e["name"])
		if names.has(name) and str(e.get("id", "")).begins_with("Custom."):
			name = "%s (%s)" % [str(e["name"]), str(e["faction"])]  # A card made here: its faction.
		if names.has(name):
			name += " (Duelyst)"  # Never two cards with one name.
		if names.has(name):
			name = "%s (%s)" % [str(e["name"]), str(e["faction"])]  # (Primeval Titan: Magmar's and Vanar's.)
		names[name] = true
		var hp: int = int(e["health"])
		var text := str(e["text"])
		var fac: int = DUELYST_FACTION_COLORS[e["faction"]]
		var card := {"n": name, "c": fac, "cost": int(e["cost"]), "k": CREATURE,
			"p": int(e["attack"]), "t": hp, "fly": "Flying" in kws, "kw": kw, "spd": 8,
			"size": 0 if hp <= 3 else (1 if hp <= 6 else 2), "fx": FX_NONE, "v": 0, "duelyst": true,
			"duelyst_id": str(e.get("id", "")), "sprite": str(e.get("sprite", "")),
			"types": [str(e["tribe"]).capitalize()] if str(e.get("tribe", "")) != "" else [],
			"txt": "%d/%d.%s" % [int(e["attack"]), hp, (" " + str(e.get("here", text))) if str(e.get("here", text)) != "" else ""]}
		if "Ranged" in kws:
			card["role"] = BACKLINE
			card["fx"] = FX_RANGED
		elif "Provoke" in kws:
			card["role"] = DEFENDER
		if e.has("grow_n"):
			card["fx"] = FX_RESPAWN_GROW
			card["grow_n"] = int(e["grow_n"])
		for key in DUELYST_TRIGGERS:
			var effs: Array = e.get(key, [])
			if effs.is_empty():
				continue
			card[key] = _duelyst_prep(effs, fac, tokens, out, base)
		for flag in ["rancour", "moloki", "dread", "rizen", "kujata", "visionar", "vindicator", "mandrake",
				"infil_pow", "infil_celerity", "denadoro", "basilysk", "zeal_pow", "zeal_golems", "ally_max_p",
				"ally_near", "full_pow", "elyx", "sarugi", "dervish_t", "dervish_p", "on_wraithling", "backstab",
				"dies_on_respawn", "airdrop", "infiltrate", "spell_tax", "frenzy", "skullprophet", "fate_watch", "home_pow", "stun_double", "rampage", "return_once", "guard_gen", "seraph", "zir", "judicator"]:
			if e.has(flag):
				card[flag] = int(e[flag])
		if e.has("titan"):
			card["fx"] = FX_TITAN  # Primeval Titan: crystals, or strikes once maxed out.
			card["v"] = int(e["titan"])
		if e.has("backliner"):
			card["role"] = BACKLINE  # Circulus: holds the back line (it doesn't shoot).
		if "Wall" in kws:
			card["wall"] = true  # A Duelyst wall / Obelysk: a defender that doesn't move.
			card["role"] = DEFENDER
		if e.has("bb_swap"):
			card["bb_swap"] = str(e["bb_swap"])  # Sunbreaker: the spell's name (its id: _duelyst_pools).
		if e.has("sentinel"):
			# Sentinel: it comes in as this faction's Watchful Sentinel (a token) until revealed.
			card["sentinel"] = str(e["sentinel"])
			card["sentinel_id"] = _duelyst_token(e["sentinel_token"], fac, tokens, out, base)
		if e.has("ally_tribe"):
			card["ally_tribe"] = str(e["ally_tribe"])  # Its "ally" effects only for this tribe.
		out.append(card)
	# Valknu's Seal: a hidden creature copy of each general (its attack and health, its sprite).
	GENERAL_COPIES = {}
	for e in parsed:
		if e is Dictionary and e.get("general", false) and e.get("official", false) and str(e.get("sprite", "")) != "" 				and DUELYST_FACTION_COLORS.has(str(e.get("faction", ""))) and e.get("attack") != null:
			GENERAL_COPIES[str(e["sprite"])] = base + out.size()
			out.append({"n": str(e["name"]) + " (Copy)", "c": DUELYST_FACTION_COLORS[e["faction"]], "cost": 0, "k": CREATURE,
				"p": int(e["attack"]), "t": int(e["health"]), "fly": false, "kw": 0, "spd": 8, "size": 2, "fx": FX_NONE,
				"v": 0, "duelyst": true, "token": true, "hidden": true, "sprite": str(e["sprite"]), "types": [],
				"txt": "A copy of the general %s." % e["name"]})
	# Pools and names worked out now that every card is made: Chrysalis Burst's Eggs (the faction's
	# creatures), Allomancer's Obelysks, the artifacts an effect equips.
	for sp in out:
		if sp.has("bb_swap"):
			for j in out.size():
				if out[j]["fx"] == FX_DUELYST_SPELL and out[j]["n"] == sp["bb_swap"] and not out[j].get("bloodbound", false):
					sp["bb_swap_id"] = base + j
		for key in ["spell", "on_hit", "on_kill", "on_spell", "every_turn", "on_heal", "on_break"] + DUELYST_TRIGGERS:
			if sp.get(key) is Array:
				_duelyst_pools(sp, sp[key], out, base)
	return out


static func _duelyst_pools(sp: Dictionary, effs: Array, out: Array, base: int) -> void:
	for eff in effs:
		if not eff is Dictionary:
			continue
		for key in ["then", "effects"]:
			if eff.get(key) is Array:
				_duelyst_pools(sp, eff[key], out, base)
		match str(eff.get("do", "")):
			"egg_random":
				eff["pool"] = []
				for j in out.size():
					if out[j]["k"] == CREATURE and out[j]["c"] == sp["c"] and not out[j].get("hidden", false):
						eff["pool"].append(base + j)
			"summon_random":
				var part := str(eff.get("pool", ""))
				var tribe := str(eff.get("tribe", ""))
				eff["ids"] = []
				for j in out.size():
					if out[j]["k"] == CREATURE and not out[j].get("token", false) and not out[j].get("hidden", false) \
							and (tribe == "" or tribe.capitalize() in out[j].get("types", [])) and str(out[j]["n"]).contains(part):
						eff["ids"].append(base + j)
			"ambush":
				eff["ids"] = []
				for j in out.size():
					if out[j]["k"] == CREATURE and out[j]["c"] == sp["c"] and int(out[j].get("infiltrate", 0)) > 0:
						eff["ids"].append(base + j)
			"equip":
				for j in out.size():
					if out[j]["fx"] == FX_ARTIFACT and out[j]["n"] == str(eff.get("name", "")):
						eff["card"] = base + j
			"cast_free", "bb_set":
				for j in out.size():
					if out[j]["fx"] == FX_DUELYST_SPELL and out[j]["n"] == str(eff.get("name", "")):
						eff["card"] = base + j
			"cast_random":
				eff["ids"] = []
				for j in out.size():
					if out[j]["fx"] == FX_DUELYST_SPELL and out[j]["c"] == sp["c"] and not out[j].get("bloodbound", false):
						eff["ids"].append(base + j)
			"equip_random":
				eff["ids"] = []
				for j in out.size():
					if out[j]["fx"] == FX_ARTIFACT and out[j]["c"] == sp["c"]:
						eff["ids"].append(base + j)


## Duelyst unit triggers (effect lists, Sim._duelyst_effects): Opening Gambit, Dying Wish, start of
## its turn (when it respawns), end of its turn (when it vanishes after a fight), Blood Surge (after
## its owner casts a Bloodbound spell), Bond (summoned while its owner has another of its tribe),
## and whenever its owner casts a sorcery.
const DUELYST_TRIGGERS := ["og", "dw", "start", "end", "surge", "bond", "on_spell", "ally", "on_fight", "on_heal",
	"on_hurt", "deathwatch", "every_turn", "reveal", "on_enemy_spell"]
## An Egg hatches after this long; a general's "this turn" (Psionic Strike, Kinetic Surge, Drogon)
## lasts WIZ_TURN; a Bloodbound spell can't be cast again for BLOODBOUND_COOLDOWN.
const EGG_FRAMES := 720
const WIZ_TURN := 480
const BLOODBOUND_COOLDOWN := 600
## How long a "the next one you cast" boost waits (Flash Reincarnation, Shadow Waltz...): 5 s (the
## user's number); each cast adds a stack and starts the 5 s again.
const NEXT_CAST := 300
## Irencrag Feat's lock: 5 s of one more spell, no refill of its line, then that line drops back.
const FEAT_FRAMES := 300
## A creature a spell lands on (buff or damage) stands still this long, reacting (the user's, from the
## original game, 2026-11-27).
const SPELL_STAGGER := 30
## Enabling (the user's draw mechanic, 2026-11-16): a random card of the book is enabled (picking
## up a large mana crystal does it, and "enable" effects); the next cast of an enabled creature comes
## in with +ENABLE_BONUS/+ENABLE_BONUS. A card can be enabled at most ENABLE_MAX times a duel.
const ENABLE_MAX := 2
## Cards enabled when a duel starts (three different ones).
const ENABLE_START := 3
## Frames between Primeval Titan's strikes (so the second goes at a new target if the first killed).
const STRIKE_GAP := 60
## Punching your own large mana crystal (once per crystal) costs this much life and turns it to your
## next colour (the user's rule, 2026-11-19).
const CRYSTAL_PUNCH_COST := 2
const CRYSTAL_PUNCH_REACH := 20
const ENABLE_BONUS := 1


## Duelyst artifacts: durability, and how many a wizard can have at once (a 4th breaks the oldest).
const DUELYST_ARTIFACT_DUR := 3
const DUELYST_ARTIFACTS := 3


## The hidden token card a Duelyst summon effect x makes (one per name), added to `out` (cards from
## id `base` on); returns its card id.
## An effect list from the card data, ready for the Sim: every creature it makes (summon,
## transform, egg, Kin) gets its token card id as "card", nested lists ("then", "effects") too.
static func _duelyst_prep(effs: Array, fac: int, tokens: Dictionary, out: Array, base: int) -> Array:
	var list := []
	for eff in effs:
		var x: Dictionary = eff.duplicate()
		for key in ["then", "effects"]:
			if x.has(key):
				x[key] = _duelyst_prep(x[key], fac, tokens, out, base)
		var d := str(x.get("do", ""))
		if d in ["summon", "thump", "transform", "star_fury", "transform_stolen", "unbirth"] or (d == "egg" and str(x.get("of", "")) != "self"):
			x["card"] = _duelyst_token(x, fac, tokens, out, base)
		list.append(x)
	return list


static func _duelyst_token(x: Dictionary, fac: int, tokens: Dictionary, out: Array, base: int) -> int:
	var tname := str(x["name"])
	if not tokens.has(tname):
		var tkws: Array = x.get("kws", [])
		var tkw := (KW_PROVOKE if x.get("provoke", false) else 0) | (KW_HASTE if x.get("rush", false) else 0)
		if "Rebirth" in tkws:
			tkw |= KW_REBORN
		if "Celerity" in tkws:
			tkw |= KW_DOUBLE_STRIKE
		if "Forcefield" in tkws:
			tkw |= KW_DIVINE_SHIELD
		var tk := {"n": tname, "c": fac, "cost": 0, "k": CREATURE, "p": int(x["p"]), "t": int(x["t"]),
			"fly": "Flying" in tkws, "kw": tkw,
			"spd": 8, "size": 0, "fx": FX_RANGED if x.get("ranged", false) else FX_NONE, "v": 0, "duelyst": true,
			"token": true, "hidden": true, "sprite": str(x.get("sprite", "")), "types": [],
			"txt": "%d/%d token." % [int(x["p"]), int(x["t"])]}
		if x.get("ranged", false):
			tk["role"] = BACKLINE
		elif x.get("provoke", false):
			tk["role"] = DEFENDER
		if str(x.get("token_tribe", "")) != "":
			tk["types"] = [str(x["token_tribe"]).capitalize()]
		if x.get("wall", false):
			tk["wall"] = true  # A Duelyst Wall: a defender that doesn't move.
			tk["role"] = DEFENDER
			tk["txt"] = "%d/%d Wall (doesn't move)." % [int(x["p"]), int(x["t"])]
		tokens[tname] = tk
		out.append(tk)
		if x.has("token_fight"):
			tk["on_fight"] = _duelyst_prep(x["token_fight"], fac, tokens, out, base)
		if x.has("token_dw"):
			tk["dw"] = _duelyst_prep(x["token_dw"], fac, tokens, out, base)
		if x.has("token_every"):
			tk["every_turn"] = _duelyst_prep(x["token_every"], fac, tokens, out, base)
		if "Ephemeral" in tkws:
			tk["dies_on_respawn"] = true  # Wind Dervish: gone when it would respawn.
	return base + out.find(tokens[tname])


## Duelyst's generals (every one is a ready-made caster, and a built caster can be drawn as one):
## [{"name", "sprite", "faction", "bloodbound": its Bloodbound spell's card id or -1}].
static var DUELYST_GENERALS := []


## The Bloodbound spell card for a general's signature (its Duelyst card id without "Spell."), or -1.
static func general_bloodbound(signature: String) -> int:
	for i in CARDS.size():
		if CARDS[i].get("bloodbound", false) and not CARDS[i].get("hidden", false) \
				and str(CARDS[i].get("duelyst_id", "")) == "Spell." + signature:
			return i
	return -1


## The general (DUELYST_GENERALS entry) drawn with Duelyst sprite `sprite`, or {}.
static func general_of_sprite(sprite: String) -> Dictionary:
	for g in DUELYST_GENERALS:
		if g["sprite"] == sprite:
			return g
	return {}


## Duelyst: a ready-made caster per faction, played by one of its generals (Duelyst's heroes: 25
## life, punches for 2, drawn with the general's sprite): nine of the faction's units and three of
## its spells, spread over the costs, and its artifacts (no neutral cards). "head" is only for portraits (a kaiju head, for now).
const DUELYST_LIFE := 25
const DUELYST_PUNCH := 2
const DUELYST_HEADS := {LYONAR: "warhawg", SONGHAI: "devilsaur", VETRUVIAN: "beetlehead", ABYSSIAN: "geon3",
	MAGMAR: "boarmonkey", VANAR: "flymask"}


static func duelyst_starters() -> Array:
	if not FileAccess.file_exists(DUELYST_PATH):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DUELYST_PATH))
	if not parsed is Array:
		return []
	var out := []
	DUELYST_GENERALS = []
	var gens := []
	for f in DUELYST_FACTIONS:
		for e in parsed:
			if e is Dictionary and e.get("general", false) and e.get("official", false) \
					and DUELYST_FACTION_COLORS.get(str(e.get("faction", "")), -1) == f \
					and str(e.get("sprite", "")) != "" and str(e.get("name", "")) != "":
				gens.append(e)
	for general in gens:
		var fac: int = DUELYST_FACTION_COLORS[str(general["faction"])]
		var mine := []
		var spells := []
		var arts := []
		for i in CARDS.size():
			if CARDS[i].get("duelyst", false) and CARDS[i]["c"] == fac and not CARDS[i].get("hidden", false) \
					and not CARDS[i].get("bloodbound", false):
				(spells if CARDS[i]["k"] == SORCERY else (arts if CARDS[i]["k"] == ENCHANTMENT else mine)).append(i)
		if mine.is_empty():
			continue
		mine.sort_custom(func(a, b): return CARDS[a]["cost"] < CARDS[b]["cost"])
		var ids := []
		for k in mini(9, mine.size()):
			ids.append(mine[k * mine.size() / mini(9, mine.size())])
		spells.sort_custom(func(a, b): return CARDS[a]["cost"] < CARDS[b]["cost"])
		for k in mini(3, spells.size()):
			ids.append(spells[k * spells.size() / mini(3, spells.size())])
		ids.append_array(arts)  # Every artifact it has (two or three).
		var bb := general_bloodbound(str(general.get("signature", "")))
		if bb >= 0:
			ids.append(bb)  # The general's own Bloodbound spell.
		DUELYST_GENERALS.append({"name": str(general["name"]), "sprite": str(general["sprite"]), "faction": fac, "bloodbound": bb})
		out.append({"name": str(general["name"]).to_upper(), "head": str(DUELYST_HEADS.get(fac, "")),
			"order": [fac], "cards": ids, "built": false, "season": 0, "mode": MODE_DUELYST,
			"voice": str(COLOR_NAMES[fac]).capitalize(),  # sounds/<Faction> (tools/make_voices.py).
			"sprite": str(general["sprite"]), "life": DUELYST_LIFE, "punch": DUELYST_PUNCH})
	return out


## The final game's ready-made casters, so there's always someone to play (and for the CPU): one
## per colour that has final cards, with that colour's whole default book.
const FINAL_STARTER_NAMES := {GREEN: "DWARVES", RED: "WYRMKIN", BLACK: "THE LAB", WHITE: "SILVER WYRMS"}
const FINAL_STARTER_HEADS := {GREEN: "flymask", RED: "devilsaur", BLACK: "geon3", WHITE: "warhawg"}


static func final_starters() -> Array:
	var out := []
	for c in [WHITE, BLUE, BLACK, RED, GREEN]:
		var ids := book_cards([c])
		if ids.is_empty():
			continue
		out.append({"name": str(FINAL_STARTER_NAMES.get(c, COLOR_NAMES[c])), "head": str(FINAL_STARTER_HEADS.get(c, "")),
			"order": [c], "cards": ids, "built": false, "season": 0, "voice": "", "mode": MODE_NEW})
	return out


## Final build: keeps only the Final Game cards (FINAL_IDS), under their final names (the old name
## stays as "base_n", so lookups by it still work), and none of them flips.
static func _apply_final() -> void:
	FINAL_IDS = []
	if not FileAccess.file_exists(FINAL_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(FINAL_PATH))
	if not parsed is Array:
		return
	var flip_sides := []
	for card in CARDS:
		if card.has("flip"):
			flip_sides.append(card["flip"])
	for e in parsed:
		var id := card_id_any(str(e.get("base", e.get("name", ""))))
		if id < 0:
			continue
		var card: Dictionary = CARDS[id]
		var name := str(e.get("name", card["n"]))
		if name != card["n"]:
			# A two-form card renamed part by part ("Cave Troll Emissary / Ancient Cave Troll"):
			# each form takes its new name too.
			var old_parts: PackedStringArray = str(card["n"]).split(" / ")
			var new_parts: PackedStringArray = name.split(" / ")
			if old_parts.size() == new_parts.size() and old_parts.size() > 1:
				for f in card.get("forms", []):
					var k := old_parts.find(str(CARDS[f]["n"]))
					if k >= 0 and new_parts[k] != old_parts[k]:
						CARDS[f]["base_n"] = CARDS[f]["n"]
						CARDS[f]["n"] = new_parts[k]
						card["txt"] = str(card["txt"]).replace(old_parts[k], new_parts[k])
			card["base_n"] = card["n"]
			card["n"] = name
		if card.has("flip"):
			# No flips in the final game (for now): the card stays itself.
			card.erase("flip")
			card.erase("flip_id")
		if e.has("types") and e["types"] is Array and not e["types"].is_empty():
			# The Final Game tab's creature type, for the card and its forms.
			var types: Array = [str(e["types"][0])]
			var old_types: Array = card.get("types", [])
			if not old_types.is_empty() and str(old_types[0]) != types[0]:
				# The card text names its type: "2/2. Goblin." -> "2/2. Wyrmkin."
				card["txt"] = str(card["txt"]).replace(str(old_types[0]), types[0])
			card["types"] = types
			for f in card.get("forms", []):
				if CARDS[f]["k"] == CREATURE:
					var was: Array = CARDS[f].get("types", [])
					if not was.is_empty() and str(was[0]) != types[0]:
						CARDS[f]["txt"] = str(CARDS[f]["txt"]).replace(str(was[0]), types[0])
					CARDS[f]["types"] = types.duplicate()
		if card.get("base_n", card["n"]) in flip_sides:
			card["hidden"] = false  # A flip side (Dwarvish Tranquility) is a card of its own here.
		var cut := str(card["txt"]).find(" Then the slot flips")
		if cut >= 0:
			card["txt"] = str(card["txt"]).substr(0, cut)
		FINAL_IDS.append(id)



static func card(id: int) -> Dictionary:
	return CARDS[id]


## How long card `id` takes to cast: its own "ct", else the same CAST_FRAMES for every spell; in
## Traditional the old timing instead, 0.5 s for each mana paid (`paid`; the bigger the spell, the
## slower), unless the card has its own "ct" (Spelljack).
static func cast_frames(id: int, paid: int, mode := -1, timed := false) -> int:
	if CARDS[id].has("ct"):
		return CARDS[id]["ct"]
	if mode == MODE_TRADITIONAL or timed:
		return HALF_SECOND * maxi(paid, 1) + CAST_RELEASE  # Timed casting: half a second per mana spent, then the release.
	return CAST_FRAMES


## True if card `id` has creature type `type` (e.g. "Elf").
## The Winds of Fate for a duel: for each cardinal wind, [sorcery, creature, enchantment] card ids
## from WINDS_POOL (the same for both players and both machines, from `deal_seed`), drawn at random,
## never the same card for two cardinals.
static func winds_deal(deal_seed: int) -> Array:
	# Each type's pool in a seeded shuffled order: cardinal d takes the d-th.
	var shuffled := {}
	for k in [SORCERY, CREATURE, ENCHANTMENT]:
		var ids: Array = WINDS_POOL[k].map(func(n): return card_id(n)).filter(func(id): return id >= 0)
		for j in range(ids.size() - 1, 0, -1):
			var r: int = FMath.hash2(deal_seed, 3300 + 100 * k + j) % (j + 1)
			var tmp: int = ids[j]
			ids[j] = ids[r]
			ids[r] = tmp
		shuffled[k] = ids
	var out := []
	for d in CARDINALS.size():
		var trio := []
		for k in WINDS_POOL.size():
			trio.append(shuffled[k][d] if k in WINDS_TYPES and d < shuffled[k].size() else -1)
		out.append(trio)
	return out


static func has_type(id: int, type: String) -> bool:
	var types: Array = CARDS[id].get("types", [])
	return type in types or "All" in types or "Shapeshifter" in types  # Every creature type (Changelings).


## The form a multi-spell comes out as with `mana` of its colour: the most expensive one that's
## affordable, or -1. For any other card, the card itself if affordable.
static func cast_form(id: int, mana: int) -> int:
	var card: Dictionary = CARDS[id]
	if not card.has("forms"):
		return id if mana >= card["cost"] else -1
	var best := -1
	for f in card["forms"]:
		if mana >= CARDS[f]["cost"]:
			best = f
	return best


## Equipment (weapon / armor / shield): it sits with the enchantments in the spell book but isn't
## one: enchantment removal (Tranquility) leaves it alone.
## An artifact (the Dwarven Artifact and its War Axe): equipment that nothing destroying
## enchantments can touch (Disenchant, Esper Charm... the rest already leave equipment alone).
static func is_artifact(id: int) -> bool:
	return CARDS[id].get("artifact", false)


static func is_equipment(id: int) -> bool:
	return CARDS[id]["fx"] in [FX_WEAPON, FX_ARMOR, FX_SHIELD_ITEM, FX_ARTIFACT]


static func kw(id: int) -> int:
	return CARDS[id].get("kw", 0)


static func has_kw(id: int, bit: int) -> bool:
	return (kw(id) & bit) != 0


## Rebuilds CARDS: the built-in cards plus custom creatures (the project file, and the local file
## too unless `include_local` is false, as for online matches).
static func load_cards(include_local := true) -> void:
	CARDS = BASE_CARDS.duplicate(true)
	var paths := [CUSTOM_PROJECT]
	if include_local:
		paths.append(CUSTOM_LOCAL)
	for path in paths:
		for e in read_custom(path):
			var card := custom_card(e)
			if int(e.get("cast_time", 0)) > 0:
				card["ct"] = int(e["cast_time"]) * HALF_SECOND
			CARDS.append(card)
			if card.get("legend", false):
				# Its slot's other spell is a hidden card of its own, right after it.
				card["alt"] = CARDS.size()
				CARDS.append(legend_spell(e, card))
	# Built-in legendaries: their slot spell by name.
	for card in CARDS:
		if card.has("king"):
			card["king_id"] = card_id_any(card["king"])
		if card.has("legend_alt"):
			card["legend"] = true
			card["alt"] = card_id_any(card["legend_alt"])
		if card.has("breaks_into"):
			card["breaks_id"] = card_id_any(card["breaks_into"])  # Dwarven Artifact -> War Axe.
	# Multi-spells: their forms by id, cheapest first.
	for card in CARDS:
		if card.has("multi"):
			var forms := []
			for name in card["multi"]:
				for i in CARDS.size():
					if CARDS[i]["n"] == name:
						forms.append(i)
						break
			forms.sort_custom(func(a, b): return CARDS[a]["cost"] < CARDS[b]["cost"])
			card["forms"] = forms
		if card.has("low_form"):
			card["low_form_id"] = card_id_any(card["low_form"])
		if card.has("flip"):
			card["flip_id"] = card_id_any(card["flip"])
		if card.has("summons"):
			# The creature card of that name (Eternal Dragon's book card shares its name).
			for k in CARDS.size():
				if CARDS[k]["n"] == card["summons"] and CARDS[k]["k"] == CREATURE:
					card["summons_id"] = k
	CARDS.append_array(duelyst_cards())
	BOOKS = {}
	for path in ([BOOKS_PROJECT, BOOKS_LOCAL] if include_local else [BOOKS_PROJECT]):
		for wiz in read_books(path):
			BOOKS[wiz] = read_books(path)[wiz]
	if is_final():
		# The final game: its own cards, and only the casters players build (no scratch decks).
		_apply_final()
		BOOKS = {}
		PRECONS = final_starters() + duelyst_starters() + (read_precons(CASTERS_LOCAL, true) if include_local else [])
		return
	PRECONS = read_precons(PRECONS_PATH) + duelyst_starters() + read_precons(CASTERS_PROJECT, true)
	if include_local:
		PRECONS += read_precons(CASTERS_LOCAL, true)


## The pre-constructed decks in `path`: a JSON list of {"name", "head", "colors", "cards"} with
## card names (unknown names are left out).
## The card a saved spell book's name means in play mode `mode` (old names, renamed cards, the
## Plus South+ versions), or -1. Used by read_precons and Spell Books.
static func book_name_id(name: String, mode: int) -> int:
	# Traditional books name the single cards themselves (hidden elsewhere).
	if mode == MODE_SOUTH_PLUS:
		name = SOUTH_PLUS_SWAP.get(name, name)  # Tranquility -> the Book of Tranquility.
	var id := card_id_any(name) if mode == MODE_TRADITIONAL or (mode == MODE_SOUTH_PLUS and name in SOUTH_PLUS_SINGLES) else book_card_id(name)
	if mode == MODE_SOUTH_PLUS and id >= 0 and SOUTH_PLUS_SWAP.has(CARDS[id]["n"]):
		id = book_card_id(SOUTH_PLUS_SWAP[CARDS[id]["n"]])  # (A form's name found its Elf multi-spell.)
	return id


static func read_precons(path: String, built := false) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Array:
		return []
	var out := []
	for e in parsed:
		var order := []
		for c in e.get("colors", []):
			var ci := COLOR_NAMES.find(str(c).to_upper())
			if ci >= 0 and not ci in order:
				order.append(ci)
		if order.is_empty():
			continue
		var mode := mode_of_key(str(e.get("mode", "NEW" if built else "SOUTH")), MODE_NEW)
		var ids := []
		for name in e.get("cards", []):
			var id := book_name_id(str(name), mode)
			if id >= 0 and fits_order(id, order) and not id in ids and not (mode == MODE_SOUTH_PLUS and (CARDS[id]["n"] in SOUTH_PLUS_OUT or CARDS[id]["n"] in SOUTH_PLUS_ASIDE)):
				ids.append(id)  # (Both old single forms of a multi-spell give it once.)
		var season := maxi(SEASONS.find(str(e.get("season", "SPRING")).to_upper()), 0)  # Old "NONE": Spring.
		var pc := {"name": str(e.get("name", "?")).to_upper(), "head": str(e.get("head", "")), "order": order, "cards": ids, "built": built, "season": season, "voice": str(e.get("voice", "")), "mode": mode, "ordered": bool(e.get("ordered", false))}
		if str(e.get("sprite", "")) != "" and int(general_of_sprite(str(e["sprite"])).get("faction", -1)) == order[0]:
			pc["sprite"] = str(e["sprite"])  # Drawn as that Duelyst general (only one of its own faction).
		if mode == MODE_DUELYST:
			pc["life"] = DUELYST_LIFE  # Generals: 25 life, punch for 2.
			pc["punch"] = DUELYST_PUNCH
		out.append(pc)
	return out


## How many characters the select screen cycles through: the wizards, then the precons.
static func character_count() -> int:
	return HEAD_COUNT + PRECONS.size()


## True if character wiz can be picked on the select screen: only characters with a spell book
## (pre-made characters, Spell Books casters, a wizard head given a Workshop book), and with a play
## mode given (>= 0), only that mode's.
static func selectable(wiz: int, mode := -1) -> bool:
	if is_final():
		# The final game: Battlegrounds' casters, or (Duelyst) Duelyst's.
		return not fixed_book(wiz).is_empty() and (mode < 0 or (character_mode(wiz) == MODE_DUELYST) == (mode == MODE_DUELYST))
	return not fixed_book(wiz).is_empty() and (mode < 0 or character_mode(wiz) == mode)


## The next selectable character from wiz in direction dir (+1 / -1), wrapping; wiz if none is.
static func step_character(wiz: int, dir: int, mode := -1) -> int:
	var n := character_count()
	for k in n:
		wiz = (wiz + dir + n) % n
		if selectable(wiz, mode):
			return wiz
	return wiz


## The k-th selectable character (for the starting picks), or k if there aren't that many.
static func nth_selectable(k: int, mode := -1) -> int:
	var seen := 0
	for wiz in character_count():
		if selectable(wiz, mode):
			if seen == k:
				return wiz
			seen += 1
	return k


## Character `wiz`'s pre-constructed deck, or {} if it's a regular wizard.
static func precon(wiz: int) -> Dictionary:
	return PRECONS[wiz - HEAD_COUNT] if wiz >= HEAD_COUNT and wiz - HEAD_COUNT < PRECONS.size() else {}


## A fixed book for character `wiz` ({"order", "cards"}): its precon, or its Workshop book, or {}
## (it builds its book from the colours picked on the select screen).
static func fixed_book(wiz: int) -> Dictionary:
	var p := precon(wiz)
	if not p.is_empty():
		return p
	return BOOKS.get(wiz, {})


## The wizards' spell books saved in `path`, with card names turned into ids (unknown names are
## left out): {wizard: {"order": [...], "cards": [...]}}.
static func read_books(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {}
	var out := {}
	for key in parsed:
		var b: Dictionary = parsed[key]
		var order := []
		for c in b.get("order", []):
			var ci := COLOR_NAMES.find(str(c).to_upper())
			if ci >= 0 and not ci in order:
				order.append(ci)
		var ids := []
		for name in b.get("cards", []):
			var id := book_card_id(str(name))
			if id >= 0 and fits_order(id, order) and not id in ids:
				ids.append(id)  # (Both old single forms of a multi-spell give it once.)
		if not order.is_empty():
			out[int(key)] = {"order": order, "cards": ids}
	return out


## Card id by name, hidden cards (forms, tokens) included; -1 if there's none.
static func card_id_any(name: String) -> int:
	for i in CARDS.size():
		if CARDS[i]["n"] == name:
			return i
	for i in CARDS.size():
		if CARDS[i].get("base_n", "") == name:
			return i  # Final build: a card renamed there, by its old name.
	return -1


## A card for a spell book by name: the card itself, or, for a hidden form (Llanowar Elves, Defiant
## Elf...), the multi-spell it's a form of, so books saved with the old single cards still work.
static func book_card_id(name: String) -> int:
	name = RENAMED.get(name, name)
	var id := card_id(name)
	if id >= 0:
		return id
	for k in CARDS.size():
		if name in CARDS[k].get("multi", []):
			return k
	return -1


## Storm looks back this far (5 s) for spells its caster cast before it.
const STORM_FRAMES := 300


## Play modes, picked on the first screen (left to right): [name, description]. A character belongs
## to one mode (a caster's "mode", Spell Books); the select screen shows that mode's characters.
## They sit on a compass on the title menu: Traditional west, Plus North north (Hearthstone cards
## added), Plus South south (Magic expanded), Modern east (the user's own, with the Dwarves).
## Traditional: the original game's cards (TRADITIONAL_CARDS, all single cards), no Winds of Fate.
## Plus North / South: every card but the Dwarf set (DWARF_CARDS) for now. Modern: every card.
const MODE_TRADITIONAL := 0
const MODE_NORTH := 1
const MODE_SOUTH := 2
const MODE_NEW := 3
## Duelyst: the six Duelyst factions (their own colours, one per caster; neutral units kept apart),
## with the Open Duelyst sprites (data/duelyst_cards.json). Its own thing: no Magic cards.
const MODE_DUELYST := 4
## Plus South+ (the user's, 2026-11-27): Plus South's rules and cards, with its own casters (the 0731
## net decks to start). Under Plus South on the title menu.
const MODE_SOUTH_PLUS := 5
## Saved names; an old "PLUS" reads as South.
const MODE_KEYS := ["TRADITIONAL", "NORTH", "SOUTH", "NEW", "DUELYST", "SOUTH_PLUS"]
const MODES := [
	["TRADITIONAL BATTLEGROUNDS", "The original game's cards. No Winds of Fate."],
	["BATTLEGROUNDS PLUS NORTH", "The original game plus Hearthstone cards."],
	["BATTLEGROUNDS PLUS SOUTH", "The original game, Magic expanded."],
	["MODERN BATTLEGROUNDS", "New cards and sets, like the Dwarves."],
	["DUELYST", "The six Duelyst factions."],
	["BATTLEGROUNDS PLUS SOUTH+", "Plus South's rules, its own decks."],
]


## Plus South+'s own versions of cards: a book card by the left name plays as the right one there.
## The Elf cards are the Dwarves there (the user's, 2026-11-27): the Dwarf set's versions of them.
const SOUTH_PLUS_SWAP := {
	"Tranquility": "Book of Tranquility",
	"Tranquility Artifact": "Book of Tranquility",  # (Its first name; decks saved with it.)
	"Dwarvish Warrior / Thane of Warriors": "Dwarvish Warrior / Thane of Training",  # (Renamed.)
	"Defiant Elf / Ezuri, Renegade Leader": "Exploring Dwarf / Invading Thane",
	"Llanowar Elves / Priestess of Titania": "Apprentice Craftsman / Foreman Craftsman",
	"Gorilla Chieftain / Ancient Silverback": "Cave Ogre Emissary / Ancient Cave Troll",
}


## Plus South+ charge spells (the user's, 2026-11-27): press to start at CHARGE_START mana, hold the
## button and X goes up 1 every CHARGE_FRAMES while there's mana for it; let go and it casts in
## CHARGE_CAST frames, paying X, with X as its number (Slagstorm X to every creature...).
const CHARGE_CARDS := ["Slagstorm", "Scorching Missile", "Inferno", "Magma Giant"]
const CHARGE_START := 3
const CHARGE_FRAMES := 30
const CHARGE_CAST := 30


## Scorching Missile charges in twos (the user's: never an odd X): it starts at 4 and goes up 2 a step.
static func charge_step(id: int) -> int:
	return 2 if CARDS[id]["n"] == "Scorching Missile" else 1


## The X a charge spell starts at: CHARGE_START, rounded up to its step (Scorching Missile 4); a
## creature (Magma Giant) starts at its own cost.
static func charge_start(id: int) -> int:
	if CARDS[id].has("charge_from"):
		return int(CARDS[id]["charge_from"])  # (Magma Giant, Inferno: from 3.)
	if CARDS[id]["k"] == CREATURE:
		return int(CARDS[id]["cost"])
	var st := charge_step(id)
	return (CHARGE_START + st - 1) / st * st


## True if card id is a charge spell in play mode `mode` (Plus South+ only).
static func is_charge(id: int, mode: int) -> bool:
	return mode == MODE_SOUTH_PLUS and id >= 0 and CARDS[id]["n"] in CHARGE_CARDS


## The Elves' single cards, offered in Plus South+ next to the Dwarves (the user's, 2026-11-27): no
## multi-spell upgrades, like Traditional's.
const SOUTH_PLUS_SINGLES := ["Llanowar Elves", "Priestess of Titania", "Defiant Elf", "Elvish Warrior", "Giant Spider", "Living Hive",
	"Rushwood Elemental", "Avatar of Might", "Gorilla Chieftain", "Ancient Silverback",
	"Rolling Boulder Elemental / Element of Honor"]  # (And the Dwarves' Rolling Boulder stays.)


## Cards Plus South+ leaves out altogether (the user's, 2026-11-27).
const SOUTH_PLUS_OUT := ["Lightning Bolt", "Shock", "Elvish Prosperity", "Elvish Tranquility", "Elvish Obsession", "Avatar of Elves"]
## Green cards put to one side in Plus South+ (the user's, 2026-11-28: probably not coming back, kept
## to look at later; the spreadsheet's "South+ set aside" tab). Out of South+ like SOUTH_PLUS_OUT; the
## other modes keep them.
const SOUTH_PLUS_ASIDE := ["Forbidden Focus", "Forced Return", "Stream of Life", "Serenity", "Hurricane", "Woodland Druid",
	"Grizzly Bears", "Ironroot Treefolk", "Craw Wurm", "Concordant Crossroads", "Regeneration",
	# Red, white, blue and black (the user's, 2026-11-28).
	"Pyroclasm", "Fireball", "Foundry Street Goblin", "Goblin Arsonist", "Goblin Balloon Brigade", "Subterranean Scout",
	"Wall of Fire", "Akroan Sergeant", "Scab-Clan Berserker", "Enthralling Victor", "Skyraker Giant", "Ember Maw",
	"Hill Giant", "Manabarbs", "Shivan Dragon",
	"Holy Day", "Healing Salve", "Swords to Plowshares", "Hymn to Tourach", "Terror", "Drain Life", "Frost Breath",
	"Psionic Blast", "Savannah Lions", "Wall of Air", "Mesa Pegasus", "Black Knight", "Wall of Bone", "Winged Drake",
	"Hypnotic Specter", "Phantom Warrior", "Wall of Swords", "Ivory Tower", "Unholy Strength", "Feedback",
	"Circle of Protection", "Crusade", "Bad Moon", "Levitation"]


## The mode whose rules and card pool `mode` plays by (Plus South+ is Plus South's).
static func rules_mode(mode: int) -> int:
	return MODE_SOUTH if mode == MODE_SOUTH_PLUS else mode


## The colours a caster can pick in play mode `mode`: Magic's five, or the six Duelyst factions.
static func mode_colors(mode: int) -> Array:
	return DUELYST_FACTIONS if mode == MODE_DUELYST else MAGIC_COLORS


## A saved mode name ("TRADITIONAL", "SOUTH"...; old "PLUS" is South) as a mode, or `fallback`.
static func mode_of_key(key: String, fallback: int) -> int:
	key = key.to_upper()
	if key == "PLUS":
		return MODE_SOUTH
	var m := MODE_KEYS.find(key)
	return m if m >= 0 else fallback


## The original Battlegrounds' cards (the manual's spell listing plus the user's additions), as
## single cards: the split / multi versions aren't in Traditional.
const TRADITIONAL_CARDS := ["Primeval Titan", "Irencrag Feat", "Death's Shadow", 
	"Infest", "Vicious Hunger", "Dark Banishing", "Hellfire", "Soul Feast", "Carnophage",
	"Harbinger of Night", "Death's-Head Buzzard", "Krovikan Vampire", "Juzam Djinn", "Sengir Vampire",
	"Havoc Demon", "Liability", "No Mercy", "Reaver Demon", "Plague Winds",
	"Unsummon", "Mage's Guile", "Counterspell", "Deluge", "Spelljack", "Mana Short", "Clone",
	"Horned Turtle", "Winged Drake", "Fighting Drake", "Air Elemental", "Mahamoti Djinn",
	"Pendrell Mists", "Cowardice", "Tidal Kraken", "Time Stretch",
	"Run Wild", "Giant Growth", "Untamed Wilds", "Tranquility", "Overrun", "Defiant Elf",
	"Llanowar Elves", "Elvish Warrior", "Priestess of Titania", "Giant Spider", "Gorilla Chieftain",
	"Rushwood Elemental", "Ancient Silverback", "Avatar of Might", "Living Hive", "Biorhythm",
	"Engulfing Flame", "Reckless Charge", "Scorching Missile", "Threaten", "Inferno", "Raging Goblin",
	"Goblin Hero", "Goblin King", "Goblin Sky Raider", "Retromancer", "Magma Giant", "Volcanic Dragon",
	"Fervor", "Gratuitous Violence", "Tephraderm", "Insurrection",
	"Guided Strike", "Spiritualize", "Warrior's Honor", "Demystify", "Wrath of God", "Suntail Hawk",
	"Youthful Knight", "Thunder Spirit", "Blessed Orator", "Venerable Monk", "Warrior Angel",
	"Angel of Retribution", "Test of Endurance", "Divine Presence", "Serra Avatar", "Blessed Wind",
]
## The Dwarf set (New Battlegrounds only).
const DWARF_CARDS := [
	"Dwarven War Axe",
	"Exploring Dwarf", "Invading King", "Exploring Dwarf / Invading King", "Apprentice Craftsman",
	"Foreman Craftsman", "Apprentice Craftsman / Foreman Craftsman", "Dwarvish Warrior",
	"Dwarven Knights", "Dwarvish Dragoon", "Dwarven Knights / Dwarvish Dragoon", "Dwarven Cavalry",
	"Cave Ogre Emissary", "Ancient Cave Troll", "Cave Ogre Emissary / Ancient Cave Troll",
	"Rolling Boulder Elemental", "Element of Honor", "Rolling Boulder Elemental / Element of Honor",
	"Dwarvish Expansion", "Dwarvish Remembrance", "Dwarvish Arm Day", "Dwarvish Leg Day",
	"Dwarvish Mining", "Dwarvish Refining", "Dwarven Podium", "Dwarvish Tranquility", "Dwarven Artifact",
]


## True if card id can go in a book built for play mode `mode`.
static func in_mode(id: int, mode: int) -> bool:
	var cd: Dictionary = CARDS[id]
	if mode == MODE_SOUTH_PLUS and cd["n"] in SOUTH_PLUS_SINGLES:
		return true  # The Elves' single cards (hidden in Plus South, where they're multi-spell forms).
	if mode == MODE_SOUTH_PLUS and (cd["n"] in SOUTH_PLUS_OUT or cd["n"] in SOUTH_PLUS_ASIDE):
		return false  # Not in Plus South+ at all (or set aside for now).
	if mode == MODE_SOUTH_PLUS and SOUTH_PLUS_SWAP.has(cd["n"]):
		return false  # Plus South+ has its own version (the Book of Tranquility, the Dwarves).
	if mode == MODE_SOUTH_PLUS and cd["n"] in SOUTH_PLUS_SWAP.values():
		return not cd.get("hidden", false)  # Its versions (Dwarf cards aren't in Plus South).
	if cd.has("only") and MODE_SOUTH_PLUS in cd["only"]:
		return mode == MODE_SOUTH_PLUS and not cd.get("hidden", false)
	mode = rules_mode(mode)
	if cd.get("token", false) or cd.get("winds", false):
		return false
	# Duelyst is its own set: its cards only there, and only its cards there.
	if mode == MODE_DUELYST or cd.get("duelyst", false):
		return mode == MODE_DUELYST and cd.get("duelyst", false) and not cd.get("hidden", false)
	if is_final():
		return id in FINAL_IDS and not cd.get("hidden", false)  # One card set, whatever the mode.
	if cd.has("only") and not mode in cd["only"]:
		return false
	match mode:
		MODE_TRADITIONAL:
			return cd["n"] in TRADITIONAL_CARDS
		MODE_NORTH, MODE_SOUTH:
			return not cd.get("hidden", false) and not cd["n"] in DWARF_CARDS
	return not cd.get("hidden", false)


## The cards of colour c a book for play mode `mode` can have, in the colour's priority order
## (Traditional's single cards included even though they're hidden elsewhere).
static func mode_cards_of_color(c: int, mode: int) -> Array:
	if mode != MODE_TRADITIONAL:
		var out := cards_of_color(c).filter(func(id): return in_mode(id, mode))
		if mode == MODE_SOUTH_PLUS:
			for n in SOUTH_PLUS_SINGLES:
				var sid := card_id_any(str(n))
				if sid >= 0 and CARDS[sid]["c"] == c and not sid in out:
					out.append(sid)  # The Elves' single cards (hidden in the priority lists).
		# Either-colour cards (Deus of Calamity: red or green) show under their other colour too.
		for i in CARDS.size():
			if CARDS[i].has("hybrid") and CARDS[i]["c"] != c and c in CARDS[i]["hybrid"] 					and not CARDS[i].get("hidden", false) and in_mode(i, mode):
				out.append(i)
		return out
	var out := []
	for i in CARDS.size():
		if CARDS[i]["c"] == c and in_mode(i, mode):
			out.append(i)
	return out


## Character wiz's play mode: a pre-made character's or caster's "mode" (pre-made characters are
## Plus South, casters Modern unless they say); a wizard head with a Workshop book is New.
static func character_mode(wiz: int) -> int:
	var pc := precon(wiz)
	return pc.get("mode", MODE_NEW) if not pc.is_empty() else MODE_NEW


## Cards put in early as stand-ins (the first test pool, the Walls, the sample equipment), not from
## the user's designs: the book builders show them in (parentheses).
const TEST_CARDS := [
	"Savannah Lions", "Healing Salve", "White Knight", "Crusade", "Serra Angel", "Swords to Plowshares",
	"Disenchant", "Mesa Pegasus", "Circle of Protection", "Ivory Tower", "Holy Day", "Wall of Swords",
	"Prodigal Sorcerer", "Phantom Warrior", "Levitation", "Frost Breath", "Psionic Blast", "Wind Drake",
	"Control Magic", "Feedback", "Wall of Air",
	"Drudge Skeletons", "Hypnotic Specter", "Bad Moon", "Sengir Vampire", "Terror", "Soul Feast",
	"Black Knight", "Pestilence", "Unholy Strength", "Drain Life", "Wall of Bone", "Hymn to Tourach",
	"Lightning Bolt", "Hill Giant", "Shivan Dragon", "Pyroclasm", "Goblin Balloon Brigade", "Fireball",
	"Manabarbs", "Shock", "Wall of Fire", "Volcanic Dragon",
	"Craw Wurm", "Hurricane", "Stream of Life", "Ironroot Treefolk", "Regeneration",
	"Concordant Crossroads", "Thornblade", "Barkhide Armor", "Oakheart Shield",
]

## The Plus South set (none are in Traditional), in two groups. The single-colour ones are in for
## now but marked with a * in the book builders; the gold (two- and three-colour) ones are the keepers.
const SOUTH_MONO := [
	"Bogardan Hellkite", "Dragonstorm", "Sower of Temptation", "Thoughtseize", "Spreading Seas",
	"Primeval Titan", "Inferno Titan", "Slagstorm", "Eternal Dragon",
]
const SOUTH_MULTI := [
	"Siege Rhino", "Loxodon Hierarch", "Lightning Helix", "Bloodbraid Elf", "Bituminous Blast",
	"Glare of Subdual", "Ink Shield", "Vraska's Stoneglare", "Trestle Troll",
	"Esper Charm", "Jund Charm",
]


## How a card reads in the book builders: "4 · Name 3/3", stand-ins in (parentheses), and a
## multi-spell or flip card as its two cards on two lines, the second with its cost in brackets
## ("4 · Cave Ogre Emissary 3/3 /" then "Ancient Cave Troll 6/5 (6)").
static func book_label(id: int) -> String:
	var cd: Dictionary = CARDS[id]
	var one := func(k: int) -> String:
		var c: Dictionary = CARDS[k]
		return c["n"] + (" %d/%d" % [c["p"], c["t"]] if c["k"] == CREATURE else "")
	var text: String
	var forms: Array = cd.get("forms", [])
	if forms.size() == 2:
		text = "%d · %s /
%s (%d)" % [CARDS[forms[0]]["cost"], one.call(forms[0]), one.call(forms[1]), CARDS[forms[1]]["cost"]]
	elif forms.size() > 2:
		text = "%d · %s /
up to %s (%d)" % [cd["cost"], one.call(forms[0]), one.call(forms[-1]), CARDS[forms[-1]]["cost"]]
	elif cd.has("low_form_id") and forms.size() == 1:
		var low: int = cd["low_form_id"]
		text = "%d · %s /
%s (%d when behind)" % [CARDS[forms[0]]["cost"], one.call(forms[0]), one.call(low), CARDS[low]["behind"][1]]
	elif cd.has("flip_id"):
		text = "%d · %s /
flips to %s (%d)" % [cd["cost"], one.call(id), one.call(cd["flip_id"]), CARDS[cd["flip_id"]]["cost"]]
	elif is_gold(id):
		text = "%s · %s (gold)" % [cost_text(id), one.call(id)]
	else:
		text = "%d · %s" % [cd["cost"], one.call(id)]
	if cd["n"] in TEST_CARDS and not cd["n"] in TRADITIONAL_CARDS:
		text = "%d · (%s)" % [cd["cost"], one.call(id)]
	if cd["n"] in SOUTH_MONO:
		text += " *"  # Single-colour Plus South card: in for now, under review.
	return text


## The spell book page card id sits on: its type's, unless it says otherwise ("page": Dwarven Podium
## is an enchantment kept with the sorceries, its flip side being one).
static func page_of(id: int) -> int:
	return CARDS[id].get("page", CARDS[id]["k"])


## The creature type a leader (Ezuri / Invading King) rallies or a Foreman counts: the card's
## "tribe", Elf when it has none.
static func tribe(id: int) -> String:
	return CARDS[id].get("tribe", "Elf")


## Card names that have since become forms of a combined card -> that card, so saved books still
## find them.
const RENAMED := {
	"Dwarvish Tranquility": "Dwarven Podium",
	"Rolling Boulder Elemental": "Rolling Boulder Elemental / Element of Honor",
	"Element of Honor": "Rolling Boulder Elemental / Element of Honor",
}


## The id of the (non-hidden) card called `name`, or -1.
static func card_id(name: String) -> int:
	for i in CARDS.size():
		if CARDS[i]["n"] == name and not CARDS[i].get("hidden", false):
			return i
	for i in CARDS.size():
		if CARDS[i].get("base_n", "") == name and not CARDS[i].get("hidden", false):
			return i  # Final build: a card renamed there, by its old name.
	return -1


## The raw custom creature entries saved in `path` (an Array of Dictionaries), or [].
static func read_custom(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Array else []


## A card dictionary for a saved custom entry: a creature, or an item ("type": "item"). JSON uses
## names for colour, role, keywords, ability and slot; numbers may come back as floats.
static func custom_card(e: Dictionary) -> Dictionary:
	match str(e.get("type", "creature")):
		"item":
			# Older Workshop items: an enchantment named by its slot.
			var ench := e.duplicate()
			ench["effect"] = str(e.get("slot", "weapon"))
			return custom_enchantment(ench)
		"sorcery":
			return custom_sorcery(e)
		"enchantment":
			return custom_enchantment(e)
	var mask := 0
	for k in KEYWORDS:
		if k[1] in e.get("keywords", []):
			mask |= k[0]
	var ability: String = e.get("ability", "none")
	var card := {
		"n": str(e.get("name", "New Creature")),
		"c": maxi(COLOR_NAMES.find(str(e.get("color", "WHITE")).to_upper()), 0),
		"cost": clampi(int(e.get("cost", 1)), 0, 12), "k": CREATURE,
		"p": clampi(int(e.get("power", 1)), 0, 20), "t": clampi(int(e.get("toughness", 1)), 1, 20),
		"fly": bool(e.get("flying", false)), "kw": mask,
		"spd": clampi(int(e.get("speed", 10)), 4, 16), "size": clampi(int(e.get("size", 0)), 0, 2),
		"fx": ABILITIES.get(ability, FX_NONE), "v": 300 if ability == "mana" else 0,
		"role": maxi(ROLE_NAMES.find(str(e.get("role", "attacker"))), 0),
		"rank": clampi(int(e.get("rank", 13)), 1, 99),
		"art": [str(e.get("sprite", "k_green")), float(e.get("scale", 1.0)), str(e.get("tint", "ffffff"))],
		"types": e.get("types", []),
		"regen": clampi(int(e.get("regen", 0)), 0, 12),
		"custom": true,
	}
	var up_cost := clampi(int(e.get("up_cost", 0)), 0, 12)
	if up_cost > card["cost"]:
		card["up_cost"] = up_cost
		card["up_p"] = clampi(int(e.get("up_power", card["p"])), 0, 20)
		card["up_t"] = clampi(int(e.get("up_toughness", card["t"])), 1, 20)
	if bool(e.get("legendary", false)):
		card["legend"] = true
	card["txt"] = creature_text(card, ability)
	if card.get("legend", false):
		var alt: Dictionary = e.get("legend_spell", {})
		card["txt"] = "Legendary. " + card["txt"] + " While it's out: %s (%d)." % [str(alt.get("name", "Spell")), int(alt.get("cost", 1))]
	return card


## The spell a legendary creature's slot turns into while it's on the board: a Workshop sorcery,
## hidden (never in a colour list, only reached through its creature's "alt").
static func legend_spell(e: Dictionary, creature: Dictionary) -> Dictionary:
	var alt: Dictionary = e.get("legend_spell", {}).duplicate()
	alt["name"] = str(alt.get("name", creature["n"] + "'s Gift"))
	alt["color"] = COLOR_NAMES[creature["c"]]
	var card := custom_sorcery(alt)
	card["hidden"] = true
	card["rank"] = 99
	return card


## A Workshop sorcery: an effect (SPELL_EFFECTS), an amount and target tags.
static func custom_sorcery(e: Dictionary) -> Dictionary:
	var eff := str(e.get("effect", "damage"))
	var tags: Array = e.get("targets", [])
	if LEGACY_SPELLS.has(eff):
		if tags.is_empty():
			tags = LEGACY_SPELLS[eff][1]
		eff = LEGACY_SPELLS[eff][0]
	if not SPELL_EFFECTS.has(eff):
		eff = "damage"
	if tags.is_empty():
		tags = SPELL_EFFECTS[eff][0]
	var amount := clampi(int(e.get("amount", 2)), 1, 20)
	var who: String = ", ".join(tags) if not tags.is_empty() else "you"
	var text: String = SPELL_EFFECTS[eff][1]
	return {
		"n": str(e.get("name", "New Sorcery")),
		"c": maxi(COLOR_NAMES.find(str(e.get("color", "WHITE")).to_upper()), 0),
		"cost": clampi(int(e.get("cost", 1)), 0, 12), "k": SORCERY,
		"fx": FX_SPELL, "eff": eff, "v": amount, "aim": tag_mask(tags),
		"txt": text.replace("{n}", str(amount)).replace("{t}", who),
		"rank": clampi(int(e.get("rank", 13)), 1, 99), "custom": true,
	}


## A Workshop enchantment: an ongoing effect (ENCHANT_EFFECTS) with an amount. Items (weapon /
## armor / shield) are enchantments too.
static func custom_enchantment(e: Dictionary) -> Dictionary:
	var key := str(e.get("effect", "crusade"))
	if not ENCHANT_EFFECTS.has(key):
		key = "crusade"
	var spec: Array = ENCHANT_EFFECTS[key]
	var amount := clampi(int(e.get("amount", 1)), 1, 30)
	var card := {
		"n": str(e.get("name", "New Enchantment")),
		"c": maxi(COLOR_NAMES.find(str(e.get("color", "WHITE")).to_upper()), 0),
		"cost": clampi(int(e.get("cost", 1)), 0, 12), "k": ENCHANTMENT, "fx": spec[0],
		"v": amount * 60 if spec[1] == "seconds" else amount, "amt": amount, "eff": key,
		"rank": clampi(int(e.get("rank", 13)), 1, 99), "custom": true,
	}
	var text: String = spec[3]
	card["txt"] = text.replace("{n}", str(amount))
	return card


## "3/3. Flying, lifesteal. Defender. Pings at range." from a creature's fields.
static func creature_text(card: Dictionary, ability := "none") -> String:
	var parts := ["%d/%d." % [card["p"], card["t"]]]
	var words := []
	if card["fly"]:
		words.append("flying")
	for k in KEYWORDS:
		if card.get("kw", 0) & k[0]:
			words.append(k[1].to_lower())
	if not words.is_empty():
		var w: String = ", ".join(words)
		parts.append(w.substr(0, 1).to_upper() + w.substr(1) + ".")
	var role: int = card.get("role", ATTACKER)
	if role != ATTACKER:
		parts.append(ROLE_NAMES[role].capitalize() + ".")
	if ABILITY_TEXT.get(ability, "") != "":
		parts.append(ABILITY_TEXT[ability])
	if card.get("regen", 0) > 0:
		parts.append("Regenerate %d." % card["regen"])
	if card.has("up_cost"):
		parts.append("Empowered (%d): %d/%d." % [card["up_cost"], card["up_p"], card["up_t"]])
	return " ".join(parts)


## The card ids of one colour, in priority order. Custom creatures go in at their "rank"
## (1 = top of the list), pushing the cards below them down.
static func cards_of_color(c: int) -> Array:
	if is_final() and c in MAGIC_COLORS:
		# The final game: its own cards of that colour, in the Final Game tab's order.
		return FINAL_IDS.filter(func(id): return CARDS[id]["c"] == c and not CARDS[id].get("hidden", false))
	var out := []
	var customs := []
	for i in CARDS.size():
		if CARDS[i]["c"] == c and not CARDS[i].get("hidden", false):
			(customs if CARDS[i].get("custom", false) else out).append(i)
	customs.sort_custom(func(a, b): return CARDS[a]["rank"] < CARDS[b]["rank"] or (CARDS[a]["rank"] == CARDS[b]["rank"] and a < b))
	for id in customs:
		out.insert(clampi(CARDS[id]["rank"] - 1, 0, out.size()), id)
	return out


## The 12-card spell book for colours in pick order: BOOK_SIZE / colours from the top of each
## colour's list, sorted into [sorceries, creatures, enchantments]. Each type runs cheapest first
## (left to right, then onto the next page); equal costs go in colour pick order, then priority.
static func book_of(order: Array) -> Array:
	var book := [[], [], []]
	if order.is_empty():
		return book
	var per: int = BOOK_SIZE / order.size()
	var ids := []
	for c in order:
		var list := cards_of_color(c)
		for n in mini(per, list.size()):
			ids.append(list[n])
	return book_from_ids(order, ids)


## Sorts a set of cards into [sorceries, creatures, enchantments], each cheapest first; equal costs
## go in colour pick order, then priority.
static func book_from_ids(order: Array, ids: Array) -> Array:
	var book := [[], [], []]
	var key := {}  # card id -> cost * 10000 + pick position * 100 + priority
	for ci in order.size():
		var list := cards_of_color(order[ci])
		for n in list.size():
			key[list[n]] = CARDS[list[n]]["cost"] * 10000 + ci * 100 + n
	for id in ids:
		book[page_of(id)].append(id)
	for q in book:
		q.sort_custom(func(a, b): return key.get(a, 0) < key.get(b, 0))
	return book


## A character's spell book: its precon or Workshop book, else the cut of `order`'s colours.
static func book_for(wiz: int, order: Array) -> Array:
	var fixed := fixed_book(wiz)
	if not fixed.is_empty():
		if fixed.get("ordered", false):
			# Laid out in Spell Books' Edit Spellbook: each page keeps the player's slot order.
			var book := [[], [], []]
			for id in fixed["cards"]:
				book[page_of(id)].append(id)
			return book
		return book_from_ids(fixed["order"], fixed["cards"])
	return book_of(order)


## A creature card's role (ATTACKER unless it says otherwise).
static func role_of(id: int) -> int:
	return CARDS[id].get("role", ATTACKER)


## All the cards of a book, flattened (for listing).
static func book_cards(order: Array) -> Array:
	var out := []
	for q in book_of(order):
		out.append_array(q)
	return out


## The most mana (and the highest maximum) one colour line can have with `colours` colours.
## Traditional has no split: every colour line goes up to 12.
static func line_cap(colours: int, mode := -1) -> int:
	if mode == MODE_TRADITIONAL:
		return CRYSTALS_MAX
	return CRYSTALS_MAX / maxi(colours, 1)


static func color_count(mask: int) -> int:
	var n := 0
	for c in COLOR_COUNT:
		n += (mask >> c) & 1
	return n
