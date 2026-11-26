"""Exports the Web build and zips it for itch.io (index.html at the zip root).

Usage, from the project folder:
    python tools/build_web.py [--final] [path/to/Godot.exe]
--final builds the final game instead (the "Web Final" preset: only the spreadsheet's Final Game
cards, no modes; it re-reads the spreadsheet's Final Game tab first, without writing the spreadsheet):
build/final/ and build/battlegrounds-final.zip.
The Godot path defaults to the GODOT env var, then the Desktop 4.7 install.
Output: build/web/ (the export), build/battlegrounds-web.zip (upload this to itch.io), and
build/duo.html (local two-player online test page; serve build/ and open duo.html).
"""
import os
import shutil
import subprocess
import sys
import zipfile

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DEFAULT_GODOT = r"C:\Users\tommm\Desktop\godot\4.7.0\Godot_v4.7-stable_win64.exe"
WEB_DIR = os.path.join(ROOT, "build", "web")
ZIP_PATH = os.path.join(ROOT, "build", "battlegrounds-web.zip")
FINAL_DIR = os.path.join(ROOT, "build", "final")
FINAL_ZIP = os.path.join(ROOT, "build", "battlegrounds-final.zip")


def main():
    args = [a for a in sys.argv[1:] if a != "--final"]
    final = "--final" in sys.argv[1:]
    godot = args[0] if args else os.environ.get("GODOT", DEFAULT_GODOT)
    web_dir = FINAL_DIR if final else WEB_DIR
    zip_path = FINAL_ZIP if final else ZIP_PATH
    if final:
        subprocess.run([sys.executable, os.path.join(ROOT, "tools", "export_spells.py"), "--final-json"], check=True)
    os.makedirs(web_dir, exist_ok=True)
    subprocess.run([godot, "--headless", "--path", ROOT, "--import"], check=False,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    result = subprocess.run([godot, "--headless", "--path", ROOT, "--export-release",
                             "Web Final" if final else "Web", os.path.join(web_dir, "index.html")])
    if result.returncode != 0 or not os.path.exists(os.path.join(web_dir, "index.wasm")):
        sys.exit("Export failed (exit code %d)." % result.returncode)
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for name in sorted(os.listdir(web_dir)):
            z.write(os.path.join(web_dir, name), arcname=name)
    # Local-only two-player test page (served from build/, not part of the zip).
    shutil.copyfile(os.path.join(ROOT, "tools", "web", "duo.html"), os.path.join(ROOT, "build", "duo.html"))
    print("Built %s (%.1f MB). Upload it to itch.io as an HTML game." % (zip_path, os.path.getsize(zip_path) / 1e6))


if __name__ == "__main__":
    main()
