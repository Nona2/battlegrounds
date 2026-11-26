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
- Web build: `python tools/build_web.py` -> `build/battlegrounds-web.zip` for itch.io.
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
  Everything else is the grey skull head (ground) or green kaiju (flyers) for now.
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
  `tools/duelyst_text.py` (Duelyst's wording is only in the spreadsheet's last column). Cards made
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
  creature is `CR_FIGHT` rounds of `Data.ROUND_FRAMES` (1.5 s, damage at the end) (`Sim._engage`, `_fight_round`); every role
  vanishes and re-forms at its portal after a fight, keeping its damage. Books sort cheapest first.
- `Data.CARDS` is built at runtime (`Data.load_cards`): `BASE_CARDS` plus Card Workshop cards from
  `data/custom_creatures.json` (and `user://custom_creatures.json`, left out online so both peers have
  the same ids). Legendaries get a hidden slot-spell card right after them ("alt"). Workshop
  sorceries are FX_SPELL (`eff`, `v`, `aim`; `Sim._cast_spell`); enchantments reuse the base effects
  with an amount (`amt`, `Sim.ench_amount`). Per-wizard books: `Data.BOOKS` from
  `data/spell_books.json` (`Data.book_for`, colours locked on select). The Workshop
  (`scripts/workshop.gd`) is on the title menu in every build; it saves to `res://data/` from the editor,
  else to `user://` (the browser's storage on itch.io), which stays out of online matches.
- Pre-constructed decks (Maraxus, Multani...) are named characters in `data/precons.json` (name, head art
  folder, colours, card names), after the 7 wizard heads on the select screen (`Data.PRECONS`,
  `Data.precon`, `Data.fixed_book`, `View.wiz_name`). Their colours lock like Workshop books.
- Player-built casters: the Spell Books screen (`scripts/spellbooks.gd`, on the title menu) saves
  precon-format entries to `Data.CASTERS_PROJECT` (editor) / `CASTERS_LOCAL` (user://, left out
  online); `Data.load_cards` appends them to `Data.PRECONS` with `built = true`.
- Voices: `sounds/<Character>/<Line>.wav` (pre-made characters by name). After adding files run
  `python tools/export_voices.py` (writes `scripts/voices.gd`); the View says a spell's name when a
  cast starts (`View._say_spells`, `voice_line`; card names keyed without spaces/punctuation,
  `VOICE_ALIAS` for odd file names).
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
  (`Data.cast_frames`: card "ct" or `Data.CAST_FRAMES`, 1 s for every spell). The wizard walks meanwhile; other actions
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
- The camera is fixed on the whole court (`View.COURT_ZOOM`, `View.COURT_TOP`); the life panels sit
  above it and the spell menus below. If the court size in `Data` changes, re-fit those.
- The rollback test also fails if any main script doesn't compile (the View and menu aren't run
  headless, so check that line).
- Key presses are latched in `Controls._input` and queued by `InputReader`, so taps shorter than a
  frame (and the browser pane's synthetic keys) still register.
- Preview servers use ports 8070 (web build) and 8071 (duo page); other projects hold 8060/8061.
- The Claude desktop browser pane can't open WebRTC peer connections, so online play has to be
  tested in a regular browser.
