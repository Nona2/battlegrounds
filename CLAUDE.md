# Battlegrounds (MTG Battlegrounds-style duel): notes for Claude

- Godot 4.7 at `C:/Users/tommm/Desktop/godot/4.7.0/Godot_v4.7-stable_win64.exe` (Godot MCP is set up
  in `.mcp.json`).
- Set up like Starward (`../starward`): integer Sim, View only reads, delay-based rollback over
  WebRTC, itch.io HTML build. `scripts/net/` is ported from there (codes use the `BG1-` prefix);
  keep them in step.
- Gameplay state lives only in `Sim.s` and must stay rollback-safe: integers only (no floats, no
  `sin()`/`randf()`, no engine physics), no nodes created by the sim, everything that affects play
  inside `s`. The View only reads. `Bot.input()` must stay a pure function of the state.
- Every number and every card is in `scripts/sim/data.gd`. Design agreed with the user is in
  `docs/DESIGN.md`: all five colours, pick **up to three** (the original game allowed two).
- After any gameplay or netcode change run `Godot --headless --path . res://tests/rollback_test.tscn`.
  It must print `ROLLBACK TESTS PASS`.
- Screenshots of a bot duel: `Godot --path . res://tools/screenshots.tscn` (needs a window), saved to
  `%APPDATA%/Godot/app_userdata/Battlegrounds/shots`.
- Web build: `python tools/build_web.py` -> `build/battlegrounds-web.zip` for itch.io. South+ alone:
  `python tools/build_web.py --southplus` -> `build/battlegrounds-southplus.zip` (preset "Web South+", feature
  `south_plus`, `Data.is_south_plus_only()`: the menu skips the mode pick, no Workshop; `-- --southplus` in the editor).
- Final game (what goes on itch.io now): `python tools/build_web.py --final` -> `build/battlegrounds-final.zip`
  (preset "Web Final", feature `final`; run the editor/headless with `-- --final` for the same). It
  plays only the spreadsheet's hand-edited "Final Game" tab (`data/final_cards.json`, written by
  `tools/export_spells.py`; renamed cards map to game cards in its `FINAL_BASE`): `Data.is_final()`,
  `Data.FINAL_IDS`, no modes, no flips, no Card Workshop, a ready-made caster per colour
  (`Data.final_starters`) plus the player's own Spell Books casters. Never overwrite that tab.
- Open Duelyst creature sprites (CC0, "Open Duelyst Animated Sprites" by jordyfel on the Godot
  Asset Store): the full pack sits OUTSIDE the project in `../battlegrounds_assets/open_duelyst/`
  (picture sheets: `python tools/duelyst_sheets.py`). Cards get a unit in `data/duelyst_map.json`;
  `python tools/import_duelyst.py` copies only those to `art/duelyst/` and writes
  `data/duelyst_frames.json` (frames per animation), drawn by `View._draw_creature_duelyst`.
  Every Plus South+ creature has one now (2026-11-28, matched by theme and colour: Lyonar white, Vanar blue,
  Abyssian black, Songhai / Vetruvian red, Magmar green). Everything else is the grey skull head (ground) or green
  kaiju (flyers) for now. The court is light sand (`View.FLOOR_A/B`, `COURT_LINE`) with a cold blue net; text on it
  goes through `View._world_text` (dark outline). Bot-duel shots in South+: `Godot --path . res://tools/screenshots.tscn -- --southplus`.
- Duelyst mode (`Data.MODE_DUELYST`): card data from the open-source Duelyst code (CC0,
  downloaded to `../battlegrounds_assets/open_duelyst/source/`) -> `python tools/duelyst_cards.py`
  writes `data/duelyst_cards.json` and `spell_data/duelyst_cards.xlsx`; then `python
  tools/import_duelyst.py` copies the sprites it needs. Factions are colours 6-11 (`Data.mode_colors`).
  Spells are sorceries (`Data.FX_DUELYST_SPELL`, "spell" effects, `Sim._duelyst_spell`) with the
  pack's fx animations (`art/duelyst/fx/`, `View._draw_duelyst_fx`); after importing new art run
  `Godot --headless --path . --import`. Staged shots: `Godot --path . -s res://tools/duelyst_shot.gd`;
  spell check: `-s res://tools/duelyst_spell_check.gd` (headless). Artifacts are equipment
  (`Data.FX_ARTIFACT`, fields in `tools/duelyst_effects.ARTIFACTS`, 3 durability lost when the
  general is hit); `spell_data/duelyst_cards.xlsx` "In game" column shows what's still to do.
  Bloodbound spells (`bloodbound`, their faction's colour, enchantment page, one per book, shared cooldown) and hand-written
  triggered units are in `tools/duelyst_effects.py` (`BLOODBOUND`, `UNITS`); start of turn = respawn,
  end of turn = vanish (`Data.DUELYST_TRIGGERS`); Rebirth makes an Egg (`Sim._make_egg`, `_hatch`).
  Every general is a caster (`Data.DUELYST_GENERALS`); Bloodbound spells have Empowered forms
  (`forms`, `BLOODBOUND_UP`). Timed casting (0.5 s per mana) is `s["timed_cast"]` (select screen, Y).
  Spell Books shot: `Godot --path . -s res://tools/spellbooks_shot.gd`. Card text always says how
  the card plays here: hand-written "here" texts, else made from its effects by
  `tools/duelyst_text.py` (Duelyst's wording is only in the spreadsheet's last column). The general's Bloodbound spell comes on top of
  the 12 (`Data.counted` leaves it out of the size and colour caps). Units the art pack lacks borrow another's
  sheet in `data/duelyst_map.json`; a "-gold" style suffix makes `import_duelyst.py` recolour it (`RECOLORS`). Cards made
  for this game are appended in `tools/duelyst_cards.py` (Moondrop Elixir).
- Large crystals are `p["crystal"]` = [x, y, line it feeds, punched]; punching your own once turns it
  to the next colour for 2 life (`Sim._punch_crystal`); the next crystal follows the one taken
  (`Sim.next_line`, `p["next_line"]`).
- Enabling (the draw mechanic, every mode): `Sim._enable` picks a random book card (`p["enabled"]`,
  max `Data.ENABLE_MAX` a duel via `p["en_used"]`): 3 at the start, 1 per large crystal picked up;
  an enabled creature cast gets +1/+1 (`p["cast_en"]`); the View glows enabled menu boxes.
- Voices: `python tools/make_voices.py` makes text-to-speech packs with the Windows voices
  (Dwarves, Wyrmkin, The Lab, Silver Wyrms, Narrator) for every card name; a caster uses the pack
  named like it or the one picked in Spell Books. Duelyst has one pack per faction (Lyonar...
  Vanar, `DUELYST_PACKS`) with only that faction's cards; the generals use their faction's
  (`Data.duelyst_starters` "voice"). After new Duelyst cards: `python tools/make_voices.py Lyonar
  Songhai Vetruvian Abyssian Magmar Vanar`, then `Godot --headless --path . --import`.
- Art (all from `art/`): wizards are the kaiju heads (`art/<kaiju>/head_*.png`) with Magmanamus's
  hands; big creatures use the overhead kaiju sheets (`fiverrtopdown.png` + colour variants,
  80x74 cells facing up; `variant_blue_kaiju.png` is a hue shift of the green one); small creatures
  use the wrestler sheets (`*_td.png`, 96x54 cells facing right). Card -> sprite is
  `View.CREATURE_ART`.
- The court, portals and spell menu follow the original game (see `docs/DESIGN.md`): halves split
  at `Data.ARENA_W / 2`, crossing burns (`Sim._tick_line`); creatures re-form at their portal
  (`px`, `py`) after every fight; the menu is `p["menu"]` (`Sim.MENU_TOP` or a card type),
  `p["page"]` and `p["book"]` (three lists, up to `SLOTS * PAGES` = 9 cards each, pages wrap). Pad: LB attack, RB shield,
  L3 dodge, face buttons = menu, triggers = pages.
- Mana is per colour: `p["lines"]` (colours in pick order), `p["mana"]` / `p["max_mana"]` /
  `p["mana_t"]` are arrays per line, each capped at `Data.line_cap(colours)` = 12 / colours (mono 12,
  dual 6, tri 4). Cards cost their own colour. Enchantments are permanent
  (`p["ench"]`: [card, frames, extra]) until `Sim._dispel`.
- Creature roles (`Data.role_of`): attacker / defender / backliner (`Sim._tick_holder`). Creature vs
  creature is `CR_FIGHT` rounds of `Data.ROUND_FRAMES` (80 frames, ~1.33 s, from the original's video; damage at the end) (`Sim._engage`, `_fight_round`); every role
  vanishes and re-forms at its portal after a fight, keeping its damage. Books sort cheapest first.
- `Data.CARDS` is built at runtime (`Data.load_cards`): `BASE_CARDS` plus Card Workshop cards from
  `data/custom_creatures.json` (and `user://custom_creatures.json`, left out online so both peers have
  the same ids). Legendaries get a hidden slot-spell card right after them ("alt"). Workshop
  sorceries are FX_SPELL (`eff`, `v`, `aim`; `Sim._cast_spell`); enchantments reuse the base effects
  with an amount (`amt`, `Sim.ench_amount`). Per-wizard books: `Data.BOOKS` from
  `data/spell_books.json` (`Data.book_for`, colours locked on select). The Workshop
  (`scripts/workshop.gd`) is on the title menu in every build; it saves to `res://data/` from the editor,
  else to `user://` (the browser's storage on itch.io), which stays out of online matches.
- Plus South+ (`Data.MODE_SOUTH_PLUS`, key "SOUTH_PLUS", under Plus South on the title menu): Plus South's
  rules and card pool (`Data.rules_mode` maps it to South) with its own casters only, starting with the
  user's "0731" net decks (0731RG, 0731WB, 0731monoGreen) - the base of a future pre-made-decks demo.
  South+ only: a buff spell is on a creature at most once until it respawns (`c["tspells"]`, keys from
  `Sim._spell_key`: card x2 + empowered, multi-spell forms count as one); single-target buffs skip to
  the next-closest creature without it, Warrior's Honor / Overrun skip the ones that have it.
  South+ only: life over 20 refills white mana instead (`Sim._gain_life`, every life gain goes through it).
  South+ own card versions: `Data.SOUTH_PLUS_SWAP` (book name -> South+ card, used by `in_mode` and
  `read_precons`); cards with `"only": [MODE_SOUTH_PLUS]` exist only there. Tranquility -> Book of Tranquility; the Elf cards -> Dwarves: the Dwarf set's (Craftsmen, Cave Ogre / Troll, Rolling Boulder) or South+-only copies
  with "tribe": Dwarf (the High Kings of Prosperity / Combat / Obsession, 4 each, they join the enchantment page when the Book of
  Tranquility breaks (`breaks_book`; legendary, seal an enemy podium while alive; the Elvish enchantments are out of South+), High King of the Pact (4th High King: Ogre 8/8, regen 2, -1/-1 counter
  each respawn (`respawn_ctr`); dies for good -> slot is High King of Memory (12, -2 per dead legendary creature,
  `legend_discount`; deathrattle `memory_rattle` -> `Sim._tranquility_again`: the Book is whole again, the High Kings leave the page)); High King of
  Grudges (its own South+ card on the sorcery page, `grudge_cycle` / `Sim._grudge_slot`: a random Grudge
  (Body / Scream / Despair / Hate Grudge, `grudge_memory`, `p["gr_cast"]`; Despair / Hate: `next_tax`, the enemy's
  next sorcery / creature +4, `p["tax_next_<kind>"]`) until all four are cast, then the High King comes into play on his own (`_grudges_come`), the slot is blank
  while he's out and starts the Grudges over when he dies; every different dead Dwarf +1/+1, Thanes +2 (`grudge`);
  when it dies its slot deals its 4 Memories (`memories`, `shards`), then it's the Avatar again);
  Invading Thane, Dwarven Knight / Thane of Knights, Dwarvish Warrior / Thane of Training (`double_next`: the next Dwarf summoned comes in
  with three +1/+1 counters, `p["double_next"]`)).
  The Elf code reads the card's tribe (`Data.tribe`, default Elf); the Avatar's "memory" / "reconstituted" / "shards"
  (legendary FX_ARTIFACT, dur 2 / 3 if enabled, slot casts Tranquility while worn via `legend_alt`, breaks
  into the `placeholder` card, which can be enabled but not cast).
- Spell stagger (every mode): a creature a spell changes (cast: `Sim._spell_marks` before / `_stagger_changed`
  after `_resolve`; spell shots and fireball splash directly) stands still `Data.SPELL_STAGGER` (30) frames
  (`c["stagger"]`, pauses CR_MOVE / CR_ATTACK, not fights); the View flashes a ring.
- South+ charge spells (`Data.CHARGE_CARDS`: Slagstorm, Scorching Missile, Inferno; `Data.is_charge`): pressing
  one starts `p["charge"]` = [menu, slot, button, X, frames]; holding raises X by `Data.charge_step` (Missile 2,
  from 4; else 1, from 3) every `CHARGE_FRAMES` up to that colour's mana (`Sim._tick_charge`); letting go casts in
  `CHARGE_CAST` paying X, and the spell's number is X. The View rings the X pips yellow. South+ leaves out
  `Data.SOUTH_PLUS_OUT` (Lightning Bolt, Shock). Cards set aside for now (`Data.SOUTH_PLUS_ASIDE`, the user's 2026-11-28 lists, every colour) are out of
  South+ too and listed on the spreadsheet's "South+ set aside" tab; other modes keep them.
- South+ green offers both the Dwarves and the Elves' single cards (`Data.SOUTH_PLUS_SINGLES`: Llanowar Elves,
  Priestess of Titania, Defiant Elf, Elvish Warrior, Giant Spider, Living Hive, Rushwood Elemental, Avatar of Might,
  Gorilla Chieftain, Ancient Silverback; no upgrades). Decks naming those
  load the Elves; the Elf multi-spell names still load the Dwarves.
- South+: a dodge's invulnerability doesn't stop a creature's blow on the wizard (`_creature_strike`, sure); guarding does.
- South+ Tarmogoyf counts only kinds (creature, sorcery, enchantment, artifact: `Sim.goyf_kinds`, at most 4). South+
  Avatar of Spring (`spring_avatar`, legendary + elusive, 10 W/R/G - the first three-colour either-colour card; the colourless Winds one
  is a separate card with the same name, found first by `card_id_any`): counters = `Sim.goyf_types()` (every creature
  type, both graveyards, whole duel; `all_types` cards count each of theirs), then `_avatar_bolts`; dies -> slot is
  Spring Caller (`breaks_into`; 8 W/R/G 7/9 reach defender, types Dryad + Springkin), which on death `mends` it back.
  High King of Grudges: 6/6 reach + provoke defender, `no_bolts`.
- South+: at most 5 creatures (`Sim.max_creatures()`) and 2 of one creature card (`copies_out`, each form its own card).
- South+ has no Winds of Fate. The High Kings' seals are "thrones": one on an enemy podium and one on their owner's
  (`c["seal"]`, `c["seal_mine"]`), freed when the High King dies.
- South+ Giants ("giant": Green Giant, 12, 8/8): 1 less per different creature type cast this duel
  (`p["cast_types"]`, from `_start_cast`; every type on a card counts; at least 1); casting a Giant resets the count to its own type.
- Shapeshifter type (Changeling Realm Walker): `Data.has_type` is true for every type; each cast is a new type for
  the Giants and each one in a graveyard a new type for Tarmogoyf; colours: `Sim.color_is(id, col, helps)` (every
  colour when it helps, none when it hurts) - use it for any new colour check on creatures.
- Runic creatures (the user's term): creatures cast from the enchantment page (the High Kings...); they get
  `c["runic"] = true` (`p["cast_runic"]` from `_start_cast`). South+ Counterspell only counters sorceries
  (`Sim.counterable`); High King of Grudges is never cast (no cast, nothing to counter).
- Counters: `c["ctr"]` = net +1/+1 counters (negative for -1/-1), in power and toughness, kept through
  respawns (`Sim.add_counters`; the View's round badge). South+ Tarmogoyf: counters on summon from
  `Sim.goyf_meter` (types in cards put in graveyards since its owner's last Goyf, `p["goyf_mark"]`).
- Pre-constructed decks (Maraxus, Multani...) are named characters in `data/precons.json` (name, head art
  folder, colours, card names), after the 7 wizard heads on the select screen (`Data.PRECONS`,
  `Data.precon`, `Data.fixed_book`, `View.wiz_name`). Their colours lock like Workshop books.
- Spell Books has two screens (the user's, after the original's Edit Spellbook at 1:02:42 of the 7/31 video): the
  caster (name, head, colours, season, voice), then Accept opens Edit Spellbook (card text left, the book as three
  rows of X / A / B slots with page arrows right, the cards to add in a strip at the bottom; Move left / right,
  Remove, Add, Accept, Back). Saved entries get `"ordered": true` and `Data.book_for` keeps their slot order
  (older entries still sort cheapest first). Saved names resolve through `Data.book_name_id` (old names, South+ swaps).
  Edit Spellbook shows a picked creature's picture (`scripts/card_portrait.gd`: its Duelyst unit idling, an attack every
  4 s; the court's stand-ins otherwise). Shot + load check: `Godot --path . -s res://tools/edit_spellbook_shot.gd`
  (`-- --duelyst` for Duelyst mode). The title menu's ◀ ▶ buttons step once per stick push (`menu._side_step`).
- Player-built casters: the Spell Books screen (`scripts/spellbooks.gd`, on the title menu) saves
  precon-format entries to `Data.CASTERS_PROJECT` (editor) / `CASTERS_LOCAL` (user://, left out
  online); `Data.load_cards` appends them to `Data.PRECONS` with `built = true`.
- Voices: `sounds/<Character>/<Line>.wav` (pre-made characters by name). After adding files run
  `python tools/export_voices.py` (writes `scripts/voices.gd`); the View says a spell's name when a
  cast starts (`View._say_spells`, `voice_line`; card names keyed without spaces/punctuation,
  `VOICE_ALIAS` for odd file names).
- CPU difficulty: `Bot.LEVEL_NAMES` Easy / Medium / Hard in `s["bot_level"]` ([P1, P2], set by game.gd from
  `GameConfig.cpu_level`, the title menu's "CPU" button, saved in settings; missing = Hard, so tests and shot duels
  play the full bot). Knobs are the arrays at the top of bot.gd (dodge / block %, frames between casting looks and
  swings, crystal fetching, Medium's second-best picks; Easy picks at random and skips mana saving and the pump
  plan; Medium skips mana saving); chances come from `Bot._chance` (a hash of the frame window), so input() stays
  pure. Check: `Godot --headless --path . -s res://tools/bot_levels.gd -- 2 1 12` (levels, duels).
- Regenerate N is a card's `regen` (`Sim._kill_creature` pays it, `_regenerate` re-forms the creature
  under a new id so fights and shots let go of it; destroy effects pass `can_regen = false`).
- Creature-level keywords and roles go through `Sim.has_kw(c, bit)` / `Sim.role_of(c)` (card plus
  "until it respawns" grants: `tkw`, `tregen`, `tbuff` (+N/+N), `tpow` (+N/+0), `trole`, `town` (Threaten: the real owner while `own` is the taker), cleared by `_clear_until_respawn`).
- Who fights whom: `Sim._can_fight(c, o)` (flyers only fight flyers; reach/ranged can hit flyers).
  Mana shards are `s["shards"]` ([x, y, colour, frames left]; `Sim._drop_shards`, `_tick_shards`).
- Winds of Fate: colourless cards (`Data.COLORLESS`, flagged `winds`), dealt per duel by
  `Data.winds_deal` into `s["winds"]` (4 cardinals x [sorcery, creature, enchantment]); the wind is
  `s["wind"]` (0-15, `Data.WIND_NAMES`) / `s["wind_t"]` (`Sim._tick_wind`); `Sim._wind_cards` mixes
  the two neighbouring cardinals into `s["wind_cards"]`, copied to each `p["winds"]`; the menu page is `Sim.MENU_WINDS` (Y on the top
  menu; `book_card` reads `p["winds"]` for it). Colourless costs drain the fullest line.
- Creature speed: everyone `Data.BASE_SPEED` (7), haste or the owner's Fervor `Data.HASTE_SPEED` (10)
  (`Sim._speed`); cards' old `spd` values are unused.
- Creature damage carries its source: `hurt_creature(c, dmg, killer_id, src_wiz)` (the creature, or the
  wizard behind a spell/punch). FX_REFLECT (Tephraderm) hits that source back (`Sim._reflect`).
- Casting isn't a wizard state: `p["cast"]` (card, -1 none), `p["cast_t"]`, `p["cast_len"]`
  (`Data.cast_frames`: card "ct", else timed casting 0.5 s per mana + `Data.CAST_RELEASE` 0.3 s, or `Data.CAST_FRAMES` 1 s untimed). The wizard walks meanwhile; other actions
  are masked off until it resolves (`Sim._tick_wizard`).
- Creature types are a card's `types` list (`Data.has_type`). Multi-spells have `multi` (form names),
  resolved to `forms` ids in `Data.load_cards`; `Data.cast_form` picks the form the mana affords
  (`Sim._start_cast`, `can_cast`, the Bot). Forms that aren't book cards are `hidden`.
- Keywords are a mask (`Data.KW_*`); equipment (`Data.is_equipment`: FX_WEAPON / FX_ARMOR / FX_SHIELD_ITEM)
  lives in `p["ench"]` but Tranquility skips it;
  empowered casts are `up_cost/up_p/up_t`; spells target by tag masks (`Data.T_*`, `Sim.targets`) and
  their shots home in (no misses). Cast through `Sim.slot_card`, not `book_card` (legendary swap).
- Cards: 12 per colour in `BASE_CARDS`, in priority order (a book takes the top 12 / 6 / 4 of each
  colour). After changing cards, run `python tools/export_spells.py` to regenerate
  `spell_data/battlegrounds_spells.xlsx`.
  It also writes the "South+" tab from `data/south_plus_cards.json`, which it refreshes by running
  `tools/south_plus_list.gd` headless (every card South+ plays and where it comes from).
- Court: 1040 x 640 (`Data.ARENA_W/H`; was 1120 x 520 until 2026-11-28, made deeper like the original's). Courts
  are colour schemes of the same court (`View.COURTS`: Sand, Frost, Moss, Marble, Clay, Dusk), picked on the
  title menu (`GameConfig.court`, saved in user://settings.cfg with a play count per court, `menu.count_court`);
  display only, never in the sim. Shots: `-- --southplus --court=2`.
- The camera is fixed on the whole court (`View.COURT_ZOOM`, `View.COURT_TOP`); the life panels sit
  above it and the spell menus below. If the court size in `Data` changes, re-fit those.
- The rollback test also fails if any main script doesn't compile (the View and menu aren't run
  headless, so check that line).
- Key presses are latched in `Controls._input` and queued by `InputReader`, so taps shorter than a
  frame (and the browser pane's synthetic keys) still register.
- Preview servers use ports 8070 (web build) and 8071 (duo page); other projects hold 8060/8061.
- The Claude desktop browser pane can't open WebRTC peer connections, so online play has to be
  tested in a regular browser.
