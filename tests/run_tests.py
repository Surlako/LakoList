"""Run each simulated WoW scenario in its own Lua 5.1 runtime."""
from pathlib import Path
import sys
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
addon = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else root / "LakoList"
for case in ("search", "restock", "protection", "integration"):
    modes = ["standalone", "baganator", "category"] if case == "integration" else [""]
    for mode in modes:
        runtime = LuaRuntime(unpack_returned_tuples=True)
        args = runtime.table()
        args[0] = (root / "tests" / (case + ".lua")).as_posix()
        args[1] = addon.as_posix()
        args[2] = mode
        runtime.globals().arg = args
        runtime.execute("assert(loadfile(arg[0]))()")
