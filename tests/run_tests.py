"""Run each simulated WoW scenario in its own Lua 5.1 runtime."""
from pathlib import Path
import sys
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
addon = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else root / "LakoList"
scenarios = {
    "search": [""],
    "restock": [""],
    "protection": [""],
    "preview": [""],
    "skin": ["login", "late", "disabled"],
    "categories": ["standalone", "baganator"],
    "bindings": ["standalone", "baganator", "opted-out", "opted-in"],
    "integration": ["standalone", "baganator", "category"],
}
for case, modes in scenarios.items():
    for mode in modes:
        runtime = LuaRuntime(unpack_returned_tuples=True)
        args = runtime.table()
        args[0] = (root / "tests" / (case + ".lua")).as_posix()
        args[1] = addon.as_posix()
        args[2] = mode
        runtime.globals().arg = args
        runtime.execute("assert(loadfile(arg[0]))()")
