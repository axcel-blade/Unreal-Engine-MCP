"""Adds the server to Cursor and Claude Desktop, when they have a config file. macOS and Linux.

The Windows installers do the same in PowerShell.
"""

from __future__ import annotations

import json
import os
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SERVER = "unreal-engine-mcp"


def config_files(home: Path) -> list[Path]:
    if sys.platform == "darwin":
        data = home / "Library" / "Application Support"
    else:
        data = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
    return [home / ".cursor" / "mcp.json", data / "Claude" / "claude_desktop_config.json"]


def register(path: Path) -> bool:
    if not path.is_file():
        return False
    text = path.read_text(encoding="utf-8-sig")
    try:
        config = json.loads(text) if text.strip() else {}
    except ValueError:
        config = None
    if not isinstance(config, dict):
        print(f"warning: skipped {path} (not plain JSON). Add {SERVER} yourself.", file=sys.stderr)
        return False
    shutil.copyfile(path, f"{path}.ue-mcp.bak")
    if not isinstance(config.get("mcpServers"), dict):
        config["mcpServers"] = {}
    config["mcpServers"][SERVER] = {
        # The full path, because applications opened from the Dock may not find uv.
        "command": shutil.which("uv") or "uv",
        "args": ["run", "--directory", str(ROOT), SERVER],
        "env": {
            "UNREAL_ENGINE_MCP_HOST": "127.0.0.1",
            "UNREAL_ENGINE_MCP_PORT": "55557",
            "UNREAL_ENGINE_MCP_SECURITY_MODE": "safe",
        },
    }
    path.write_text(json.dumps(config, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Updated {path}")
    return True


if __name__ == "__main__":
    for file in config_files(Path.home()):
        register(file)
