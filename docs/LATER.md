# Things to come back to

## Top of the list (when the user asks what to do today)

- **Define the unknown flip side:** Dwarvish Refining (Dwarvish Mining's other side; something
  with artifacts) is a placeholder that does nothing. (Dwarvish Tranquility's other side is now
  Dwarven Podium; it still needs a real name.)
- **Next Dwarf session:** one more Dwarf spell to design, the Dwarves' artifact expansion, and how
  their Wild Growth spell works.
- Still to come: the Dwarven Artifact's real name and its "weird" replacement after it's cast, and a
  replacement / other side for the greater Dwarf (Invading King).

Open questions and parked ideas from building the game with the user. Tick them off (or move the
answer into DESIGN.md) as they're settled.

## Starred (the user's "*" cards: what to look at first when asked what's next)

- **Infest** (black): every creature -2/-2 until it respawns. The user thinks it's weak and will
  rework it (or replace it with something similar).
- **Dark Banishing** (black, 5): destroy the closest non-black enemy creature. The user thinks it
  needs improving (as it stands it's Terror at more than twice the cost).
- **Hellfire** (black, 6): destroy every non-black creature; the caster loses 3 +1 per creature
  destroyed. The user thinks it's bad and will change it. Also unsettled: all creatures, or only
  non-black ones (non-black for now, like the original card).

## Cards that may want two creature types (set aside; every creature has one type for now)

- **Avatar of Elves**, **Avatar Reconstituted**: Elf for now (the Elf rules need it); also Avatar.
- **Bloodbraid Elf**: Elf for now; also Berserker.
- **Eternal Dragon**: Dragon for now (Dragonstorm needs it); also Spirit.
- **Priestess of Titania**: Druid for now (the user made it not an Elf; the original is Elf Druid).
- Dropped second types, probably fine as one: Youthful Knight (Human), Thunder Spirit (Elemental),
  Blessed Orator (Human), Venerable Monk (Human). Settled by the user: Warrior Angel is an Angel,
  Sower of Temptation a Faerie, Havoc Demon a Demon, Loxodon Hierarch a Loxodon.

## Voice lines still missing (Maraxus and Multani say a spell's name when they cast it)

Both characters have the same 104 lines in sounds/Maraxus and sounds/Multani. These cards have no
line yet, so casting them is silent (re-run `python tools/export_voices.py` after adding files;
name a file like the card without spaces or punctuation, e.g. `SkyrakerGiant.wav`):

- **In Maraxus's / Multani's / Ashkar's decks:** Tephraderm, Ezuri, Renegade Leader, Living Hive,
  Biorhythm, Wild Growth, Regeneration, Concordant Crossroads, Goblin Arsonist, Foundry Street
  Goblin, Akroan Sergeant, Enthralling Victor, Skyraker Giant, Ember Maw, Scab-Clan Berserker,
  Subterranean Scout.
- **Other cards:** Bad Moon, Black Knight, Circle of Protection, Control Magic, Craw Wurm, Crusade,
  Disenchant, Drain Life, Drudge Skeletons, Feedback, Fireball, Frost Breath, Goblin Balloon Brigade,
  Grizzly Bears, Healing Salve, Hill Giant, Holy Day, Hurricane, Hymn to Tourach, Hypnotic Specter,
  Ironroot Treefolk, Ivory Tower, Levitation, Lightning Bolt, Manabarbs, Mesa Pegasus, Pestilence,
  Phantom Warrior, Prodigal Sorcerer, Psionic Blast, Pyroclasm, Reaver Demon, Savannah Lions, Serra
  Angel, Shivan Dragon, Shock, Stream of Life, Swords to Plowshares, Terror, Unholy Strength, Unruly
  Wilds, Wall of Air, Wall of Bone, Wall of Fire, Wall of Swords, White Knight, Avatar of Spring,
  Warden of Spring, and the Winds of Fate pool (Fate Creature 1-10...).
- **Lines with no card yet** (fine to keep for future cards): Angel of Retribution, Blessed Orator,
  Blessed Wind, Bog Imp, Callous Giant, Clone, Counterspell, Cowardice, Death Ward, Deluge,
  Demystify, Divine Presence, Elvish Vanguard, Fend Off, Festering Goblin, Fighting Drake, Flowstone
  Surge, Fugitive Wizard, Grand Melee, Guided Strike, Horned Turtle, Incinerate, Infernal Medusa,
  Last Laugh, Mage's Guile, Mahamoti Djinn, Monstrous Growth, Pendrell Mists, Pious Warrior,
  Puppeteer, Serra Zealot, Spelljack, Spindrift Drake, Spiritualize, Storm Crow, Suntail Hawk, Test
  of Endurance, Thunder Spirit, Time Stretch, Venerable Monk, Vitalizing Wind, Warrior Angel,
  Warrior's Honor, Woodland Druid, Wrath of God, Youthful Knight, Zephid.
- **Other characters** (the seven wizard heads, Ashkar) have no voice; Spell Books casters can pick Maraxus's or Multani's.

## Creature types (final game)

- **Ogres** should reduce damage, or ignore hits below a minimum. Decide which and build it, then give
  it to the Ogres. **Trolls** regenerate (Cave Troll Emissary, Ancient Cave Troll already do).
- The user will rework the creature types of the final game's cards (black ones are all
  "Specimen" for now).

## Creature looks and fights (the user's plan, later)

- Creatures drawn as **faces with a hand** (like the wizards), instead of the full-body sprites.
- Fights shown as the **fight cloud from the Kaiju project** instead of the current brawl, so it's
  clear who is fighting; and make sure **only two creatures are ever engaged with each other** at a
  time (one pair per fight).
- More keyword visuals as they come up. Done so far (View): wings on flyers (art/fx/wing.png,
  tools/make_wings.py), a divine-shield bubble, trample dust, and icons over the P/T for trample,
  first / double strike, lifelink, regenerate and grow (`View._draw_keywords`). Staged test shot:
  `Godot --path . -s res://tools/kw_shot.gd`. Candidates still without a visual: haste, reach,
  deathtouch, unblockable, hexproof, taunt / provoke, reborn, protection from colours.

## Duelyst mode

- The Winds of Fate will probably become **neutral cards** (the user's plan).
- Backstab and Zeal don't map onto this game as they are; decide what they'd be, if anything.
- Generals' signature (Bloodbound) spells: the plan is the Y slot on the top menu (free in Duelyst,
  which has no Winds of Fate), on a cooldown. Duelyst artifacts; the other Opening Gambit / Dying
  Wish cards and spells (drawing, action bar, tiles, teleporting, "behind", Structures... need their
  own systems or a rewrite). 37 of ~230 faction spells and 13 of 42 artifacts play so far
  (spell_data/duelyst_cards.xlsx, "In game" column). "Each turn" artifacts (Coldbiter, Dawn's Eye)
  need a turn length decided; Arclyte Regalia's "first hit each turn" is every hit for now.
- **Magmar spells waiting on a rule:** Bounded Lifeforce ("General
  becomes 10/10"), Blood Rage (damage counted "this turn"), Cascading Rebirth (a random creature
  from where?), Entropic Gaze / Tectonic Spikes (drawing), Razor Skin / Nature's Confluence (Battle
  Pets); tiles (Primal Ballast, Endure the Beastlands, Verdant Fulmination); drawing / action bar
  (Dance of Dreams, Embryotic Insight, Upper Hand, Mind Steal, Evolutionary Apex); Dampening Wave
  (counterattacks).
- **Vanar still out:** Sleet Dasher, Grandmaster Embla, Snow Chaser, Hearth-Sister, Mesmerize,
  Spirit of the Wild, Coldbiter, Matron Elveiti, Shivers, The Dredger, Freeblade, Drake Dowager,
  Crystal Arbiter, Icebreak Ambush, Snow Rippler, Bur, Vespyric Call, Aspect of Shim'Zar, Circulus,
  Ghost Seraphim, Echo Deliverant, Essence Sculpt, Protosensor, Cryoblade, Draugar Eyolith (action
  bar, teleporting, "reactivate", turns, Sentinel, Build, Mechs, Battle Pets). (Coldbiter and The
  Dredger are in now.)
- **Solpiercer** (Lyonar, "Zeal: Ranged"): parked by the user (2026-11-15) until Ranged gets its
  proper look with Vetruvian. Zeal itself is confirmed: near its own general.
- **To confirm with the user (decided 2026-11-14 while they were away):** Zeal = near its
  general; Deathwatch = any creature dying; Obelysks summon a Dervish every 8 s; "next turn" = 8 s;
  Doom = 24 s; card draws dropped from mixed cards.
- **Backstab** (the user's idea): backstabbers come in at the enemy's back line and head for the
  enemy; the +N is on their first blow each time (Claude's guess: confirm). **Airdrop** lands in front
  of the enemy general (done). **"into your action bar"** = cast for free now.
- **Still out, by system:** Blast
  (Pyromancer, Starfire Scarab, Wildfire Ankh, Nosh-Rak), Shadow Creep / Hallowed Ground / Exhuming Sand tiles,
  Build, Mechs, Battle Pets, teleporting / swapping places, "reactivate", the action bar and drawing,
  Variax's "AWESOME" Bloodbound spell. The spreadsheet's grey rows list each card.
- **Frenzy** is in (2026-11-15, DESIGN.md): backliners first; Iridium Scale (a general with Frenzy) still waits.
- **The user is designing:** Seismoid (draw / action bar); Kujata, Visionar, Vindicator and
  Mandrake are done (DESIGN.md).
- Egg hatch time (12 s, up from 6 s at the user's request) and the Bloodbound cooldown (10 s, cost 1) are first guesses.

## South+ Grudges (the user's note, 2026-11-27)

- Each Grudge in High King of Grudges' slot should deal with a different thing. Scream Grudge already handles
  small creatures, especially backliners; the High Kings (their thrones) already deal with enchantments. Despair
  and Hate are taxes for now (the enemy's next sorcery / creature +4): redesign them later to cover other
  things. Body Grudge is the 7/9 provoke defender (+1/+1 for the next High King of Grudges).
- A High King's throne leaves the enemy's podium when he dies (done).
- **High King of Grudges' on-kill trigger**: he's now a 6/6 reach + provoke defender (no arrival bolts); the user
  wants an ability each time he kills something - what it does is still to decide.
- **Avatar of Spring's** counters count every creature type (Goyf's old way); Spring Caller counts both its types
  in a graveyard (+2). Payable-check note: a W/R/G card in a book with only one of those colours passes
  `Data.payable` though only that line can pay (affects every either-colour card).

## Other open questions

- **Dwarvish Refining** (Dwarvish Mining's flip side) does nothing yet: it's to interact with
  artifacts somehow. Dwarvish Expansion / Remembrance, Arm Day / Leg Day are placeholder names.

- **One voice pack, many voices:** keep a single set of voice lines (the user is looking for a more
  natural-sounding pack; only sounds/Maraxus is left for now) and give each character its own voice
  with effects (pitch shift, reverb) instead of a folder per character. Characters whose voice
  folder is gone (Multani, Tenera for ELFS, Mishra) are silent until then.

- **Seasons are on hold** (every character is Spring for now; Avatar of Spring stays as it is).

- **Reborn** has a working definition (back once at its portal with 1 toughness); the user will
  define it properly. The random trait pool may grow (Reach was taken out).

- **Warden of Spring** is a placeholder name for the Avatar's 7/9 legendary defender.

- **Fights are one-on-one** (done 2026-11-15): a creature fighting another can't be targeted,
  engaged or joined by a third (`Sim._busy`, in `_can_fight`, `_engage`, `_target_pos`); others
  look for another target and walk round it. A wizard's punch hits one thing only
  (`Sim._punch_target`: the closest enemy in front, else the closest of its own creatures).
- **Krovikan Vampire:** does a creature it takes keep its own role (as now: a defender stays a
  defender) or always become an attacker going for the enemy wizard?

- **Aura:** tune the fade (above 30 life + aura) and the Aura of Light amount (4) by playing.
- **Permanency keywords:** some future spells give a permanent +N power, which should count as base
  power (doubled against aura) instead of a buff; probably two keywords to tell them apart. Handle
  case by case when such a spell comes up (today permanent growth already lives in base power).
- **Colourless mana.** Winds of Fate cards are paid from any mana (fullest line first) for now.
- **Winds of Fate sorceries and enchantments** are defined but switched off (`Data.WINDS_TYPES`);
  only creatures are dealt.
- **Untamed Wilds in two/three-colour decks:** does its crystal feed green, or whichever colour the
  next crystal would? (Green for now.)
- **Dominant colour:** the first colour picked (two podiums, first crystal) for now; the full rules
  are still to come.
- **Cast times:** every spell is 1 s for now (Traditional uses the old 0.5 s per mana); per-spell times (and how counterspells fit) later.
- **Multani's 3 placeholder enchantments** (Wild Growth, Regeneration, Concordant Crossroads).
- **Pre-made decks over 12 cards** (Maraxus, Multani) while they're being built; built books stay 12.
- **CPU:** doesn't steal crystals or use the wind sorceries yet.
- **Online play** hasn't been tested in real browsers yet.
- **Your casters online:** casters built on the Spell Books screen are saved in your own browser,
  so they're left out of online matches for now (both players must have the same characters).
  Playing them online needs the books sent over the connection at the start of a match.
- **Spell Books on a controller:** the screen works with mouse and keyboard; pad navigation later.
