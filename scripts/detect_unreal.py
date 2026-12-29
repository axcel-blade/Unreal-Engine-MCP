"""Detect installed Unreal Engine versions on Windows and macOS."""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path


def launcher_installs() -> list[dict]:
    builds = []
    if sys.platform == "darwin":
        appdata = Path.home() / "Library" / "Application Support"
        folders = [Path("/Users/Shared/Epic Games")]
    else:
        appdata = Path(os.environ.get("PROGRAMDATA", r"C:\ProgramData"))
        folders = [Path(f"{drive}/Program Files/Epic Games") for drive in ("C:", "D:", "E:")]
    manifest = appdata / "Epic" / "UnrealEngineLauncher" / "LauncherInstalled.dat"
    if manifest.is_file():
        data = json.loads(manifest.read_text(encoding="utf-8"))
        for item in data.get("InstallationList", []):
            if "UE_" in item.get("AppName", "") or item.get("AppName", "").startswith("UE"):
                builds.append({"name": item.get("AppName"), "path": item.get("InstallLocation")})
    # common paths
    for folder in folders:
        for p in folder.glob("UE_*") if folder.exists() else []:
            builds.append({"name": p.name, "path": str(p)})
    # dedupe
    seen = set()
    out = []
    for b in builds:
        key = str(b.get("path"))
        if key in seen:
            continue
        seen.add(key)
        out.append(b)
    return out


def main():
    installs = launcher_installs()
    print(json.dumps({"installs": installs}, indent=2))
    return 0 if installs else 1


if __name__ == "__main__":
    raise SystemExit(main())
