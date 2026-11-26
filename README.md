# Battlegrounds (demo)

A Godot 4.7 demo in the spirit of *Magic: The Gathering Battlegrounds* (Xbox, 2003): two wizards
duel in an overhead arena, grabbing mana and casting creatures and spells in real time.
All five colours are in, and you can take **up to three** (the original allowed two).
Wizards are the floating heads and hands from `art/`; creatures use the overhead kaiju and
wrestler sheets. Online play uses the same delay-based rollback netcode as Starward, over WebRTC,
in the itch.io HTML build. Design and the card list: `docs/DESIGN.md`.

## Play

| | Controller | P1 keys | P2 keys (same keyboard) |
|---|---|---|---|
| Move | Stick / D-pad | WASD | Arrows |
| Attack | LB | U | Numpad 7 |
| Shield (block, hold) | RB | O | Numpad 9 |
| Dodge | Left-stick click | Space | Numpad 0 |
| Spell menu X / A / B / Y | X / A / B / Y | J / K / L / I | Numpad 4 / 5 / 6 / 8 |
| Spell page back / next | LT / RT | Q / E | Numpad 1 / 3 |
| Back to menu | Start / Back | Esc | Esc |

- **Pre-constructed decks:** past the seven wizard heads (up / down) are named characters with a
  fixed deck, Maraxus and Multani, set in `data/precons.json`.
- **Select screen:** left / right moves over the five colours, A picks or drops one (up to
  three; the order you pick them in matters), up / down changes wizard, X readies up.
- **The court:** you own your half. Standing on the enemy's half burns 1 life every 2/3 s.
- **Spell book:** 12 cards (all 12 of one colour, 6 + 6, or 4 + 4 + 4). X = sorceries,
  A = creatures, B = enchantments. Inside a type, three cards sit on X / A / B, LT / RT flip to
  the second page, and Y goes back up.
- **Mana:** each colour is its own line, and a card costs mana of its colour. Grab the large
  mana crystal on your half: the next line in pick order gets +1 maximum and +1 mana. The next
  crystal appears 3 s later, then 6 s, 9 s... (12 in all). Each colour tops out at 12 / colours:
  mono 12, two colours 6 each, three colours 4 each. Lines refill slowly up to their maximum.
- **Enchantments** stay until dispelled (Disenchant, Tranquility).
- **Spell book order:** cheapest first, left to right, then the next page.
- **Creatures** appear on a summoning portal. Attackers walk at the enemy wizard, defenders hold
  their spot (shield marker), backliners stand at your back wall (flag marker). Creature fights go
  in 1.5 s rounds (three punches, both deal damage at the end) until one dies; the survivor re-forms at its portal with its damage kept.
- **Life** 20, 10 minute limit.
- **Targeting is automatic:** bolts go for the first thing in front of you (or whatever the spell's
  tags say) and always hit.
- **Card Workshop:** on the title menu. Make creatures
  (stats, creature type, keywords like trample, lifesteal and divine shield, empowered casts,
  legendary), sorceries (effect + amount + targeting tags) and enchantments (ongoing effects and
  items). They save to `data/custom_creatures.json`. Under **Spell books**, give a wizard its own
  12-card book (saved to `data/spell_books.json`); pick that wizard to play it.
- **Every card:** `spell_data/battlegrounds_spells.xlsx` (regenerate with
  `python tools/export_spells.py`).

## Running it

Open the project in Godot 4.7 and press Play (F5). vs CPU and 2 Players work in the editor;
online needs the browser build.

## How it's built

- `scripts/sim/`: the whole game as data in one dictionary (`Sim.s`), advanced by `Sim.tick()`.
  Integers only, its own collision, no engine physics. The colour select screen is part of the
  sim, so it works the same online. `Data` holds every number and the cards. `Bot` is the CPU,
  a pure function of the state.
- `scripts/view.gd`: draws the state (camera, wizards, creatures, HUD, select screen).
- `scripts/net/`: Starward's netcode: `RollbackSession` (input delay 2, max rollback 8),
  `NetConnection` (WebRTC; room code via the signaling server, or copy & paste codes),
  `WebShare` (real page boxes for the codes on itch.io).
- `tools/signaling/`: the room-code signaling server. The game defaults to the deployed
  `wss://kaiju-clash-signal.onrender.com` (shared with Kaiju Clash and Starward).

## Test

    Godot --headless --path . res://tests/rollback_test.tscn

Sync test (rewinds every frame), two-peer netplay over a simulated lossy, laggy link, and eight
CPU-vs-CPU duels (checks every card gets cast). `Godot --path . res://tools/screenshots.tscn`
saves screenshots to `user://shots/`.

## Build for itch.io

    python tools/build_web.py

Upload `build/battlegrounds-web.zip` to itch.io as an HTML game (960 x 540 or larger, with
fullscreen). For a local two-player online test, serve `build/` (`.claude/launch.json` has
`web-duo` on port 8071 and `signaling`) and open `duo.html` in a regular browser.
