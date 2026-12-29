"""The helper scripts on Windows, macOS and Linux."""

from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path
from types import ModuleType

import pytest

ROOT = Path(__file__).resolve().parents[1]


def load(name: str) -> ModuleType:
    spec = importlib.util.spec_from_file_location(name, ROOT / "scripts" / f"{name}.py")
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


@pytest.mark.parametrize(
    ("platform", "script"),
    [("win32", "RunUAT.bat"), ("darwin", "RunUAT.sh"), ("linux", "RunUAT.sh")],
)
def test_build_script(monkeypatch: pytest.MonkeyPatch, platform: str, script: str) -> None:
    monkeypatch.setattr(sys, "platform", platform)
    assert load("build_plugin").RUN_UAT == script


def test_finds_unreal_on_macos(monkeypatch: pytest.MonkeyPatch, tmp_path: Path) -> None:
    monkeypatch.setattr(sys, "platform", "darwin")
    monkeypatch.setattr(Path, "home", lambda: tmp_path)
    folder = tmp_path / "Library/Application Support/Epic/UnrealEngineLauncher"
    folder.mkdir(parents=True)
    install = {"AppName": "UE_5.8", "InstallLocation": "/Users/Shared/Epic Games/UE_5.8"}
    text = json.dumps({"InstallationList": [install]})
    (folder / "LauncherInstalled.dat").write_text(text, encoding="utf-8")
    found = load("detect_unreal").launcher_installs()
    assert {"name": "UE_5.8", "path": "/Users/Shared/Epic Games/UE_5.8"} in found


def test_registers_clients_on_macos(monkeypatch: pytest.MonkeyPatch, tmp_path: Path) -> None:
    monkeypatch.setattr(sys, "platform", "darwin")
    module = load("register_clients")
    cursor, claude = module.config_files(tmp_path / "Müller home")
    assert claude.parent == tmp_path / "Müller home/Library/Application Support/Claude"
    assert not module.register(cursor)
    claude.parent.mkdir(parents=True)
    other = {"command": "x", "args": ["Müller"]}
    text = json.dumps({"mcpServers": {"other": other}}, ensure_ascii=False)
    claude.write_text(text, encoding="utf-8")
    assert module.register(claude)
    servers = json.loads(claude.read_text(encoding="utf-8"))["mcpServers"]
    assert servers["other"] == other
    assert servers["unreal-engine-mcp"]["args"][2] == str(ROOT)
    claude.write_text("// not JSON", encoding="utf-8")
    assert not module.register(claude)
    assert claude.read_text(encoding="utf-8") == "// not JSON"
