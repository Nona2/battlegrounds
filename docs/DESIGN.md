# Battlegrounds demo: design

A small online demo in the spirit of *Magic: The Gathering Battlegrounds* (Xbox, 2003):
two wizards in an overhead arena, real-time, collecting mana and casting creatures and spells.

## Agreed with the user

- itch.io HTML build, WebRTC online play with delay-based rollback (same netcode as Starward /
  Iron Dawn), plus vs CPU and local 2P.
- **vs CPU select:** P1 picks their wizard and readies, then picks the CPU's wizard (and colours)
  with the same controls. Readying the CPU with no colours lets it pick its own; Y goes back to P1.
- All five colours (white, blue, black, red, green).
- **Stealing crystals:** you can run onto the enemy's half (burning as usual) and grab their crystal.
  You get it (+1 maximum and +1 mana on your next line, and it counts as one of your crystals). They
  don't lose one: a new crystal appears after the wait they'd have had for picking it up (their
  second stolen: 6 s), and their count doesn't go up.
- **First mana crystal** is in the same spot for both wizards (mirrored): ahead of them toward the
  net and higher up the court. The ones after it are random.
- **Winds of Fate** (first pass): Y on the top spell menu opens a page of colourless cards, one
  sorcery (X), one creature (A) and one enchantment or equipment (B), Y to go back.
  - **The wind** blows from any of 16 directions (N, NNE, NE, ENE, E... NNW). It holds for a
    random 10-30 s (never longer than 30 s), then turns to another. The direction shows under the
    timer as a compass needle and its name.
  - Each cardinal (N, E, S, W) has its own three cards. Between two cardinals the page mixes them,
    re-drawn each time the wind turns, the same for both wizards: one step off a cardinal (NNE) at
    least two of the three come from the near one (N) and the third is 50/50, so 50% all north;
    halfway (NE) each is 50/50 but at least one comes from each side (never all one).
  - At the start of each duel each cardinal is dealt one sorcery, one creature and one enchantment
    from the pool, the same for both wizards, drawn at random, never the same card for two
    cardinals.
  - **For now only creatures are dealt** (`Data.WINDS_TYPES`): the sorcery (X) and enchantment (B)
    slots are empty. Their pools below stay defined for later.
  - **The pool** (`Data.WINDS_POOL`, the user's lists). Sorceries: 1: 1 damage to the nearest
    enemy creature; 2: gain 2 aura; 3: 3 damage to the
    nearest enemy; 4: gain a large crystal; 5: 5 damage to the farthest enemy (creatures first, the
    wizard if there are none); 6: heal 4; 7: 2 damage to every enemy; 8: the wind changes now;
    9: the wind holds for 30 s; 10: destroy the enemy's large crystal (a new one comes after its
    usual wait). Creatures:
    1: 1/1 defender; 2: 2/2 attacker; 3: 3/3 attacker; 4: 4/4 defender; 5: 4/4 flying defender;
    6: 6/6 attacker; 7: 5/5 backliner with every creature type; 8: 6/6 flying attacker;
    9: 9/9 defender; 10: 10/10 attacker. The user's enchantments (drawn at random like the
    creatures): 1: sword, +1 damage, breaks after 1 hit; 2: podium, +2 armor and 10% slower;
    3: podium, every sorcery costs 1 more (both wizards); 4: shield, +1 life per blocked hit;
    5: armor, +2 armor and a divine shield (the wizard's next hit does nothing); 6: weapon with
    lifesteal (no damage bonus; punches heal you for what they deal), breaks after 2 hits; 7: weapon, +2 damage, a kill with it gives a large crystal;
    8: podium, every creature's base power is 1 (buffs like Giant Growth still add on top).
  - Colourless costs are paid from any mana (the fullest line first) for now; a colourless
    enchantment takes any free podium.
- **Seasons** (first pass): every character has one of the four (Spring, Summer, Autumn, Winter),
  never none. It's chosen when you build a caster on the Spell Books screen and kept hidden: the
  select screen only says it's chosen, never which. Pre-made characters and wizard heads are Spring
  for now. Only Spring has its Avatar and Warden so far; the other three have none yet. Spring gives every Winds of Fate card a second cast: with 10 or more mana (any
  colours) the card comes out as that season's Avatar instead. The Winds page shows "10: Avatar of
  Spring" on each card.
  - **Avatar of Spring** (10): a 1/1 that's +1/+1 for each different creature card its owner has
    summoned this duel (repeats don't count; different forms, like Llanowar Elves and Priestess of
    Titania, do). When it's summoned it fires one 1-damage homing bolt per point of power, each at
    a random enemy (creature or wizard); they can't be blocked.
  - **Warden of Spring** (7: 7/9 legendary defender, reach): once a player's Avatar of Spring has been
    summoned, every Winds card they're offered becomes the Warden, and nothing else, until a Warden
    of theirs has been summoned and has died; then the Winds open up again (normal cards and the
    Avatar). Only one Warden at a time.
- **Voices** (only Maraxus's pack for now, sounds/<Character>/; see docs/LATER.md): they say a spell's name when they
  start casting it, Intro as a duel starts (P2 a beat after P1), Victory / Defeat at the end, a hurt
  sound by how much life they lost (Minor 1-2, Medium 3-4, Major 5+), and a Taunt (1, 2, 3 in turn,
  at most every 8 s) when they hurt the enemy wizard. Hurt sounds have their own channel so they
  don't cut a spell's name off.
- **Enchantment podiums** (as in the original game, but three instead of two): three round pedestals
  along the top of each wizard's half, in their colour. Each podium has a colour and takes one
  enchantment of that colour: mono, all three are its colour; two colours, the dominant colour
  (picked first, which also gets the first crystal) has two and the other one; three colours, one
  each. An enchantment can be cast again while a copy is up. With no free podium of its colour, a new
  enchantment replaces the oldest one on that colour's podiums that isn't another copy of the same
  card (taking it down, as if dispelled): with 1, 2 and 3 up, casting 1 again takes down 2. Winds of Fate (colourless) enchantments go on a random
  open podium of any colour, or replace a random one if none is open. Equipment is worn,
  not placed, so it doesn't use a podium.
- **Mana regeneration:** each line refills 1 mana every 5 s, up to its maximum. (Scaling it with the
  maximum was tried and gave too much mana too early: four Volcanic Dragons in no time.)
- **Bodies and spells counters** (a new resource for cards to use later): each wizard's count of
  their creatures that have died (tokens included; a taken creature counts for its real owner) and
  of sorceries and enchantments they've cast (counted when the spell goes off). Shown under each
  life panel as a tombstone and a scroll with the numbers.
- **Mana bar:** one row of pips per colour, no colour letter in front, bigger pips in groups of
  three (a gap and a faint line between groups); a small arrow marks the row the next crystal feeds.
- **Mana elves drop their mana:** Llanowar Elves and Priestess of Titania no longer add mana
  straight to your pool; they drop green mana shards just in front of them (Priestess: one per Elf of
  yours)
  that you walk over to pick up. Shards have no colour (unless a card says so): each is a third of
  a mana on your emptiest line (in pick order when tied), like a death shard.
- **Creature limit:** a wizard can have 7 creatures out at once; creature cards can't be cast past
  that. Tokens (Living Hive's Insects) don't count toward it.
- **Equipment row:** under each life panel (between the mana and the enchantment list) a box for
  each item equipped (empty slots show nothing): the item's name and bonus, its durability as pips,
  and Multani's Arm's number in a big green badge (also shown in a badge over the wizard, with
  durability pips, bigger while guarding). The enchantment list below shows only enchantments.
- **Equipment glows:** armor glows round the wizard's head, a weapon on the punching fist, a shield
  on the other fist.
- **Equipment** (weapon, armor, shield: one of each, worn by the wizard, cast like enchantments).
  Weapons add to your punch; armor procs when you're hit; shields proc when you block. Items can
  have durability: each use costs 1 and they break at 0 (shown on the HUD list). Test items, 1 green
  each, durability 2: Thornblade (+1 punch damage; a punch that hits uses 1), Barkhide Armor (soaks
  up to 4 of a hit, uses 1), Oakheart Shield (a blocked hit does nothing at all, uses 1).
- **Mana shards:** a dying creature bursts into (cost + 1) / 2 shards (at least 1) right around where
  it fell. Walking over one gives a third of a mana to your emptiest line (it fills that much of the
  line's refill, so three make a pip, and one can finish a pip that's part-way), never past its
  maximum (so it's a refill, not a crystal); while every line is full you can't pick it up. They last 15 s. Normal
  regeneration is unchanged.
- **Flyers and ground creatures pass each other by:** a flyer only fights flyers; a ground creature
  can only fight a flyer if it has reach or is ranged.
- **Creatures leap at wizards:** once as close as a wizard's punch reaches (so anything you can
  punch can come at you: a 1/1 can be punched dead first, a 2/2 can't), a creature jumps at them,
  homing in over its windup, so backing away doesn't escape it (a block or a well-timed dodge
  still does). No combat rounds against wizards: one blow, then it re-forms at its portal.
- **Pick up to three colours** (the original allowed two). One or two is fine too.
- Use the user's art (`art/`).
- **The arena is a court, like the original:** each wizard owns a half. Crossing the net onto the
  enemy's half hurts (1 life every 2/3 s while you stay there).
- **Summoning portals:** a creature leaves a portal where it was summoned. It walks at the enemy
  wizard, fighting enemy creatures it meets; after every fight (or hit on the wizard) it
  dematerializes and forms again at its portal, then sets off again.
- **Spell menu like the original's pad controls:** every card is a sorcery, a creature or an
  enchantment. X / A / B open sorceries / creatures / enchantments; inside one, three cards sit
  on X / A / B, LT / RT flip to the second page, and Y goes back up a level. LB attacks, RB is
  the shield (block). Dodge is on the left-stick click (the triggers are taken by paging).
- **Spell Books screen** (title menu): build your own casters before a match. A caster is a name,
  a head (one of the wizards' art), one to three colours in order (the first is dominant: two
  podiums, first crystal) and up to 12 cards of those colours, at most 9 of a type, from every card
  in the game (the pre-made characters' included), and a voice (any character with voice lines,
  for now Maraxus or Multani). Saved casters appear on the select screen after
  the pre-made characters, colours and season set ("Your spell book"). Saved in the browser's storage on
  itch.io; built in the Godot editor they ship with the game instead.
- **Play modes:** the title menu opens on the mode choice, laid out as a compass: Traditional
  Battlegrounds (west), Battlegrounds Plus North (north: Hearthstone cards added), Battlegrounds Plus
  South (south: Magic expanded), Modern Battlegrounds (east: the user's own, with the Dwarves); then the usual buttons (vs CPU, 2 players,
  Online, Spell Books, Workshop) with a "Mode: ... (change)" button on top. Duels play the picked
  mode; online it's P1's (both games open on a mode screen that P1's game steps through its
  inputs, so the two agree). Esc (or a pad's B or Back / Select) goes up a menu: Online -> the buttons -> the mode
  choice; from Spell Books or the Workshop back to the title menu. Spell Books works with a pad: the d-pad / stick moves between everything, A picks / ticks /
  opens a dropdown, B goes back, LB jumps to the caster list, RB to the cards, Start saves, and A
  on the name box opens on-screen letters. Spell Books builds for the picked mode: it lists only that mode's
  casters and saves new ones in it (no Mode dropdown). Every character
  belongs to one mode and the select screen only shows that mode's: a Spell Books caster has a
  Mode (its card list shows only that mode's cards); pre-made characters are Plus South, casters
  saved before modes are Modern. **Traditional:** the original game's cards (Data.TRADITIONAL_CARDS: the
  manual's spell listing plus Living Hive, Biorhythm, Serra Avatar, Blessed Wind, Tidal Kraken, Time
  Stretch, Tephraderm, Insurrection, Reaver Demon, Plague Winds), all single cards (no multi-spells,
  no flip cards), no Winds of Fate, no life cap (life can heal past 20 without limit), no mana
  split (every colour line goes up to 12; crystals keep coming until all lines are full, so no
  card is ever unpayable: Spell Books shows no red ✗ there),
  the old cast timing (0.5 s per mana paid: a 1-mana spell 0.5 s, a 9-mana one 4.5 s; a card's own
  cast time still wins, like Spelljack's),
  at most 2 colours, and books of at most 10 cards (at most 9
  sorceries, 7 creatures, 4 enchantments; no per-colour split). **Plus North / Plus South:** every card but the Dwarf set for now (their own cards are to come).
  **Plus South rules:** up to 4 colours, 12 cards split between them (crystals and cards per colour:
  12 mono, 6 two colours, 4 three, 3 four). Plus North and Modern: up to 3 colours, 12 split.
  **Modern:** every card.
  The mode is in the Sim state (`s["mode"]`), so online both players play the same one.
- **Select screen:** only characters with a spell book can be picked: the pre-made characters,
  your Spell Books casters, and any wizard head given a Workshop book.
- **Book limits:** a built spell book (Spell Books, Workshop) holds 12 cards split between its
  colours: up to 12 with one colour, 6 of each with two, 4 of each with three (3 with four). Any mix
  of sorceries, creatures and enchantments.
  The pre-made characters (data/precons.json) are exempt and keep their books as they are.
- **12-card spell books:** up to 9 cards of a type (three pages of three; the triggers flip pages and wrap round both ways). For now (while the decks are being built) the pre-made characters, Maraxus and Multani, can go past 12 and get every card the user gives them; built spell books stay at 12. Deck building isn't
  designed yet; for now a book takes 12 cards split evenly between the chosen colours.
- **Coloured mana:** every card costs mana of its own colour. Each colour is its own line of
  mana; crystals feed the lines in the order the colours were picked (red-white: red, white,
  red, white...).
- **Enchantments are permanent** until dispelled (Disenchant, Tranquility).
- **Spell book order:** each type runs cheapest first, left to right (X, A, B), then onto the
  next page; equal costs go in colour pick order (red-blue: 1 red, 1 blue, 3 blue...).
- **Creature roles:** attackers (go for the enemy wizard), defenders (hold their summoning spot),
  backliners (portal at the back wall of their half, level with the caster; they walk back there
  and work from it, e.g. Llanowar Elves, Prodigal Sorcerer). All roles respawn the same way.
- **Combat between creatures is in rounds** until one dies: each round is a 1.5 s brawl (three
  punches) and both deal their power at its end, together (first strike lands first). The survivor respawns at its portal **keeping its
  damage** (a 1/5 that took 4 comes back as a 1/1); the dead one and its portal are gone. A hit
  on a wizard is one blow, then the creature respawns.
- **Multi-spells:** one card in the book with several forms; casting it gives the most expensive form
  your mana of its colour affords (Llanowar Elves at 1-2 green, Priestess of Titania at 3+).
  The spell menu shows only the form it would cast right now (Llanowar Elves with 1-2 green,
  Priestess of Titania from 3), changing as your mana grows.
- **Regenerate N:** when the creature dies, if its owner has N mana of its colour, that's paid
  automatically and it re-forms whole at its portal, every time ("destroy" effects like Terror
  can't be regenerated). Gorilla Chieftain has Regenerate 2.
- **"Until it respawns"** effects: keywords, stats and roles given to a creature last until it next
  re-forms at its portal (regenerating counts). Run Wild / Overrun (multi-spell sorcery): 1-5 green,
  your creature closest to you gains trample and regenerate 2 and becomes an attacker; 6+ green, all your creatures get
  +3/+3 and trample and become attackers.
- **Engulfing Flame** (1 red sorcery): 1 damage to the closest enemy, creature or wizard. No
  projectile, the target just takes the hit; a wizard's block facing the caster stops it (half of 1 is 0).
- **Reckless Charge** (1 red sorcery): your creature closest to you gets +3/+0 and haste (50% faster)
  until it respawns.
- **Threaten / Insurrection** (red multi-spell): 4-7 red casts Threaten, the closest enemy creature
  fights for you until it respawns; 8+ red casts Insurrection, every enemy creature does. They get
  haste and become attackers, so they go for their own wizard and fight any of their old side's
  creatures they meet. When they re-form at their portal they're their owner's again.
- **Inferno** (6 red sorcery): 6 damage to every creature and to both wizards, the caster and their
  creatures included. It can't be dodged or blocked (a shield spell still stops it).
- **Gratuitous Violence** (5 red enchantment): your creatures deal double damage. Not double power:
  everything they deal is doubled (fight blows, hits on the wizard, ranged shots, Tephraderm's
  reflection).
- **Scorching Missile** (4 red sorcery): one missile of 4 damage, only ever at the enemy wizard. It
  homes in and can't be dodged; guarding it halves it (2 gets through), a shield spell stops it.
- **Goblin King** (3 red 2/2 Goblin): every other Goblin (either side) gets +1/+1 for each Goblin
  King alive; Kings never get the bonus (a King stays 2/2). Raging Goblin, Goblin Hero and Goblin
  Sky Raider are Goblins.
- **Magma Giant** (5 red 5/5): when it's summoned (not when it respawns), 2 damage to every creature,
  itself included, and both wizards.
- **Retromancer** (4 red 3/3): whenever a sorcery targets it (a bolt, Engulfing Flame, Reckless
  Charge, Giant Growth, Threaten...; not area spells like Pyroclasm), it deals 3 to that sorcery's
  caster, even its own owner.
- **Ashkar** (placeholder name), a second red pre-made character: Maraxus's sorceries and
  enchantments with his own creatures, so far Goblin Arsonist (1 red 1/1 Goblin: when it dies it casts
  Engulfing Flame from where it fell) and Foundry Street Goblin (1 red 1/1 Goblin: +1/+0 until it
  respawns whenever another red creature of yours is summoned), Akroan Sergeant (3 red 2/2 first
  strike, renown 1: the first time it damages the enemy wizard it gets +1/+1 for good, once only)
  and Enthralling Victor (4 red 3/2: when it's summoned, Threaten the closest enemy creature with 2
  or less power; not again when it respawns), Skyraker Giant (4 red 4/3 attacker with reach) and Ember Maw (4 red 4/5 legendary
  backliner: while it's in play every red spell and creature, both sides', deals +1 damage; its slot casts Unruly
  Wilds meanwhile, 3 red: an extra large red crystal in front of you, like Untamed Wilds), Scab-Clan Berserker (3 red 2/2 haste, renown 1: while it's in play, whoever casts a
  non-creature spell takes 2, its owner too) and Subterranean Scout (2 red 2/1 Goblin: when it's
  summoned, your closest other creature with 2 or less power becomes unblockable until it respawns).
- **Unblockable:** the creature ignores other creatures and goes for the wizard, and no creature can
  pick a fight with it (defenders included).
- **Infest** (3 black sorcery, cost assumed; starred to revisit): every creature, both sides, gets
  -2/-2 until it respawns; any left with no toughness dies. (Power never goes below 0.)
- **Vicious Hunger** (4 black sorcery): the closest enemy creature takes 2 and you gain what it took.
- **Dark Banishing** (5 black sorcery; starred to improve): destroys the closest non-black enemy
  creature (no regenerating), like Terror.
- **Hellfire** (6 black sorcery; starred, to be changed): destroys every non-black creature, both
  sides, no regenerating; the caster loses 3 life +1 for each one destroyed.
- **Drain** (Drain Life, Soul Feast 7 black: drain 4): the life is simply lost, so blocking, armor
  and shields (energy shield, Holy Day) don't reduce it; the caster gains it (up to 20).
- **Plague Winds** (7 black sorcery): destroys every creature, both sides, no regenerating.
- **Carnophage** (2 black 2/2): each time it re-forms at its portal (not when first summoned), its
  controller loses 1 life; nothing stops it.
- **Harbinger of Night** (3 black 2/3 backliner): while it's in play, every 3 s every creature, itself
  included, gets a permanent -1/-1 (it stays through respawns); one brought to 0 toughness dies.
- **Deathrattle** is a trigger type, not a creature type (a card's `deathrattle`; `Sim._deathrattle`
  for creatures when they die, `Sim._ench_deathrattle` for enchantments when they're destroyed):
  Death's-Head Buzzard, Havoc Demon, Dwarven Podium, Goblin Arsonist, Siege Rhino.
- **Death's-Head Buzzard** (3 black 2/1 Bird flyer, Deathrattle): when it dies, every creature gets
  -1/-1 until it respawns (not permanent, unlike Harbinger of Night).
- **Krovikan Vampire** (4 black 3/3 attacker): a creature it kills dies as usual (graveyard,
  shards, deathrattle). The next time the vampire respawns (after its fight, or later if it
  trampled on; a regenerate counts), each creature it killed since is cast for free for the
  vampire's controller at that creature's own portal (where its owner summoned it, on the enemy's
  half), taken off its owner's graveyard. It stays yours while the vampire lives (`krov` link):
  when the vampire dies or leaves play, it dies too (no regenerating). If the vampire dies before
  it respawns, nothing comes back. The vampire keeps its damage like every creature.
- **Juzam Djinn** (4 black 5/5 attacker): like Carnophage, its controller loses 1 life each time it
  respawns (not when first summoned).
- **Sengir Vampire** (5 black 4/4 flyer): each enemy creature it destroys in combat gives it a
  permanent +1/+1.
- **Havoc Demon** (7 black 5/5 flyer, Deathrattle): when it dies, every creature gets -5/-5 until
  it respawns.
- **Reaver Demon** (8 black 6/6 flyer): when it's summoned (not on respawn), every non-black
  creature is destroyed, both sides, no regenerating.
- **Liability** (4 black enchantment): while it's in play, whenever a creature dies its owner loses 1
  life (both sides; nothing stops it; tokens don't count).
- **No Mercy** (5 black enchantment): any creature whose damage gets through to you (a hit, a ping,
  Tephraderm's reflection, Retromancer) is destroyed; a hit you shielded (blocked) doesn't trigger it, even if some got through.
- **Giant Growth** (2 green sorcery): your closest creature gets +3/+3 until it
  respawns. No other versions.
- **Monstrous Growth** (green multi-spell; was the scaling Giant Growth, in the MULISPRING book): your closest creature gets +3/+3 with 2-3 green, +6/+6 with
  4-5, +9/+9 with 6-7, +12/+12 with 8-9, +15/+15 with 10-11, +18/+18 with 12, until it respawns. Like every multi-spell it comes out as the biggest
  form your mana affords, so using the small one takes timing.
- **Defiant Elf / Ezuri, Renegade Leader** (green multi-spell, in Multani's deck; plain Defiant Elf is still
  its own card too): 1-7 green, Defiant Elf (1/1 Elf, trample); 8+ green, Ezuri, Renegade Leader, a
  legendary, elusive 2/2 Elf. When it's summoned, and again each time it respawns, it rallies your Elves,
  itself included: +3/+3, trample and attacker until they respawn (so it's a 5/5 trampler after
  each summon or respawn; nothing stacks). While it's in play, another Elf of yours that dies regenerates for 1
  green (not the Leader itself). Only one Leader at a time: while it's out, the card casts Defiant Elf.
- **Reborn** (trait): the first time the creature dies it comes back at its portal with 1
  toughness left (once; a working definition, the user will refine it).
- **Random traits:** a creature card with "random_traits": n gets n traits at random from the pool
  (Divine Shield, First Strike, Haste, Flying, Reborn) when it's summoned, for good, never one it
  already has. No card uses it yet.
- **Legendary cards** can be played once a game: after that the card's slot becomes its other card
  (Ember Maw's slot becomes Unruly Wilds for good), or it can't be cast again. The same
  legendary can never be on the board twice, on either side. **Elusive** legendaries (Ezuri, Renegade Leader; the Warden of
  Spring) can be played again once they've died. Every deck is meant to have a legendary card and an
  avatar card; some avatars will be legendary too.
- **Silver Sword** and **Silver Mail** (3 green each, for elf decks built in Spell Books): start at +0. Each Elf you summon while one is equipped raises it to half that
  Elf's base power (Sword: + punch damage) or toughness (Mail: damage taken off each hit), rounded up,
  if that's higher (a 2/2 gives +1 and 1; a 3-toughness Elf, 2). Both have 3 durability, used when
  you're hit (not when you punch). A guarded hit is halved first, then the Mail takes its amount off.
  A new one starts again at 0.
- **No duplicate forms:** the single Llanowar Elves and Defiant Elf cards are hidden; only their
  multi-spells can be picked. A spell book saved with the old single card gets the multi-spell.
- **Legendary-making enchantments.** **Elvish Prosperity** (3 green enchantment, on a podium): +1
  maximum green mana while it's in play (and +1 mana when it lands; up to the cap). While at least
  one is on your podiums, its book slot casts **King of Prosperity** (3 green) instead; while the King
  is alive the slot casts Elvish Prosperity again. The King is a legendary Elf defender with reach (one on the board
  at a time; he can be cast again after he dies), 1/X where X = your other Elves in play - 3 + your
  Elvish Prosperities, worked out when he's cast (at least 1, no cap): 3 Elves and 1 Prosperity is a 1/1,
  6 Elves and 1 is a 1/4, 6 Elves and 3 is a 1/6. Every fight round in which he deals his damage he
  drops mana shards behind him, one per point of health he has left.
- **Elvish Tranquility** (4 green enchantment): works like Elvish Prosperity, and while it's in play
  it also takes up one of the enemy's podiums: a free one (any colour), or if all three hold
  enchantments it destroys their oldest and takes that podium. The enemy can't cast anything onto a
  podium it holds; it frees up when the Tranquility goes. While one is on your podiums its slot casts
  **King of Tranquility** (4 green); while he lives the slot casts Elvish Tranquility again, so you
  can keep filling both sides' podiums. The King is a legendary Elf defender with reach, X/1 where X
  = your other Elves in play - 3 + your Elvish Tranquilities when he's cast (at least 1). Sorcery
  damage to him is 0 (he can still be targeted: Engulfing Flame hits him for 0). King of Prosperity
  has reach too.
- **Elvish Obsession** (3 green enchantment, on a podium): your Elves get +1/+1 to their base power
  and toughness while it's in play (an Elvish Warrior is a 3/3; Silver Sword and Silver Mail scale
  off the raised numbers). While one is on your podiums its slot casts **King of Obsession** (3
  green); while he lives it casts Elvish Obsession again. The King is a legendary Elf defender with
  reach: power = your highest-power Elf's power - 3 + your Elvish Obsessions, toughness = your
  highest-toughness Elf's toughness - 3 + your Obsessions (worked out when he's cast, at least 1
  each). While he's in play he counts as one more Obsession for your other Elves (three Obsessions
  and the King: +4/+4); Obsessions don't pump him.
- **Avatar of Elves** (8 green, legendary 1/1 Elf Avatar): +1/+1 for each different Elf card in
  your graveyard (Elves of yours that died this duel; repeats count once), +2/+2 for each different
  King there (Priestess of Titania isn't an Elf). When she's
  summoned she fires one 1-damage unblockable bolt per point of power at random enemies (like Avatar
  of Spring, which stays as it is). Once she's cast her slot casts **Elvish Memory** (8 green, 6/6
  legendary flying Elf defender). When she dies she splits into four **shards** (5 green each): each
  Elvish Memory you cast deals one random shard not cast yet into the slot, castable while that
  Memory lives (and she has died); casting a shard deals the next one straight away while the
  Memory lives, and a shard cast never comes back that cycle. The spell menu shows what a King or
  Avatar would come out as right now. When Elvish Memory dies
  with all four shards cast, the slot becomes **Avatar Reconstituted**.
  - **Avatar Reconstituted** (1 green, the end of the cycle; once it's cast its slot is spent): a 6/6 legendary Elf Avatar with
    trample and regenerate 3 green, neither of which can be taken away (even destroy effects let
    it regenerate). +1/+1 for each different Elf card summoned this duel (+2/+2 per King; the
    Avatar of Elves and Elvish Memory count). When it's summoned and every time it respawns it
    fires a 1-damage bolt per point of power at random enemies. When it arrives every enchantment
    on both sides is destroyed, and no enchantment can be cast by anyone while it's in play
    (equipment can). Your other Elves get +1/+1 and you get +1 maximum green mana. If it dies (no 3
    green to regenerate), its caster dies on the spot, whatever their life.
  - **Shard of the Body:** 7/9 defender with reach and provoke; not an Elf.
  - **Shard of the Scream:** sorcery, 3 damage to every creature that isn't an Elf, both sides; it
    never touches wizards.
  - **Shard of Despair:** sorcery, the enemy wizard loses up to 7 mana (all of it if they have less).
  - **Shard of Hate:** sorcery, destroys every enemy enchantment (their equipment stays).
- **Provoke** (trait): each side always has one provoker, normally the wizard. While a creature with
  provoke is out, enemy attackers go for it first, wherever it is (flyers come down to it; a
  provoker always has reach). It fights one at a time: the rest wait round it for their turn, until
  it dies and the wizard is the provoker again. Unblockable attackers still go for the wizard.
- **Forbidden Focus** (green sorcery, X): uses all your green mana; your nearest creature gets +X/+X
  until it dies (it stays through respawns). It doesn't stack: cast on a creature with a smaller
  Focus it replaces it; a creature whose Focus is already as big or bigger is skipped for the next
  nearest; with no creature left to take it, it fizzles and the mana is spent.
- **Forced Return** (1 green sorcery; name is a placeholder): the nearest enemy creature vanishes and
  re-forms at its portal straight away, losing everything it had "until it respawns" (Giant Growth,
  Threaten, rallies...). The price: for each point of its power, the top (most recent) card of your
  own graveyard is removed, which can take the only copy of an Elf out of what Avatar of Elves counts.
  If your graveyard doesn't hold that many it fizzles. (**Fizzle**: the spell is cast and its mana
  spent, but nothing happens.)
- **Gorilla Chieftain / Ancient Silverback** (multi-spell, like Llanowar Elves / Priestess of
  Titania): 4-5 green casts Gorilla Chieftain (3/3), 6+ casts Ancient Silverback (6/5); both Apes
  with regenerate 2. The single cards are hidden; old books naming them get the multi-spell.
- **Gold (multicolour) cards** (Plus South): a gold card costs mana of several colours ("pay"), each
  from its own line. A book can only have one if it has all its colours (with four colours, those
  colours among them), and it doesn't count toward any one colour's share of the book (the 12 cards
  in all still apply). **Siege Rhino** (2 green, 2 black, 1 white): 4/5 trample; when it's summoned
  the enemy wizard takes 3 damage, when it dies you gain 3 life.
  **Loxodon Hierarch** (2 green, 2 white): 4/4 defender; when it's summoned you gain 4 life; while
  it's in play your creatures (itself too) can regenerate for 1 white + 1 green. A creature with its
  own regenerate (Gorilla Chieftain's 2 green) uses its own while you have more green than white,
  else the Hierarch's; if the one it picks can't be paid it tries the other. **Lightning Helix**
  (1 red, 1 white): 1 damage to the closest enemy, creature or wizard (like Engulfing Flame), and
  you gain 1 life.
- **Storm** (keyword): a Storm spell happens once more for each spell (creature, sorcery or
  enchantment) its caster cast in the 5 s before it, counted the moment it's cast, up to its
  limit. **Dragonstorm** (9 red sorcery, Plus South; only payable mono red): the most expensive
  Dragon in your spell book comes into play, plus up to 3 more by Storm (so at most 4). With full red
  mana: three Engulfing Flames, then Dragonstorm, gives 4 Dragons.
- **Bogardan Hellkite** (8 red, Plus South): 5/5 flying Dragon that casts in 0.5 s. When it comes
  into play (cast or by Dragonstorm) it picks some of the enemy's creatures and their wizard at random
  and splits 5 damage among them at random (each takes its share as one hit); with no enemy
  creatures it's all on the wizard.
- **Sower of Temptation** (4 blue, Plus South): 2/2 flying backliner; when it's summoned you take
  the closest enemy creature (it re-forms on your half) for as long as the Sower is in play: when
  the Sower dies or leaves play, the creature goes back.
- **Thoughtseize** (1 black, Plus South; on the sorcery page): goes on a podium and locks the card the
  enemy last cast (only that version of a two-way card: Llanowar Elves locked, Priestess of Titania
  still casts from the same slot) while it's there; you lose 2 life. Up to three can be up (one per
  podium of its colour).
- **Bloodbraid Elf** (gold: 2 red, 2 green; Plus South): 3/2 haste Elf. Cascade: when it's summoned a
  random card from your spell book costing less than 4 (a two-way card's biggest version under 4) is
  cast with it for free.
- **Bituminous Blast** (gold: 3 red, 2 black; Plus South): 4 damage to the farthest enemy creature
  (it just hits, like Engulfing Flame). Cascade: a random card from your book costing less than 5 is
  cast with it for free (it can hit Bloodbraid Elf, which cascades again).
- **Spreading Seas** (blue enchantment, Plus South): costs 2, 4 or 6 (2 more for each one you already
  have up). While it's in play the enemy's newest crystal that isn't blue (a second Seas takes the
  next-newest, and so on) turns blue: that line loses
  1 maximum (and any mana above it), and their blue line gains it if they play blue. When it goes
  (dispelled, or replaced on its podium) the crystal is its old colour again.
- **Death's Shadow** (1 black, every Magic mode; the user's, 2026-11-24): 13/13 with -X/-X, X = its owner's
  life right now (`Sim._shadow`, card flag `shadow`); at 13+ life it dies at once, and it shrinks or grows as life moves.
- **Irencrag Feat** (4 red sorcery, every Magic mode; the user's rules, 2026-11-24): red mana +7 at once
  (never above the red maximum). For the next 5 s (`Data.FEAT_FRAMES`, `p["feat"]` = [frames, line, drop-back,
  spells left]): one more spell of any colour, then casting is locked; red doesn't refill and red crystals/shards
  stay on the ground (plain shards go to another line); other colours carry on. At the end red drops back to
  what it was when the Feat went off (only if higher; spending below it keeps the lower amount). `Sim._feat`,
  `feat_line`, `_tick_feat`.
- **Primeval Titan** (6 green, every Magic mode: Traditional, North, South, Modern; and in Duelyst
  as Primeval Titan (Magmar) and (Vanar), cards made for this game): 6/6 trample. When it's summoned and each time it
  respawns it makes 2 tries (the user's rule, 2026-11-19): while you still have room for more mana
  (counting its crystals already lying there), a large crystal of the colour you need next appears
  just behind it; once your mana is maxed out, 3 damage to the farthest enemy instead (at 11 of 12:
  1 crystal and 3 damage; at 12: 3 damage twice). The strikes are a second apart
  (`Data.STRIKE_GAP`, `s["strikes"]`), each at whatever is farthest by then, so two never go into
  one creature the first already killed. Picking up a placed large crystal enables a card.
- **Glare of Subdual** (gold enchantment: 2 green, 2 white; Plus South): goes on a green or white
  podium (a gold enchantment fits a podium of any of its colours, so a three-colour deck with one
  other colour has room for two). While it's in play, when an enemy creature is on your half it
  respawns (like Unsummon), and so does your creature closest to it if you have one; then that copy
  rests 5 s. Each copy rests on its own; a green-white book can have all three podiums' worth.
- **Eternal Dragon** (white sorcery, Plus South): with 7 white (5 once one of your Eternal Dragons
  has died) it pays that and a 5/5 flying Eternal Dragon comes into play; with less, it pays 2 and
  3 small mana crystals appear by you.
- **Inferno Titan** (6 red, Plus South): 6/6. When it's summoned and each time it respawns, 3 damage
  split at random among up to 3 enemy targets (creatures and the wizard, like Bogardan Hellkite), and
  it eats all your red mana for +1/+0 per mana until it respawns.
- **Slagstorm** (3 red sorcery, Plus South): if you have any creatures, 3 damage to every creature
  (both sides); if you have none, 3 damage to each wizard.
- **Ink Shield** (gold: 3 black, 2 white; Plus South enchantment, black or white podium): the next
  time its owner takes damage with no shield and no guard up, all of it is prevented and the Ink
  Shield goes to the graveyard; a 2/1 flying white-and-black Inkling token appears around them for
  each 1 damage prevented (no limit).
- **Vraska's Stoneglare** (gold: 3 black, 3 green; Plus South sorcery): destroys the nearest enemy
  creature (no regenerating), you gain life equal to its toughness, and its mana shards fly to
  just behind you instead of scattering where it fell.
- **Trestle Troll** (gold: 2 black, 1 green; Plus South): 1/4 Troll defender with reach.
  Regenerate for 2 green and 1 black (a gold regenerate: `regen_pay`).
- **Charms** (Plus South, gold, 9 mana: 3 of each of three colours):
  - **Esper Charm** (3 white, 3 blue, 3 black; sorcery): all three at once: you gain 5 life; the
    enemy's newest enchantment is destroyed (like Disenchant); and every gold creature and
    enchantment in your graveyard comes back into play (creatures while there's room under the
    limit; the rest stay in the graveyard).
  - **Jund Charm** (3 black, 3 red, 3 green; sorcery), in order: a random creature card from your
    spell book (a multi-spell's biggest form) comes into play with +5/+5 for good (`perm`: kept
    through respawns); 3 damage to the closest enemy (like Engulfing Flame); the enemy's most
    expensive creature or enchantment (not equipment; a creature on a tie) is destroyed; 2 damage to
    every creature, both sides; and the enemy's graveyard is removed (to their Remembrance pile).
- **Golgari Charms** (gold sorceries, black and green; Plus North, Plus South
  and Modern, not Traditional):
  - **Golgari Charm: Withering** (1 black, 1 green): every creature -1/-1 until it respawns (a small Infest).
  - **Golgari Charm: Consumption** (1 black, 1 green): destroys the enemy's oldest enchantment on a podium.
  - **Golgari Charm: Consumption 2** (2 black, 2 green): the same as Consumption, for more.
  - **Golgari Charm: Dominance** (3 black, 3 green): every creature of yours gets one free
    regenerate (`regen_charge`, no stacking), kept through respawns until it's used.
- **Artifacts** (`artifact`): equipment that nothing destroying enchantments touches (Disenchant and
  Esper Charm skip them; Tranquility and the rest already leave equipment alone). So far: the
  Dwarven Artifact and the Dwarven War Axe.
- **Dwarven Artifact** (3 green, legendary artifact shield, once a game): N = half (rounded down)
  of the cards in both wizards' spell books not cast yet; guarding a creature's hit takes N off and
  deals N back, using 1 of 3 durability. When it breaks, its slot becomes **Dwarven War Axe**
  (3 green, artifact weapon: +3 to your swings, breaks after 2 hits; it can be cast again). The
  plan is for it to break into several pieces (a hammer too); just the axe for now.
- **Creature type rules (the user's, for the final game):** **Trolls regenerate.** **Ogres reduce
  damage** (or have a minimum hit they ignore: damage below it doesn't hurt them); not built yet.
  In the final game Cave Ogre Emissary is **Cave Troll Emissary**, and it and Ancient Cave Troll are
  both Trolls (both have regenerate 2).
- **Final game card set:** green Dwarves, red Wyrmkin (Goblins renamed; Volcanic Wyrmspawn, Lava
  Golem), black science "Specimens" (Feeder Specimen, Reanimator, Purge Engine...); the names map to
  game cards in `tools/export_spells.py` FINAL_BASE / FINAL_TYPES. The user will rework the types.
- **Test cards (Plus South and Modern, the PC build; not in the final game):**
  - **World Ravager** (8 red): 10/10 trample; once one of yours has died this duel it costs 5
    (`cost_dead`, `p["died"]`).
  - **Building books with them:** an either-colour card counts half a card toward each of its two
    colours (`Data.color_counts`), and a colour may go half a card over its limit (6.5 / 6); the
    12-card total still holds. Shown in gold like gold cards (`Data.is_gold`).
  - **Red-or-green style costs** (`hybrid`): any mix of the two colours pays, a mana at a time from
    the fullest of the two lines (`Sim.hybrid_mana`, `Sim.pay_hybrid`), so what's left stays even:
    4 red + 2 green paying 5 leaves 1 red. The same for Deity of Scars' regenerates.
  - **Deus of Calamity** (5 red or green, `hybrid`): 6/6
    trample; each time it damages the enemy wizard one of their mana crystals is destroyed
    (`Sim._destroy_land`: their biggest line's maximum drops by 1).
  - **Thrash / Threat** (two-way): Thrash (2 red or green) needs a creature of yours: your nearest
    creature deals its power to the enemy's farthest target (creature or wizard). With 2 red and 2
    green to spend it's Threat instead (gold): a 4/4 trample Beast token (`Sim._gold_form`).
  - **Deity of Scars** (5 green or black): 5/5 trample; regenerates for 1 green or black, 1 more
    each time (`regen_grow`, `c["scars"]`), and each regenerate gives it +1/+1 for good.
  - **Divinity of Pride** (5 white or black): 4/4 flying lifelink; +4/+4 while its owner has 15+
    life (`pride`, `Sim._pride`).
  - **Oversoul of Dusk** (5 green or white): 5/5 Spirit with protection from blue, black and red
    (`protect`): spells, their shots and enchantments of those colours can't target, damage,
    destroy or shrink it (`Sim._spell_colors` is the colour of the effect happening now,
    `Sim._protected`).
  - **Nobilis of War** (5 red or white): 3/4 flying; while it lives, its owner's creatures on the
    enemy's half get +2/+0 (`nobilis`, `Sim._nobilis`).
  - **Demigod of Revenge** (5 black or red): 5/4 flying haste. When it's cast, one Demigod in your
    graveyard comes back with it (`Sim._revenge`); a copy that came back ("revenged") goes to the
    Remembrance pile if it dies again, so there are never more than two.
- **Creature models (for now, the user's call):** every flyer is the green kaiju, everything else
  the grey skull head (`View._creature_art`; the per-card table is kept in `_creature_art_by_card`).
- **Duelyst mode** (`Data.MODE_DUELYST`, the middle of the compass; on the itch.io build it's one of
  two choices, with Battlegrounds): Duelyst's own thing, never mixed with Magic's cards. Its six
  factions are colours of their own (`Data.LYONAR`..`VANAR`, after colourless), one per caster;
  Duelyst's neutral units are colourless and a group of their own: no faction's book holds them
  (they'll probably come in on the winds). Cards come from the open-source code (CC0)
  via `tools/duelyst_cards.py` -> `data/duelyst_cards.json` (+ `spell_data/duelyst_cards.xlsx`);
  for now only the **simple units** play (`Data.duelyst_simple`: released cards whose text is only
  Provoke, Flying, Rush = haste, Forcefield = divine shield, Ranged = backliner shooter, Celerity =
  double strike, Rebirth = reborn, Grow +N/+N on respawn), plus the **Opening Gambit / Dying Wish**
  units whose effects translate (`tools/duelyst_effects.py`: damage, heal, drain, +N/+N for good,
  +N attack until respawn, destroy, stun, take control, fight, gain a crystal, copy / re-summon
  itself, summon tokens); run by `Sim._duelyst_effects` when the unit is summoned / dies. One
  "nearby" creature means the closest one anywhere; "around it" means within NEAR_RANGE. 80 units
  play (36 with effects); the rest wait for systems the game doesn't have (drawing, the action bar,
  Bloodbound spells, MECHAZ0R, tiles, artifacts, moving on a grid). **Generals** are the ready-made casters
  (`Data.duelyst_starters`): 25 life, punches for 2, drawn with their sprite on the court and as
  their portrait; their signature (bloodbound) spells are for later. No Winds of Fate.
  **Spells:** 37 faction spells play as sorceries (`Data.FX_DUELYST_SPELL`, card "spell" = effect
  list, `tools/duelyst_effects.parse_spell`): aimed from the caster, one "minion" / "enemy" is the
  closest one (an enemy for damage, destroy, stun, take control; a friend for buffs), "all" /
  "everything" hit the whole court. Run by `Sim._duelyst_spell` (castable only when it would do
  something: `_duelyst_spell_ok`). Each plays its own animation from the pack (`spell_fx`, e.g.
  True Strike -> fx_f1_truestrike; copied to `art/duelyst/fx/` by `tools/import_duelyst.py`), drawn
  by `View._draw_duelyst_fx` on what it hits (`Sim.FX_DUELYST`, kept `FX_LONG_LIFE` frames). "This
  turn" lasts until the creature respawns. Starter books: nine of the faction's units and three of
  its spells. Generals heal up to 25 (`Sim.life_cap`). Headless check:
  `Godot --headless --path . -s res://tools/duelyst_spell_check.gd`.
  **Artifacts** (13 of 42 so far, `tools/duelyst_effects.ARTIFACTS`) are equipment on the
  enchantment page (`Data.FX_ARTIFACT`): no podium, up to 3 at once (a 4th breaks the oldest), **only
  one of each** (the user's rule: it can't be cast again until it breaks, `Sim.can_cast`), each
  with 3 durability that drops by 1 every time your general takes damage (`Sim._wear_artifacts`),
  shown as boxes under the life panel. +N Attack = +N punch damage; Arclyte Regalia prevents 2 of
  every hit (Duelyst: the first hit each turn); Spectral Blade heals 2 on a punch kill; Hexblade /
  Winterblade: an enemy creature your punch hits drops to 1 attack / is stunned; Eternal Heart: you
  can't go below 1; Skywind Glaives: +2 attack to your creatures near you; Godhammer: all your
  creatures grow +1/+1 on respawn; Horn of the Forsaken: a Wraithling when your punch deals damage;
  Bloodrage Mask: 1 damage to the enemy general when you cast a sorcery. Starter books get every
  artifact of their faction. `spell_data/duelyst_cards.xlsx` has an "In game" column (No rows greyed)
  and per-faction counts on its Summary tab. Check: `-s res://tools/duelyst_artifact_check.gd`.
  **Turns, as the user set them:** a creature's "start of your turn" is when it respawns (re-forms
  at its portal), "end of your turn" is when it vanishes after a fight. A general's "this turn"
  (Psionic Strike, Kinetic Surge, Drogon) is 8 s (`Data.WIZ_TURN`).
  **Bloodbound spells** (16 of the 18 generals' signature spells; Petal Flurry and Seeking Eye wait
  for the action bar / drawing): sorceries of their own faction, so only that faction's generals can
  take them (each starter has its own general's), cost 1, and casting one
  starts a 10 s cooldown on all of them (`Data.BLOODBOUND_COOLDOWN`). Translations are in
  `tools/duelyst_effects.BLOODBOUND` (e.g. Overload: +1 on your next punch that lands only; Empowered at 5+ mana: +1 for good; Blink: your closest
  creature jumps to your side). After one is cast, your creatures' **Blood Surge** effects go off.
  **Bond:** when it's cast, if you have another creature of its tribe. Triggered units (start / end
  of turn, Blood Surge, Bond, Rancour, Catalyst Quillbeast, Moloki Huntress: just Grow +2/+2, the user's version...) are hand-written in
  `tools/duelyst_effects.UNITS`. Check: `-s res://tools/duelyst_trigger_check.gd`.
  **Eggs:** Duelyst Rebirth leaves an **Egg** where the creature died (a 0/1 defender that doesn't
  move, can't be shoved and never starts a fight (`Sim._anchored`; walls can't be shoved either), `Data.EGG_ID`) that hatches back into it after 12 s (`Data.EGG_FRAMES`; the user asked for longer than 6 s); destroy the egg and
  it's gone for good. Rizen, Progenitor, Silithar Elder and Propagate Rage make eggs; Wild Inceptor
  hatches one now; Dreadnought: your eggs hatch with +2/+2; Erratic Raptyr turns into an egg after
  each fight.
  **The user's versions:** Kujata: while it's in play your creatures cost 1 less each (never below
  0) and every creature you cast takes 1 damage as it comes in. Visionar: +1/+1 for good whenever
  either player casts a sorcery or enchantment (Duelyst: whenever anyone draws). Vindicator: +2/+2
  for good whenever the opponent casts anything (creature, sorcery or enchantment). Mandrake: costs
  12, 1 less for each creature either player casts; once you cast it, yours is back to 12.
  **Hand-written spells** (`tools/duelyst_effects.SPELLS`, each with its "Here:" text in the
  spreadsheet): 17 Magmar spells so far (Lava Lance, Amplification, Natural Selection, Vaath's
  Brutality, Tremor, Kinetic Equilibrium, Effulgent Infusion, Egg Morph, Pupabomb, Fractal
  Replication, Chrysalis Burst, Saurian Finality, Metamorphosis, Homeostatic Rebuke, Thumping Wave,
  Flash Reincarnation, Valknu's Seal). "Area" spells centre on the enemy creature closest to you;
  Valknu's Seal hatches a creature copy of your general (`Data.GENERAL_COPIES`) with **half** your
  lasting punch damage as attack and half your life as health (at least 1 each; the user's nerf),
  as they are when it hatches. The life panel shows each
  general's punch damage ("ATK N", orange when boosted).
  **Vanar** (31 spells, 14 units, 3 artifacts more): **Infiltrate** = while the creature is on the
  enemy's half (`Sim.infiltrated`; Denadoro: always). **Walls** (Gravity Well, Bonechill Barrier,
  Blazing Spines, Luminous Charge tokens) are defenders that don't move until Winter's Wake.
  "Transform" (the Aspects, Flawless Reflection) makes it that creature for good (`Sim._transform`).
  "Whenever you summon a Vespyr" = when you cast one (`ally` effects); "whenever it attacks or is
  attacked" = when its fight starts (`on_fight`). Draws are dropped (Cryogenesis, Frigid Corona);
  "ANY minion" spells pick: the Aspects of Ravager / Bear hit the closest enemy, Wyrm / Mountains,
  Polarity and Mark of Solitude your closest creature. Myriad's random Wall is always Blazing Spines.
  A unit whose Opening Gambit makes it fight (Lavaslasher) appears right in front of the closest
  enemy creature (`Sim._to_foe`) and fights it; its portal stays where it was cast. Bloodbound
  spells are blood red (`View.BLOODBOUND`) in the spell menu and on the Spell Books screen.
  **One Bloodbound spell per general, on the enchantment (B) page:** a Duelyst book must hold
  exactly one (`Data.bloodbound_count`; Spell Books won't save without one, `book_ok` refuses two),
  from its own faction (Magmar: Overload or Propagate Rage).
  More artifacts: Twin Fang (+2 punch damage each time your creature or general takes damage, gone
  when it breaks), Morin-Khur (+3; a punch that deals damage hatches all your Eggs), Rage Reactor
  (+1; a Ripper Egg where your punch kills), Coldbiter (every 8 s, 2 damage to the enemy creatures
  near you), The Dredger (a creature you punch lands at a random spot on your half). Magmar has 6 of
  7 artifacts (Iridium Scale waits on Frenzy), Vanar all 7.
  **Lyonar, Songhai, Vetruvian, Abyssian** (2026-11-14, Claude's calls while the user was away,
  to confirm): **Zeal** = while it's near its own general (`Sim.zealous`). **Deathwatch** =
  whenever any other creature dies (`Sim._deathwatch`). "Whenever anything is healed" = a Duelyst
  heal effect went off (`Sim._healed`; Lucent Beam: within the last 8 s). **Obelysks** are walls
  that summon a Wind Dervish every 8 s; **Wind Dervishes** are Ephemeral (gone when they'd
  respawn) unless Dunecaster / Blood of Air keep them. **Hexproof** (Sand Howler) = enemy Duelyst
  spells can't pick it. "Whenever it takes damage" = `on_hurt`; "next turn" for a general = 8 s
  (Keshrai Fanblade's tax, Mana Vortex, Arcane Devourer, Darkfire Sacrifice, Eight Gates, Falcius,
  Auroras Tears); Doom kills the enemy general after 24 s; "end of turn re-summon" spells
  (Consuming Rebirth, Blood Echoes) use Eggs. Card draws are dropped from cards that also do
  something else (each one's "Here:" text in the spreadsheet says so).
  **Songhai, round two** (also to confirm): **Backstab (N)**, the user's version: a backstabber
  comes in at the enemy's back line, behind their general (its portal is there, so it re-forms there
  too), and heads for them; its first blow each time deals +N (`Sim._to_back_line`, `_backstab`).
  Obscuring Blow makes a creature a backstabber. Shadow Waltz (the user's version, cost 2): for 5 s the
  next Backstab creature you cast costs 1 less and gets +1/+1, and it **stacks** (cast it 3 times: 3
  less, +3/+3). **Every "the next one you cast" boost** (Flash Reincarnation, Shadow Waltz, Mana
  Vortex, Darkfire Sacrifice, Arcane Devourer) lasts 5 s (`Data.NEXT_CAST`) and stacks
  (`Sim.next_stacks`); Flash Reincarnation x4 = 8 less and 8 damage. The bot doesn't stack them. Mask of Shadows: the general's punch deals +4 to a
  creature busy fighting something else. **Airdrop** (the user's rule, 2026-11-15): exactly like
  Backstab and Infiltrate: it lands at the enemy's back line, level with you (portal there too), and
  heads for the enemy (Arctic Displacer, Ironcliffe Guardian, Peacekeeper; Aerial Rift for 8 s).
  **Creature kinds now:** attackers, defenders, backliners, and **infiltrators / backstabbers**
  (the user's rule, 2026-11-15): Infiltrate and Airdrop work exactly like Backstab: they come in at the enemy's
  back line, level with their own general (portal there too), and head for the enemy; Backstab
  (N) adds +N to its first blow each time. **Circulus** (the user's version): a backliner; while it's
  in play your sorceries cost 1 more and each one you cast summons a 2/1 Illusion by you.
  **Frenzy** (the user's rule, 2026-11-15): a Frenzy creature goes for the enemy's **backliners**
  first (`Sim._retarget`, `has_frenzy`); anything in its way it fights first, then respawns as
  usual; if its backliner target dies for any reason it respawns at once. Not like Trample (it
  never chases the general after a kill). In: Warpup, Makantor Warbeast, Grandmaster Kraigon (not
  its general part), Peacekeeper, Portal Guardian, Deepfire Devourer, Diretide Frenzy, Furor Chakram.
  **Sentinel** (the user's go-ahead, 2026-11-15: like a Hearthstone secret): it comes into play
  disguised as its faction's 3/3 Watchful Sentinel (`sent_of`, `Sim._sentinel_check`); when the
  enemy casts a creature / punches / casts a sorcery (the card's condition) it turns into the real
  card and its reveal effect goes off. In: Hundred-Handed Rakushi, Mizuchi, Mind-Cage Oni,
  Skullprophet, Bound Tormentor, Xerroloth, Freeblade, Drake Dowager, Moonlit Basilysk.
  **Bloodbound swaps:** Sunbreaker (while it's in play your Bloodbound spell casts Tempest instead)
  and Geomancer (its Opening Gambit: Phoenix Fire for the rest of the duel), `Sim._bb_swap`; still
  Bloodbound (cooldown, Blood Surge).
  **Home Ground** (the user's mechanic, from Crystal Arbiter; may go on more cards): +N attack while
  it's on its own half, lost when it crosses the middle line (`home_pow`). Also in (Vanar / Lyonar,
  Claude's readings): Rampage = Sleet Dasher's "reactivate after a kill" (it goes on after winning
  instead of respawning); Snow Chaser comes back once at its portal; Matron Elveiti stops enemy
  creatures attacking your general; Embla rings the enemy general with four of your Walls; Ghost
  Seraphim: the first sorcery every 8 s costs 5 less; Hearth-Sister swaps with the closest enemy;
  Grandmaster Z'ir dies in your general's place (it carries on with Z'ir's health); War Judicator
  protects nearby creatures from enemy spells; Sunbond Pavise: your creatures near you get +2 attack
  and Provoke; Halo Bulwark: every 8 s Forcefield for your creatures near you; Aerial Rift: your casts
  Airdrop for 8 s; Mesmerize shoves the closest enemy back; Icebreak Ambush: three infiltrators;
  Vespyric Call: a random Vespyr +1/+1; Essence Sculpt: a copy of the closest stunned creature.
  **Fights are one-on-one** and a punch hits one thing (see LATER.md).
  **Generals:** all 18 Duelyst generals are ready-made casters (`Data.DUELYST_GENERALS`), each with
  its own Bloodbound spell; on the Spell Books screen in Duelyst mode you pick one of them (its
  sprite, faction, voice and Bloodbound spell come with it, and no other Bloodbound spell is
  allowed). **Only your faction's generals can be picked** (the user's rule): once a faction is
  chosen only its three show, changing the faction switches to one of its generals, and a saved
  caster's general must be of its faction (`Data.read_precons` drops one that isn't). Petal Flurry = +2 punch for 8 s; Seeking Eye = both generals gain 1 mana.
  **Threshold Bloodbound spells:** each has an Empowered form ("Roar +4", cost 4) cast instead when
  you have 4+ mana (`tools/duelyst_effects.BLOODBOUND_UP`, Claude's designs).
  **Timed casting** (select screen tick box, Y, on by default): every spell takes 0.5 s per mana
  spent instead of 1 s (Traditional always does), `s["timed_cast"]`.
  Looks: Duelyst creatures are drawn bigger (`View.DUELYST_SCALE` 1.35, generals 1.45); generals
  play their cast animations (arms up while charging, a release as it goes off, `p["cast_end_f"]`)
  and their punch / creatures' swings are fitted to how long the attack really lasts.
  **Elixirs** (the user's split): Sundrop Elixir heals your general 5 (not castable at full life);
  Moondrop Elixir (Lyonar, 1, a card made for this game) heals 5 damage from your closest damaged
  creature. All Duelyst card text shows the effects in this game.
  **Punch boosts (the user's rule):** only artifacts and Empowered Overload (5+ mana) raise the
  general's punch for good; everything else lasts one punch that lands (`punch_once`: Overload,
  Vaath's Brutality, Saurian Finality, Sunforge Lancer). Valknu's Seal's copy keeps a passing boost
  only until it respawns. Greater Fortitude and Primordial Gazer give +2/+2 until it respawns. "Put a spell into your action bar" = that spell goes off for free at once
  (Lantern Fox, Sparrowhawk, Wildfire Tenketsu, Xho, Calligrapher). Teleports are fixed moves:
  Juxtaposition swaps your closest creature with the closest enemy creature, Substitution swaps
  you with your closest creature, Mist Walking jumps you forward, Flicker puts you behind the
  closest enemy creature. Tusk Boar is gone when it would respawn ("returns to your hand"). Fight
  damage now sets off "whenever it takes damage" effects too (`Sim._fight_hurt`).
- **Punching your large mana crystal** (the user's rule, 2026-11-19; every mode): each large crystal
  shows the colour it will give (a gem in its heart); your own punch turns it to your next colour in
  pick order (skipping full lines) for 2 life (`Data.CRYSTAL_PUNCH_COST`), **once per crystal** (it
  shows a crack). The next crystal is the colour after the one you took (`p["next_line"]`), so
  punching shifts the whole cycle. Lines still stop at their cap. It only turns when the crystal
  is the **only** thing the punch reaches (no enemy or creature of either side in reach: clear
  intent, the user's rule), `Sim._punch_crystal`.
- **Enabling** (the user's draw mechanic, 2026-11-16; every mode): a duel starts with 3 different
  cards of your book enabled, and each large mana crystal you pick up enables one more (at random;
  the same card can come up again and it stacks). The next cast of an enabled creature comes in
  with +1/+1 for good (`Data.ENABLE_BONUS`) and uses one up; a card can be enabled at most twice a
  duel (`Data.ENABLE_MAX`). Sorceries, enchantments and artifacts can be enabled too but it does
  nothing for them yet (it's used up on the cast). Enabled cards glow green in the spell menu with a
  "+1/+1" badge (x2 when stacked); "Enabled: <card>" rises over the wizard. `Sim._enable`,
  `p["enabled"]`, `p["en_used"]`. **Duelyst's "draw" is "enable"** (2026-11-17): "draw a card" =
  enable a random card, "draw two" = two; "both players draw" = both enable. Back in with their
  draw: Cryogenesis, Frigid Corona, Gotatsu, Twin Strike, Scion's First Wish, Inner Oasis, Aegis
  Barrier, Aerial Rift, Trinity Oath. New: Divine Spark, Heaven's Eclipse, Ancestral Divination,
  Fealty, Vellumscry, Burden of Knowledge, Embryotic Insight, Entropic Gaze, Tectonic Spikes, Rite of
  the Undervault (4), Dance of Dreams, Lionheart Blessing, Sun Wisp, Dreamshaper, Nekomata, Wind
  Shrike's Dying Wish, Solarius (Zeal), Ornate Hiogi; Fate Watcher gains a random ability whenever
  the enemy enables. Still to come: an enabled version of every card.
- **Graveyards:** each wizard has one (most recent on top): creatures that die, sorceries once
  they've gone off, enchantments and equipment once they're destroyed, replaced or broken.
- **Woodland Druid** (1 green): a 1/2 Human attacker. When it would respawn (after a fight, or
  sent back by Forced Return) it dies instead.
- **Tarmogoyf** (2 green, a Goyf): */1+*: its power is the number of types among the cards in all
  graveyards: sorcery and enchantment (1 each) plus every different creature type (Goblin, Elf,
  Hawk...; every creature has exactly one type; "creature" itself doesn't count), toughness that plus 1, no
  top; it changes as the graveyards do. (A dead Goblin, Elf and Hawk: 3/4.)
- **Multani's cycle** (one book slot, forever): Multani's Arm -> Multani's Hand -> Multani's Shoulder
  -> Multani's Arm... Each is a legendary 3 green shield with 3 durability; casting one turns the
  slot to the next, and the new one replaces whatever shield you have (one shield at a time).
  Each duel the slot starts on a random one of the three, and until one of them has been cast,
  each creature you summon turns it on by one (Hand -> Shoulder -> Arm...).
  - **Arm:** when it's cast it notes every card in both wizards' spell books (not the Winds); each
    comes off the list when its owner casts it. N = what's left. A guarded hit is halved, then N
    comes off it, and N goes back at the creature that dealt it (never a wizard). 1 durability per
    guarded hit.
  - **Hand:** creatures that grow on respawn grow +2/+2 instead of +1/+1. A creature you summon
    while holding the guard button as it lands grows on respawn too (+1/+1, +2/+2 with the Hand),
    and the Hand uses 1 durability.
  - **Shoulder:** a guarded hit gives you twice its damage (as it came in, before guarding halves
    it) as green mana straight away, up to your maximum; 1 durability per guarded hit.
- **Serenity** (2 green sorcery): the enemy's podium enchantments do nothing for 3 s (their
  timers pause and they're greyed out on their podiums); equipment keeps working. Elvish Prosperity's
  extra mana and a Control Magic'd creature stay as they are.
- **Wild Growth, overgrown:** cast while your green line is at its full maximum (12 mono-green; 6
  / 4 with more colours) it doesn't go on a podium: it takes all your green mana (X, at least its
  1) and summons a random Winds of Fate creature costing X or less that wasn't dealt into this
  duel's Winds (so usually one nobody can get otherwise). With nothing that fits (or the creature
  cap reached) it fizzles. The spell menu says "Overgrown" when it would do this.
- **White pool** (the original game's; costs as listed, 1W = one white):
  - Sorceries: **Guided Strike** (1: your closest creature +1/+0 and first strike until it respawns),
    **Spiritualize** (2: your closest creature gets lifesteal until it respawns), **Warrior's Honor**
    (2: all your creatures +1/+1 until they respawn), **Demystify** (3: destroys the enemy's last-cast
    enchantment, like Disenchant), **Wrath of God** (5: destroys every creature, no regenerating), **Blessed Wind** (9: your life becomes
    20, up or down).
  - Creatures: **Suntail Hawk** (1, 1/1 flying), **Youthful Knight** (2, 2/1 first strike), **Thunder
    Spirit** (3, 2/2 flying, first strike), **Blessed Orator** (4, 1/4 defender; your other creatures
    +0/+1 while it lives), **Venerable Monk** (4, 2/2; you gain 2 life when it's summoned), **Warrior
    Angel** (5, 3/4 flying, lifesteal), **Angel of Retribution** (6, 5/5 flying, first strike), **Serra Avatar** (9, an Avatar: its power
    and toughness are always your life plus aura, so it shrinks as you take damage).
  - Enchantments: **Test of Endurance** (4: while it's in play, a wizard with 50 life plus aura wins;
    life itself stops at 20, so it takes 30+ aura), **Divine Presence** (5: any damage of 4 or more,
    to anything on either side, is cut to 3).
- **Blue pool** (the original game's; costs as listed, 1U = one blue):
  - Sorceries: **Unsummon** (1: the nearest enemy creature respawns now), **Mage's Guile** (1: your
    closest creature can't be targeted by enemy spells until it respawns; spells that hit several
    still hit it), **Counterspell** (2: cancels the spell the enemy is casting, their mana spent),
    **Deluge** (3: every ground creature, both sides, frozen 5 s), **Spelljack** (4: the spell the
    enemy is casting goes off for you instead), **Mana Short** (5: empties the enemy's mana),
    **Clone** (5: a copy of the creature closest to you, either side, not a legendary, for you).
    Spelljack goes off almost at once (0.1 s) so it can catch a spell mid-cast; Counterspell takes
    the usual 1 s (the user may turn it into something else, like a secret). **Time Stretch** (12:
    the enemy wizard is stopped for 10 s: no moving or acting, no mana refill, and the spell they're
    casting waits and carries on afterwards; a clock face shows the time left).
  - Creatures: **Horned Turtle** (2, 1/4 defender), **Winged Drake** (3, 2/2 flying), **Fighting
    Drake** (4, 2/4 flying), **Air Elemental** (5, 4/4 flying), **Mahamoti Djinn** (6, 5/6 flying), **Tidal Kraken** (9, 6/6
    unblockable: nothing can fight it, it goes for the wizard).
  - Enchantments: **Pendrell Mists** (4: every creature, both sides, takes 1 mana from its
    controller each time it respawns; with none, it's destroyed), **Cowardice** (5: any creature a
    spell targets, either side's, respawns instead and the spell does nothing to it).
- **The Dwarves** (a separate set the user is building; Multani's deck and his cards are unchanged):
  Dwarf, Ogre and Elemental versions of Multani's creatures: **Dwarven Knights / Dwarvish Dragoon**
  (Giant Spider / Living Hive; the Dragoon has reach, and its tokens are **Dwarven Cavalry**, 1/1
  Dwarves with reach), **Cave Ogre Emissary / Ancient Cave Troll** (Gorilla Chieftain / Ancient
  Silverback, Ogres), **Rolling Boulder Elemental / Element of Honor** (Rushwood Elemental / Avatar of
  Might, Elementals: 5+ green always casts the Boulder; with 2-4 green, while the enemy has 4 or more
  creatures more than you, it casts Element of Honor (8/8 trample) for 2; otherwise it can't be
  cast), and Dwarf copies of the Elf cards: **Exploring Dwarf / Invading King** (the King rallies
  Dwarves), **Apprentice Craftsman / Foreman Craftsman** (the Foreman counts your other Dwarves),
  **Dwarvish Warrior**. A leader's or Foreman's "tribe" is the type it counts (Data.tribe). The
  Dwarf cards say the matching Multani cards' voice lines.
- **Death shards** (like the original Battlegrounds, plus spells): a creature that dies drops one
  shard per mana of its cost plus one per mana of its owner's spells on it (Giant Growth and other
  until-it-respawns spells while they last, Forbidden Focus until it dies): a 2-cost creature with a
  2-mana Giant Growth drops 4. They burst out of it, arc away and bounce to a stop (a bigger burst
  spreads wider), and can't be picked up while flying (0.4 s). Each is still a third of a mana.
- **Flip cards** (one book slot, two sides): casting one side flips the slot to the other, and
  casting that flips it back. **Dwarvish Expansion** (1 green, Run Wild's effect: your closest
  creature gets trample, regenerate 2 and attacks until it respawns) flips to **Dwarvish
  Remembrance** (1 green: the newest creature card in your graveyard goes to your Remembrance pile), which flips
  back. (Names are placeholders.)
- **Dwarvish Arm Day / Leg Day** (flip card, 2 green each; the Dwarves' Giant Growth): Arm Day gives your closest creature +4/+0 until it respawns, Leg Day +0/+4.
- **Dwarvish Mining / Refining** (flip card, 3 green each; the Dwarves' Untamed Wilds): Mining is Untamed Wilds (a large green crystal in front of you); Refining is still to be
  decided (something with artifacts) and does nothing yet. Both sides of a flip card always cost
  the same.
- **Dwarven Podium / Dwarvish Tranquility** (flip card, 4 green each; the Dwarves' Tranquility; it
  starts on the Podium side and sits on the sorcery page): Dwarvish Tranquility destroys every enchantment in play (not
  equipment) and you lose 1 life for each one; it can be cast with none in play. Dwarven Podium (name to come) is an enchantment on a podium:
  your Dwarves get +1/+1 while it's there, and when it's destroyed (its death rattle) you gain life
  equal to the Dwarves you control. Tranquility on your own Podium: -1 life, then + your Dwarves.
- **Dwarven Artifact** (name to come; 3 green legendary shield, once a game, 3 durability): like the first Multani's Arm, with N = half (rounded down) the cards in both
  wizards' spell books not cast yet this duel. Only when you guard a creature's hit: N comes off the
  (halved) hit, N goes back at that creature, and it uses 1 durability. Guarding a spell or a punch
  doesn't trigger it and costs no durability. N shows in its badge like Multani's Arm.
- The Dwarves won't use Biorhythm or Overrun.
- **Pushing defenders:** a defender or backliner punched by a wizard stays where it was pushed
  (it holds that spot instead of walking back to its portal) until it re-forms after a fight.
- **Crystal spots:** after the first crystal, a new one appears in the other half of your side
  from where you stand: standing in the front half (nearer the enemy) it's in the back half,
  standing back it's in the front half; its exact x and y are random within that.
- **Too-costly mark:** in Spell Books a red ✗ sits in front of any card the chosen colours could
  never pay for, since one colour line holds at most 12 / 6 / 4 / 3 mana (Havoc Demon's 7 in a
  three-colour book; a gold card needing more of one colour than that).
- **Book builder labels:** cards put in early as stand-ins (Data.TEST_CARDS: the first test pool,
  the Walls, the sample equipment) show in (parentheses); a multi-spell or flip card shows both its
  cards on two lines with their stats, the second with its cost in brackets.
- **Spell menu pages are remembered:** opening a category goes back to the page you last left it
  on (each category keeps its own).
- **Graveyard and Remembrance pile counters:** next to the bodies / spells counters, toward the
  middle: a skull with the graveyard's size and a pale cairn with the Remembrance pile's; a skull
  flies from one to the other when a card is remembered.
- **Remembrance pile:** each wizard's cards out of the graveyard's reach for good, so nothing that
  counts or takes graveyard cards (Avatar of Elves, Tarmogoyf, Forced Return) sees them. Tokens
  never go to the graveyard; Dwarven Cavalry tokens go to the Remembrance pile when they die.
- **Tokens:** never count toward the creature limit. In Plus South every token dies when it would
  respawn (after a fight, Unsummon, any re-form), like Woodland Druid.
- **Elvish Warrior / Dwarvish Warrior:** 2/3.
- **Elven Archers** (1 green 1/1 Elf): a defender with reach and first strike.
- **Reflects damage** (Tephraderm, 7 red 4/5): whatever damages it takes the same amount back: a
  creature (in a fight, on top of its normal blow), or the wizard behind a spell or a punch.
- **Regenerate** costs 2 mana of the creature's colour unless a card says otherwise
  (`Data.REGEN_COST`): Gorilla Chieftain, Ancient Silverback (6 green 6/5 Ape), Run Wild.
- **Untamed Wilds** (3 green sorcery): an extra large crystal appears just in front of the caster.
  Picking it up is +1 maximum and +1 mana on its colour's line (green), like a crystal, but it
  doesn't count as one: the usual crystals keep their schedule. It doesn't fade. Open question for
  two- and three-colour decks: green, or whichever colour the next crystal would feed? For now
  green (a wizard without green gets the next-crystal line).
- **Living Hive** (7 green 6/6 Insect, trample): each time it damages the enemy wizard, a 1/1
  Insect token appears for each point of life they lost, just behind the Hive's portal (further
  back on the x axis, spread up and down), each with its own portal there. Tokens are creatures
  (they count toward your creature limit) but drop no mana shards.
- **Biorhythm** (9 green sorcery): each wizard's life becomes the number of creatures they control,
  checked once as it goes off (a wizard with no creatures drops to 0 and loses).
- **Life cap:** nothing heals a wizard above 20, their starting life (lifesteal and vampiric
  effects included).
- **Aura** (not "shield", to keep that word for the equipment slot): extra life that can go above 20
  and takes damage first. A creature's base power counts double against aura, buffs on top count
  once (a 2/2 pumped to 4/4 by Giant Growth takes 2x2 + 2 = 6 aura); spells (Engulfing Flame,
  Scorching Missile...) hit it normally. Guarding halves it all, the doubled part included. Life +
  aura up to 30 stays put; above 30 the aura fades (faster the more you have: with A aura, 1 every
  10 s / A) down to 30, and holding guard stops the fading. "Base power" includes permanent growth
  (Rushwood Elemental, renown, Sengir Vampire's kills). Shown as
  a blue ring with the amount over the wizard. Aura of Light (1 white sorcery): gain 4 aura; Fate
  Sorcery 2 (Winds): gain 2.
- **Avatar of Might** (7 green 8/8 Avatar, trample): costs only 2 green while the enemy has 4 or
  more creatures more than you (4 vs 0, 5 vs 1...); the spell menu shows the lower cost in green.
- **Natural vs granted abilities:** a card's own keywords (Avatar of Might's trample) are always
  there, respawns included; ones granted by a spell (Run Wild, Overrun) last until it respawns.
- **Grows on respawn:** a permanent +1/+1 each time the creature respawns at its portal (damage
  stays). Rushwood Elemental (4/4 trample) has it.
- **Creature types** (tags like Elf) on cards; Priestess of Titania (not an Elf) drops a shard for
  each of your Elves in play every 5 s.
- **Speed:** every creature walks at the same speed (7); **haste** makes it 50% faster (10).
  Haste doesn't stack. **Fervor** (4 red) gives all your creatures haste.
- **Pre-constructed decks** on the select screen: named characters (Maraxus, Multani) with a fixed
  deck and colours, in `data/precons.json` (deck lists to come from the user; placeholders for now).
- **10 minute duels**, a fixed camera on the whole court, slower movement.

- **Card Workshop** (title menu, in the game itself, browser build included).
  **Cards** mode makes creatures, sorceries (an effect, an amount and targeting tags) and
  enchantments (an ongoing effect with an amount; items are enchantments too). Saved cards go in
  `data/custom_creatures.json` and are real cards in the game; each joins its colour's priority
  list at a chosen place. **Spell books** mode gives a wizard its own 12-card book (colours in
  order, at most 6 cards of a type), saved in `data/spell_books.json`; that wizard then plays that
  book and those colours (they're locked on the select screen).
- **Traits** (what the game calls keywords; the word "keyword" isn't used on screen): flying, first strike, haste, reach, unblockable, **lifesteal** (damage it deals
  heals its owner), **divine shield** (the first damage it would take is stopped), **trample**
  (if it kills the creature it fights it doesn't respawn: it keeps going for the enemy wizard and
  respawns after hitting them), **deathtouch** (any
  damage it deals kills a creature), **double strike** (hits in the first-strike step and again),
  **taunt** (enemy attackers near it must fight it), **hexproof** (enemy spells can't target it).
- **Equipment** (weapon / armor / shield) is its own kind of card: it sits under the enchantment
  button but isn't an enchantment, so enchantment removal like Tranquility (4 green: destroy every
  enchantment in play) leaves it alone. Equipment equips the caster, one per slot (a new one replaces the old):
  **weapon** (+damage on the caster's attacks), **armor** (less damage from every hit), **shield**
  (a wider block).
- **Empowered casts:** a card can have a bigger version (e.g. 1 mana 1/1, or 4 mana 3/3); casting
  it with that much mana pays more and gets the bigger creature.
- **Legendary creatures** are unique: while one is on the board, its spell-book slot casts a
  different spell instead (e.g. 2 mana: heal 2); when it dies the slot goes back.
- **Targeting is automatic: no aiming, no missing.** Spells pick their target by tags: who (enemy,
  ally, caster), what (creature, wizard, flying, ground) and which (closest = the first thing in
  front of the caster, farthest, near, all). Bolts home in and always connect (a dodge doesn't
  avoid them; a block still stops them). Lightning Bolt / Shock: enemy closest; Psionic Blast:
  enemy wizard; Fireball: enemy farthest.

## Rules (the demo's version)

- Each wizard has 20 life. Reduce the other to 0 to win. 10 minute limit (more life wins).
- **Mana**: one line per colour you play, each starting at **0 mana and 0 maximum**. Each wizard
  has a **large mana crystal** on their own half: the first is there at the start; picking one up
  gives **the next line in pick order +1 maximum and +1 mana**. The next crystal appears 3 s after
  the first is picked up, then 6 s after the second, 9 s after the third, and so on (12 in all).
  **Each colour's maximum is 12 / colours: mono 12, two colours 6 each, three colours 4 each**
  (four colours, if they come, would be 3 each). Effects that cheat a maximum up are planned.
  Each line refills slowly by itself (1 every 5 s) up to its maximum; bonus mana from cards
  (Llanowar Elves, Wild Growth) can go past the current maximum, up to that colour cap.
  (Small crystals: not designed yet.)
- **Spell book**: 12 cards. With one colour, all 12 of its cards; with two, the top 6 of each;
  with three, the top 4 of each (each colour's cards are kept in a priority order so those cuts
  make a sensible mix). The order is fixed, never shuffled, and cards stay in the book after
  they're cast.
- **Casting** has a cast time: the same 1 s for every spell for now (what a 2-mana spell took
  under the old 0.5 s per mana), unless a card sets its own (Workshop "Cast time"). Pressing the button pays the mana and
  starts it at once: the wizard raises both hands while it charges and can keep walking, but can't
  attack, block, dodge or cast anything else until it goes off. A hit stuns but doesn't stop the
  spell; being frozen or killed does. Counterspells are still to come.
  Spells that need a target (Terror, Giant Growth, Disenchant...) can't be cast without one; 
- **Enchantments** stay in play until dispelled. Disenchant destroys the enemy's newest one,
  Tranquility destroys all of them (both sides). A dispelled Control Magic gives the creature back.
  Pestilence also ends when no creatures are left.
- **Wizard actions**: move, melee attack (1 damage; you keep walking at full speed while punching; it
  hits your own creatures in front of you too, so you can finish one off), guard (the guard button, RB / O; "shield" now means the equipment slot): it halves damage from
  the front, rounded down (so 1 becomes 0); it costs 1 mana (from the fullest line) for every 1.5 s
  held, the cost building from the moment it goes up and carried over between guards (so tapping
  isn't free; the HUD shows the part already owed as a dark wedge on the pip it'll take), and mana
  doesn't refill while guarding; a hit that gets through doesn't knock the guard down),
  dodge (quick dash with a moment of invulnerability). The wizard auto-faces the nearest threat.
- **Creatures**: attackers go for the enemy wizard, stopping to fight enemy creatures that come
  near; defenders stay on their spot and fight what reaches them; backliners stand at the back
  wall and use their abilities (ranged ones shoot across the court). Fights go in rounds until one
  dies; the survivor respawns at its portal with its damage. Toughness is hit points. Ground
  creatures can't reach flying creatures; flyers, Reach, wizards, ranged attacks and spells can.
  Up to 6 each.

## Cards

60 cards, 12 per colour (5 creatures, 4 sorceries, 3 enchantments each). The full list, colour
coded with cost, power / toughness, flying, speed, text and which books each card lands in, is
**`spell_data/battlegrounds_spells.xlsx`**, generated from `scripts/sim/data.gd` by
`python tools/export_spells.py` (re-run it after changing cards).

## Art

- Wizards: the floating kaiju heads (`art/<kaiju>/head_*.png`) with Magmanamus's hands, as in
  Starward. Hands are tinted with the wizard's first colour.
- Big creatures: the overhead kaiju sheet (`fiverrtopdown.png` and its colour variants;
  `variant_blue_kaiju.png` is a hue shift made for blue). 10 x 8 cells of 80 x 74, facing up.
- Small creatures: the overhead wrestler sheets (`skullhead_td.png` and variants), 10 x 7 cells of
  96 x 54, facing right.
