"""Writes data/licenses.json, the license notices shown on the credits screen.

Godot's own notices are missing from it, since the game asks the engine for those.

Run it again after updating a plugin, a font or an Android library:

    python3 tools/build_licenses.py ~/.gradle/caches/modules-2/files-2.1/com.google.android.gms

That folder is there once the Android app has been built. The Google Play Services
libraries in it hold the notices for the open-source code that they contain.
"""
import json
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# section, name, license, platform (empty for all), file with the notice
BUNDLED = [
    ("Plugins", "Godot Play Game Services", "MIT", "Android", "addons/GodotPlayGameServices/LICENSE"),
    ("Plugins", "Godot iOS Plugins", "MIT", "iOS", "ios/plugins/GameCenter/LICENSE"),
    ("Plugins", "Godot Share", "MIT", "", "addons/SharePlugin/LICENSE"),
    ("Fonts", "Lilita One", "OFL 1.1", "", "assets/fonts/LilitaOne-OFL.txt"),
    ("Fonts", "Nunito Sans", "OFL 1.1", "", "assets/fonts/NunitoSans-OFL.txt"),
]

# What the plugins and Godot's Android template add, all under the Apache License
ANDROID_LIBRARIES = [
    ("AndroidX", "Copyright The Android Open Source Project"),
    ("Error Prone Annotations", "Copyright The Error Prone Authors"),
    ("Gson", "Copyright 2008 Google Inc."),
    ("Guava", "Copyright The Guava Authors"),
    ("JSpecify", "Copyright The JSpecify Authors"),
    ("Kotlin", "Copyright JetBrains s.r.o. and Kotlin Programming Language contributors"),
]


def read_play_services(folder: Path) -> dict[str, str]:
    notices: dict[str, str] = {}
    for aar in sorted(folder.rglob("*.aar")):
        with zipfile.ZipFile(aar) as archive:
            if "third_party_licenses.json" not in archive.namelist():
                continue
            index = json.loads(archive.read("third_party_licenses.json"))
            text = archive.read("third_party_licenses.txt")
        for name, span in index.items():
            notice = text[span["start"]:span["start"] + span["length"]].decode().strip("\n")
            # Libraries built at different times have older, shorter copies of some
            if len(notice) > len(notices.get(name, "")):
                notices[name] = notice
    return notices


def name_license(notice: str) -> str:
    start = " ".join(notice[:1500].split())
    for phrase, name in [("Apache License", "Apache 2.0"), ("MIT License", "MIT"), ("bsd-license", "BSD")]:
        if phrase in start:
            return name
    raise SystemExit(f"Unknown license: {start[:200]}")


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    play = read_play_services(Path(sys.argv[1]).expanduser())
    if not play:
        raise SystemExit("Found no Google Play Services libraries in that folder")

    # Most of the notices are the same license, so each text is only stored once
    texts: list[str] = []

    def add_text(text: str) -> int:
        if text not in texts:
            texts.append(text)
        return texts.index(text)

    entries = [
        {"section": section, "name": name, "license": license_name, "platform": platform,
         "text": add_text((ROOT / path).read_text(encoding="utf-8").strip("\n"))}
        for section, name, license_name, platform, path in BUNDLED
    ]
    apache = play["Error Prone"]
    entries += [
        {"section": "Libraries", "name": name, "license": "Apache 2.0", "platform": "Android",
         "copyright": copyright_line, "text": add_text(apache)}
        for name, copyright_line in ANDROID_LIBRARIES
    ]
    entries.append({
        "section": "Libraries", "name": "Google Play Services", "platform": "Android",
        "children": [
            {"name": name, "license": name_license(notice), "text": add_text(notice)}
            for name, notice in sorted(play.items(), key=lambda item: item[0].lower())
        ],
    })
    out = ROOT / "data/licenses.json"
    out.write_text(json.dumps({"entries": entries, "texts": texts}, indent="\t", ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Wrote {out.relative_to(ROOT)}: {len(play)} notices from Google Play Services, {out.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
