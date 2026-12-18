"""Isolate the pure slot observers without linking the controller or its transports."""

from pathlib import Path
import subprocess
import sys

repo, revision = sys.argv[1:]


def source(name):
    path = f"{revision}:core/programs/fleet/{name}.hirsel"
    return subprocess.check_output(["git", "-C", repo, "show", path], text=True)


slots = source("placement_pool")
load = source("live_control")
parts = [
    slots[:slots.index("fn trace_row(")],
    slots[slots.index("pub fn slot_balance("):],
    load[load.index("type NodeLoad {"):load.index("fn load_of(")],
    load[load.index("fn shift("):load.index("fn charge(")],
]
Path("observers/slots.hirsel").write_text("\n".join(parts))
