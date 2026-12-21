"""One independent desk and placement observer per relay restart experiment."""

import signal
import struct
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from process import expect, finish, receive_bytes, send


def start(program, case):
    return subprocess.Popen(
        [Path(program).resolve()], cwd=case, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
    )


def port(child):
    raw = child.stdout.read(2)
    if len(raw) != 2 or raw == bytes(2):
        raise AssertionError(f"invalid loopback port {raw!r}")
    return raw


def leg(child, context, target):
    number = int.from_bytes(target, "big")
    expect(child, f"LegWrite context={context} conn=1 reservation={context - 1} "
                  f"admission=1 port={number} attempted=37 written=37 datagrams=1 Complete")


def exercise(pool, outcome, worker_loss):
    name, tag = {"T": ("Transit", 1), "R": ("Relay", 2)}[pool]
    case = Path(f"{name}-{outcome}-{int(worker_loss)}")
    (case / "quota").mkdir(parents=True)
    (case / "owners/quota").mkdir(parents=True)
    print(f"{name}(7) reply={outcome} worker_loss={worker_loss}", flush=True)
    with start("pool-observers", case / "owners") as owners, \
            start("relay-udp", case) as writer, start("relay-udp", case) as client:
        expect(owners, "PoolDelta PlacementSlots(7) place=8 Available->Spent units=1 cause=PlaceWrite")
        credit = "PoolDelta WorkerCredits(6) credit=9,1,0,1,1,6 "
        expect(owners, credit + "Available->Available units=1 cause=Funded")
        expect(owners, credit + "Available->Reserved units=1 cause=ReserveAccepted")
        request = receive_bytes(owners, bytes([7, 8, 9]), "node,place,worker")
        send(writer, pool + "A")
        expect(writer, "authorize boot=1 mapping=1 owner=9 pair=1,999 profile=5 revision=3 funded=148")
        relay = port(writer)
        slots = [receive_bytes(writer, struct.pack(">QQQQ", tag, 7, 1, i),
                               f"mapping={i}") for i in (1, 2)]
        wrong = outcome == "refused"
        send(client, (pool + "B").encode() + relay + slots[0] + slots[int(wrong)] + request)
        src, dst = port(client), port(client)
        if len({src, dst, relay}) != 3:
            raise AssertionError("loopback legs must be distinct")
        send(writer, src + dst)
        send(client, "S")
        leg(client, 1, relay)
        expect(writer, "PoolDelta id=1 Available->Reserved units=148 cause=Hold")
        expect(writer, "PoolDelta id=1 Reserved->Spent units=148 cause=Forward")
        leg(writer, 2, dst)
        expect(writer, "sent cancel=Stale")
        send(client, "R")
        receive_bytes(client, bytes([0x31]) + slots[0] + bytes([3]) + request, "UDP received")
        verdict = expect(client, "BadFrame" if wrong else "Accepted")
        if not wrong:
            request = receive_bytes(client, request, "decoded node,place,worker")
        if outcome != "lost":
            send(writer, verdict[0])
            expect(writer, f"writer observed {verdict}")

        comm = subprocess.check_output(["ps", "-o", "comm=", "-p", str(writer.pid)], text=True)
        if comm.strip() != "relay-udp":
            raise RuntimeError(f"unexpected child name {comm!r}")
        writer.kill()
        finish(writer, -signal.SIGKILL)
        print("writer lost SIGKILL verdict=" + ("Unknown" if outcome == "lost" else verdict))
        send(owners, (b"B" if wrong else b"A" + request) + (b"L" if worker_loss else b"S"))
        state, cause = ("Stranded", "Lost") if worker_loss else ("Spent", "Settled")
        expect(owners, credit + f"Reserved->{state} units=1 cause={cause}")
        for boot in (2, 3):
            send(client, "G")
            expect(client, f"boot={boot} cancel=Stale charge=Stale issue=Stale enqueue=Exhausted")
            expect(client, "PoolReconciled funded=148 available=0 reserved=0 spent=148 stranded=0")
            send(owners, bytes([boot]))
            expect(owners, "PoolReconciled WorkerCredits(6) funded=1 available=0 reserved=0 "
                           f"spent={int(not worker_loss)} stranded={int(worker_loss)}")
            expect(owners, "PoolReconciled PlacementSlots(7) funded=2 available=1 reserved=0 spent=1 stranded=0")
        finish(client, 0)
        finish(owners, 0)


if __name__ == "__main__":
    for kind in ("R", "T"):
        for reply, lost in (("accepted", False), ("refused", True), ("lost", False), ("lost", True)):
            exercise(kind, reply, lost)
