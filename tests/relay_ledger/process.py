"""Drive two native processes through deterministic pipe barriers and real writer loss."""

import signal
import struct
import subprocess
from pathlib import Path


def send(child, command):
    child.stdin.write(command.encode("ascii") if isinstance(command, str) else command)
    child.stdin.flush()


def expect(child, message):
    line = child.stdout.readline().decode("ascii")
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
        stdin=subprocess.PIPE, stdout=subprocess.PIPE,
    )


def receive_bytes(child, expected, label):
    raw = child.stdout.read(len(expected))
    if raw != expected:
        raise AssertionError(f"{label}: expected {expected.hex()}, received {raw.hex()}")
    print(f"{label} bytes={len(raw)} hex={raw.hex()}", flush=True)
    return raw


def issue(writer, client, pool, scenario):
    tag = {"T": 1, "R": 2}[pool]
    slots = [
        receive_bytes(writer, struct.pack(">QQQQ", tag, 7, 1, mapping), f"provision mapping={mapping}")
        for mapping in (1, 2)
    ]
    mapping = 2 if scenario == "wrong" else 1
    send(client, slots[mapping - 1])
    expect(client, "client installed")
    print(f"destination=999 installed_mapping={mapping}")
    send(writer, "I")
    expect(writer, "Forward id=1 units=148")
    expect(writer, "issue boot=1 id=1 destination=999 attempt=0 legs=37,37 cancel=Stale")
    return receive_bytes(writer, b"\x06" + slots[0] + bytes([3, 7, 8, 9]), "issued")


def deliver(client, wire, scenario):
    if scenario == "drop":
        send(client, "L")
        return expect(client, "no frame")
    send(client, b"F" + wire)
    receive_bytes(client, wire, "client input")
    return expect(client, "BadFrame" if scenario == "wrong" else "Accepted payload=7,8,9")


def exercise(pool, mode, scenario=""):
    case = pool + mode
    directory = Path(case + scenario)
    (directory / "quota").mkdir(parents=True)
    name = {"R": "Relay", "T": "Transit"}[pool]
    cancel = mode == "C"
    units = 74 if mode == "S" else 148
    phase = {"S": "hold", "C": "return", "P": "issue"}[mode]
    print(f"{name}(7) funded={units} cut=after {phase}" + (f" case={scenario}" if scenario else ""))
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
        uncertain = scenario in ("late", "drop")
        if mode == "P":
            wire = issue(writer, successor, pool, scenario)
            if not uncertain:
                verdict = deliver(successor, wire, scenario).split()[0]
                send(writer, verdict[0])
                expect(writer, f"writer observed {verdict}")
        if not uncertain:
            expect(writer, "cut")

        comm = subprocess.check_output(["ps", "-o", "comm=", "-p", str(writer.pid)], text=True)
        if comm.strip() != "relay-ledger":
            raise RuntimeError(f"unexpected child name {comm!r}")
        writer.kill()
        finish(writer, -signal.SIGKILL)
        print("writer lost SIGKILL", flush=True)
        if uncertain:
            print("writer verdict=Unknown")
            deliver(successor, wire, scenario)
        send(successor, "G")
        expect(successor, "re-fund and wrong-pool Storage")
        if mode == "P":
            expect(successor, spent)
            expect(successor, "bare-slot Denied")
            expect(successor, "authorize boot=2 mapping=1 owner=9 pair=1,999 profile=5 frame=37")
            expect(successor, "authorize boot=2 mapping=2 owner=9 pair=2,999 profile=5 frame=37")
            expect(successor, "boot=2 id=1 cancel=Stale charge=Stale issue=Stale")
            expect(successor, "after-loss both mappings Exhausted")
            expect(successor, spent)
            expect(successor, "boot=3 id=1 cancel=Stale charge=Stale issue=Stale")
            finish(successor, 0)
            return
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
    for kind in ("R", "T"):
        for outcome in ("accepted", "wrong", "late", "drop"):
            exercise(kind, "P", outcome)
