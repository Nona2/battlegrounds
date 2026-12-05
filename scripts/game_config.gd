class_name GameConfig
## Settings chosen on the title menu that the match reads when it starts.
## Static, so they survive the scene change from the menu to the match.

enum Mode { SOLO, LOCAL_2P, ONLINE }

static var mode := Mode.SOLO

## The play mode (Data.MODES) picked on the title menu's first screen; -1 until one is picked.
## Duels, the select screen and Spell Books all use it.
static var play_mode := -1

## The court colours (View.COURTS) this player picked on the title menu: only their screen shows it.
static var court := 0

## The CPU's difficulty (Bot.LEVEL_NAMES: Easy, Medium, Hard), picked on the title menu.
static var cpu_level := Bot.MEDIUM

## Online match: the open connection (set by the menu once connected), else null.
static var net: NetConnection = null

## The public signaling server. It's the one Kaiju Clash already uses (kaiju-clash-signal on
## Render's free plan): the protocol is game-agnostic room codes, so this game shares it too.
## Point this at your own deploy of tools/signaling if you'd rather keep them separate.
const DEFAULT_SIGNALING_URL := "wss://kaiju-clash-signal.onrender.com"

## Signaling server address shown (and editable) in the Online menu.
## Web pages served over https (itch.io) need a wss:// address. Local testing: ws://localhost:9080.
static var signaling_url := DEFAULT_SIGNALING_URL

## A message for the Online menu after an online match ends (e.g. the other player left).
static var online_message := ""
