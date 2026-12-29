# Test report

- **Date:** 2026-12-29
- **Environment:** Windows 11 Pro, Python 3.11 and 3.13. CI also uses Windows, macOS and Ubuntu.

## Automated checks

| Check | Windows | macOS |
|---|---|---|
| Unit tests with a simulated editor | Pass | In CI |
| Installers: install, update and uninstall in a user folder named `Müller home` (`tests/installer/run_installers.py`) | Pass | In CI |

CI results are on the [Actions page](https://github.com/axcel-blade/Unreal-Engine-MCP/actions/workflows/ci.yml).

## In Unreal Engine

Earlier results from Unreal Engine 5.8.4 are in [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md).

## Not tested

- Unreal Engine on macOS: compiling the plugin, finding the engine and every tool.
- Unreal Engine on Windows for this report. It changed the installers, scripts, CI and documentation, not the tools or the plugin.
- The production pack in a live editor.
