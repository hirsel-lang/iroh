"""Drive two native processes through deterministic pipe barriers and real writer loss."""

import signal
import subprocess
from pathlib import Path


def send(child, command):
    child.stdin.write(command)
    child.stdin.flush()


def expect(child, message):
    line = child.stdout.readline()
    if line != message + "\n":
        raise AssertionError(f"expected {message!r}, received {line!r}")
    print(message, flush=True)
    return line.rstrip("\n")


def finish(child, status):
    extra = child.stdout.read()
    actual = child.wait()
    if actual != status or extra:
        raise AssertionError(f"expected exit {status}, got {actual} with trailing {extra!r}")


def launch(directory):
    return subprocess.Popen(
        [Path("relay-ledger").resolve()], cwd=directory,
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
    )


def exercise(pool, mode):
    case = pool + mode
    directory = Path(case)
    (directory / "quota").mkdir(parents=True)
    name = {"R": "Relay", "T": "Transit"}[pool]
    cancel = mode == "C"
    units = 148 if cancel else 74
    print(f"{name}(7) funded={units} cut={'after return' if cancel else 'after hold'}")
    full = f"recovered funded={units} available={units} reserved=0 spent=0 stranded=0"
    lost = "recovered funded=74 available=0 reserved=0 spent=0 stranded=74"
    spent = "recovered funded=148 available=0 reserved=0 spent=148 stranded=0"
    with launch(directory) as writer, launch(directory) as successor:
        send(writer, case + "A")
        expect(writer, full)
        expect(writer, "bare-slot Denied")
        expect(writer, "authorize boot=1 mapping=1 owner=9 pair=1,999 profile=5 frame=37")
        expect(writer, "authorize boot=1 mapping=2 owner=9 pair=2,999 profile=5 frame=37")
        expect(writer, "wrong-profile Denied")
        send(successor, case + "B")
        expect(successor, "exclusive Busy")
        send(writer, expect(successor, "2"))
        expect(writer, f"Hold id=1 units={units}")
        expect(writer, "competing mapping=2 Exhausted")
        if cancel:
            expect(writer, "Cancel id=1 units=148")
            expect(writer, "duplicate-return Stale")
        expect(writer, "cut")

        comm = subprocess.check_output(["ps", "-o", "comm=", "-p", str(writer.pid)], text=True)
        if comm.strip() != "relay-ledger":
            raise RuntimeError(f"unexpected child name {comm!r}")
        writer.kill()
        finish(writer, -signal.SIGKILL)
        print("writer lost SIGKILL", flush=True)
        send(successor, "G")
        expect(successor, "re-fund and wrong-pool Storage")
        if not cancel:
            expect(successor, "Crash id=1 units=74")
        expect(successor, full if cancel else lost)
        expect(successor, "authorize boot=2 mapping=2 owner=9 pair=2,999 profile=5 frame=37")
        expect(successor, "Hold id=2 units=148" if cancel else "after-loss mapping=2 Exhausted")
        expect(successor, "prior-id Stale both-classes and duplicate")
        if cancel:
            expect(successor, "Forward id=2 units=148")
            expect(successor, "charged id=2 attempt=0 legs=37,37")
            expect(successor, "charged id=2 attempt=1 legs=37,37")
        expect(successor, spent if cancel else lost)
        finish(successor, 0)


if __name__ == "__main__":
    for kind in ("R", "T"):
        for cut in ("S", "C"):
            exercise(kind, cut)
