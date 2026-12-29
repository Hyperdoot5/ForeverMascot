# Forever Mascot 0.4.0-beta17 source

License: GPL-3.0-only. The accompanying LICENSE is the standard GNU GPL v3 text.
Copyright (C) 2026 Hyperdoot5, to the extent copyright subsists.
See README.md for artwork credits and game trademarks.

## Corresponding source
- The Lua source and ForeverMascot.toc are the exact validated beta17 runtime files.
- The 146 TGA files are the exact runtime artwork. The five stand-alone original creature sprites are editable 32-bit uncompressed raster files; edit the pixels/alpha as ordinary TGA artwork. They are not rebuilt by the Classic art generator.
- The original vector shapes/colors for the Classic roster and shared art are contained directly in tools/build_art.py (including adapted Nib desktop-pet vector definitions). The generator is the editable form, not an external vector dependency. Run Python 3 with pillow, numpy and either cairosvg or resvg-py; use python -I tools/build_art.py to regenerate Art.lua and Classic media, or add filename prefixes to limit texture changes. Renderer differences can change exact antialiasing; the shipped TGA files are the validated reference. No game assets need to be extracted.
- Offline Lua 5.1 tests: install lupa with its Lua 5.1 module, then python -I tools/test/run_tests.py. Offline mocks do not prove real-client gamepad taint behavior. The owner reported no errors in beta17 gamepad retest; broader addon combinations remain untested.
- Local runtime package preflight: python -I tools/release/preflight.py --tag v0.4.0-beta17 --output PATH-OUTSIDE-THIS-SOURCE.zip. Output must not exist.
- Optional standalone Windows importer source is tools/importer/ForeverMascotImporter.cs. It is not called by the addon, no binary included. Own images only.

The release archive contains no credentials, personal settings, SavedVariables, user-produced custom artwork, game models, developer test tooling or executable binaries. This source archive contains only the addon source, editable artwork and documented build/test/importer tools.
