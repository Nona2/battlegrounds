"""Makes text-to-speech voice packs with the Windows voices (David, Zira): sounds/<Pack>/<Line>.wav for
every card name (built-in cards, Workshop cards, and the final game's renamed cards) plus the
Intro / Victory / Defeat / hurt / taunt lines, then re-runs tools/export_voices.py.

Usage, from the project folder (Windows only):
    python tools/make_voices.py            # only the clips that don't exist yet
    python tools/make_voices.py --force    # remake every clip
    python tools/make_voices.py Dwarves    # only that pack (any number of names)

A caster speaks with the pack named like it (DWARVES -> sounds/Dwarves) or the one picked in Spell
Books. Packs are 16 kHz mono with the silence trimmed (Godot compresses them further on import).
"""
import json
import os
import re
import struct
import subprocess
import sys
import tempfile
import wave

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DATA = os.path.join(ROOT, "scripts", "sim", "data.gd")
CUSTOM = os.path.join(ROOT, "data", "custom_creatures.json")
FINAL = os.path.join(ROOT, "data", "final_cards.json")
SOUNDS = os.path.join(ROOT, "sounds")

DAVID = "Microsoft David Desktop"
ZIRA = "Microsoft Zira Desktop"
# Pack: voice, SSML pitch, SSML rate, and its own non-card lines.
PACKS = {
    "Dwarves": (DAVID, "x-low", "slow", {
        "Intro": "For the mountain!", "Victory": "The mountain stands!", "Defeat": "The forge... goes cold.",
        "Taunt1": "Is that all you've got?", "taunt2": "Stone does not break!", "Taunt3": "Back to the mines with you!",
    }),
    "Wyrmkin": (DAVID, "high", "fast", {
        "Intro": "Burn it all!", "Victory": "Ashes! Nothing but ashes!", "Defeat": "The fire... fades.",
        "Taunt1": "Too slow!", "taunt2": "Feel the heat!", "Taunt3": "You'll burn for that!",
    }),
    "The Lab": (ZIRA, "low", "medium", {
        "Intro": "Begin the experiment.", "Victory": "Hypothesis confirmed.", "Defeat": "The results... were not as expected.",
        "Taunt1": "Fascinating.", "taunt2": "You are a most willing subject.", "Taunt3": "Record the data.",
    }),
    "Silver Wyrms": (ZIRA, "high", "slow", {
        "Intro": "Rise, children of the sky.", "Victory": "The sky is ours.", "Defeat": "Our wings... falter.",
        "Taunt1": "Kneel.", "taunt2": "You cannot reach us.", "Taunt3": "The wyrms are watching.",
    }),
    "Narrator": (DAVID, "medium", "medium", {
        "Intro": "Let the duel begin!", "Victory": "Victory!", "Defeat": "Defeat.",
        "Taunt1": "Is that all?", "taunt2": "Come on!", "Taunt3": "You're finished!",
    }),
}
HURT = {"Minorhurt": "Ugh!", "Mediumhurt": "Argh!", "Majorhurt": "Aaaargh!"}

# Duelyst: one pack per faction with only that faction's cards (its generals speak with it,
# Data.duelyst_starters sets their "voice").
DUELYST = os.path.join(ROOT, "data", "duelyst_cards.json")
DUELYST_PACKS = {
    "Lyonar": (DAVID, "medium", "medium", {
        "Intro": "For the Lyonar Kingdoms!", "Victory": "The light prevails.", "Defeat": "The sun... sets.",
        "Taunt1": "Stand and fight!", "taunt2": "By the light!", "Taunt3": "Yield!"}),
    "Songhai": (ZIRA, "medium", "fast", {
        "Intro": "The way of the blade.", "Victory": "A clean strike.", "Defeat": "Outplayed...",
        "Taunt1": "Too slow.", "taunt2": "You never saw me.", "Taunt3": "Behind you."}),
    "Vetruvian": (DAVID, "low", "slow", {
        "Intro": "The sands remember.", "Victory": "Buried in the dunes.", "Defeat": "The winds... turn.",
        "Taunt1": "The desert is patient.", "taunt2": "Feel the storm.", "Taunt3": "Dust to dust."}),
    "Abyssian": (ZIRA, "x-low", "slow", {
        "Intro": "The shadows hunger.", "Victory": "Darkness falls.", "Defeat": "Back... into the dark.",
        "Taunt1": "Your soul is mine.", "taunt2": "Fear the night.", "Taunt3": "The abyss is waiting."}),
    "Magmar": (DAVID, "x-low", "medium", {
        "Intro": "Feel the roar of Magmar!", "Victory": "The strong survive.", "Defeat": "Back to the egg...",
        "Taunt1": "Roar!", "taunt2": "You are prey.", "Taunt3": "Evolve or die!"}),
    "Vanar": (ZIRA, "high", "medium", {
        "Intro": "Winter is here.", "Victory": "Frozen forever.", "Defeat": "The ice... melts.",
        "Taunt1": "Chilled to the bone?", "taunt2": "Feel the frost.", "Taunt3": "Shatter!"}),
}


def duelyst_names(magic):
    """{faction: {line name: spoken text}}: each faction's cards as the game names them (a name
    already taken gets " (Duelyst)", as Data.duelyst_cards does), spoken without the suffix."""
    out = {f: {} for f in DUELYST_PACKS}
    if not os.path.exists(DUELYST):
        return out
    taken = set(magic)
    for e in json.load(open(DUELYST, encoding="utf-8")):
        if not e.get("playable") or e.get("faction") not in DUELYST_PACKS and e.get("faction") != "Neutral":
            continue
        if e.get("cost") is None or (e.get("attack") is None and not e.get("spell") and not e.get("artifact")):
            continue
        name = e["name"]
        line = name + " (Duelyst)" if name in taken else name
        if name in taken and str(e.get("id", "")).startswith("Custom."):
            line = "%s (%s)" % (name, e["faction"])
        if line in taken:
            line = "%s (%s)" % (name, e["faction"])
        taken.add(line)
        for f in ([e["faction"]] if e["faction"] in DUELYST_PACKS else []):
            out[f][line] = name + "!"
    return out


def card_names():
    """Every card name a caster could cast: built-in cards (not the 'A / B' two-way book cards,
    whose forms are what gets cast), Workshop cards, and the final game's names."""
    names = set(re.findall(r'\{"n": "([^"]+)"', open(DATA, encoding="utf-8").read()))
    if os.path.exists(CUSTOM):
        for e in json.load(open(CUSTOM, encoding="utf-8")):
            if e.get("name"):
                names.add(str(e["name"]))
    if os.path.exists(FINAL):
        for e in json.load(open(FINAL, encoding="utf-8")):
            names.update(str(e["name"]).split(" / "))
    return sorted(n for n in names if " / " not in n and not n.startswith("Fate "))


def file_name(line):
    return re.sub(r"[^A-Za-z0-9]", "", line) + ".wav"


def speak_all(voice, pitch, rate, jobs):
    """jobs: [(text, wav path)] spoken in one PowerShell run (much faster than one per clip)."""
    if not jobs:
        return
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False, encoding="utf-8") as f:
        json.dump([{"t": t, "p": p} for t, p in jobs], f)
        listing = f.name
    ps = r"""
Add-Type -AssemblyName System.Speech
$fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(16000, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono)
$s = New-Object System.Speech.Synthesis.SpeechSynthesizer
$s.SelectVoice('%s')
foreach ($j in (Get-Content -Raw -Encoding UTF8 '%s' | ConvertFrom-Json)) {
  $text = [System.Security.SecurityElement]::Escape($j.t)
  $s.SetOutputToWaveFile($j.p, $fmt)
  $s.SpeakSsml("<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='en-US'><prosody pitch='%s' rate='%s'>$text</prosody></speak>")
}
$s.SetOutputToNull()
$s.Dispose()
""" % (voice, listing, pitch, rate)
    subprocess.run(["powershell", "-NoProfile", "-NonInteractive", "-Command", ps], check=True)
    os.remove(listing)


def trim(path, threshold=300, before=0.03, after=0.12):
    """Cuts the silence the voice leaves before and after the words (over half of each clip)."""
    w = wave.open(path)
    params = w.getparams()
    n = w.getnframes()
    data = w.readframes(n)
    w.close()
    samples = struct.unpack("<%dh" % n, data)
    rate = params.framerate
    first = next((i for i, v in enumerate(samples) if abs(v) > threshold), 0)
    last = n - next((i for i, v in enumerate(reversed(samples)) if abs(v) > threshold), 0)
    a = max(0, first - int(before * rate))
    b = min(n, last + int(after * rate))
    out = wave.open(path, "wb")
    out.setparams(params)
    out.writeframes(struct.pack("<%dh" % (b - a), *samples[a:b]))
    out.close()


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    force = "--force" in sys.argv
    names = card_names()
    duelyst = duelyst_names(names)
    packs = dict(PACKS)
    packs.update(DUELYST_PACKS)
    for pack, (voice, pitch, rate, extra) in packs.items():
        if args and pack not in args:
            continue
        folder = os.path.join(SOUNDS, pack)
        os.makedirs(folder, exist_ok=True)
        lines = dict(duelyst[pack]) if pack in DUELYST_PACKS else {n: n + "!" for n in names}
        lines.update(extra)
        lines.update(HURT)
        jobs = []
        for line, text in lines.items():
            path = os.path.join(folder, file_name(line))
            if force or not os.path.exists(path):
                jobs.append((text, path))
        print("%s: %d clips to make (%d lines)" % (pack, len(jobs), len(lines)))
        speak_all(voice, pitch, rate, jobs)
        for _text, path in jobs:
            trim(path)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "export_voices.py")], check=True)


if __name__ == "__main__":
    main()
