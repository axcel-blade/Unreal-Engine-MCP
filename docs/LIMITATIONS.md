# Limitations

- **macOS is not tested in Unreal Engine.** The server, its tests and the installer run on macOS in CI, but the plugin was never compiled or used
  in Unreal Engine on a Mac.
- The plugin ships as source. Compile it for each Unreal Engine version, with Visual Studio 2022 or Rider on Windows and Xcode on macOS.
- The editor must be open with a project that has the plugin.
- Editor Python and console commands are not a sandbox ([SECURITY_MODEL.md](SECURITY_MODEL.md)).
- Some tools return `unsupported`, and the production pack was not used in a live editor ([IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md)).
- On Windows, Python 3.11 cannot start the server from a folder with a non-English letter in its path. The project uses Python 3.13, which can.

What was tested is in [TEST_REPORT.md](TEST_REPORT.md).
