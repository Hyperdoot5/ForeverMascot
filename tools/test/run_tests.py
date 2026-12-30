"""Run Forever Mascot's tests in Lua 5.1 (the game's Lua version), outside the game.

Needs:  py -m pip install lupa
Run:    py -I tools/test/run_tests.py      (from the addon folder; exit code = failures)
"""
import os
import sys

try:
    import lupa.lua51 as lupa
except ImportError:
    sys.exit("lupa with Lua 5.1 is missing: py -m pip install lupa")

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON_DIR = os.path.dirname(os.path.dirname(HERE))


def read(name):
    with open(os.path.join(HERE, name), encoding="utf-8") as f:
        return f.read()


def main():
    failures = 0
    for suite in ("tests.lua", "adoption_beta10.lua", "movement_beta10.lua", "movement_beta13.lua", "movement_beta14.lua", "movement_beta15.lua", "gamepad_beta17.lua", "mascot_mode_beta18.lua", "mascot_sounds_beta19.lua", "gamepad_short_beta19.lua", "wardrobe_preview_beta20.lua"):
        lua = lupa.LuaRuntime(unpack_returned_tuples=True)
        print(f"{suite}: {lua.eval('_VERSION')}", flush=True)
        lua.globals().ADDON_DIR = ADDON_DIR.replace(chr(92), "/")
        lua.execute(read("mock_wow.lua"))
        failures += lua.execute(read(suite)) or 0
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
