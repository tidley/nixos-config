"""Same-version IBus match-rule A/B check on a private bus (Linux x86_64).

Requires Python GI and gdb. Reads only the test daemon's rule-list length;
never connects to the desktop bus or handles keyboard/clipboard contents.
"""
import argparse
import ctypes
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time

from gi.repository import Gio, GLib


def allow_test_tracer():
    # Scope ptrace permission to this disposable child, not the workstation.
    if ctypes.CDLL(None).prctl(0x59616D61, ctypes.c_ulong(-1), 0, 0, 0) != 0:
        raise RuntimeError("Cannot allow inspection of the private test daemon")


def count_rules(pid, gdb):
    result = subprocess.run([
        gdb, "-q", "-nx", "-batch", "-iex", "set auto-load off",
        "-iex", "set debuginfod enabled off", "-ex", "set print frame-arguments none",
        "-ex", "set $db = (char *)bus_dbus_impl_get_default()",
        "-ex", 'printf "RULE_COUNT=%u\\n", (unsigned int)g_list_length(*(void **)($db + 80))',
        "-ex", "detach", "-p", str(pid),
    ], check=True, capture_output=True, text=True, timeout=10)
    match = re.search(r"RULE_COUNT=(\d+)", result.stdout)
    if not match:
        raise AssertionError(result.stdout + result.stderr)
    return int(match[1])


def exercise(args):
    with tempfile.TemporaryDirectory(prefix="ibus-match-regression-") as root:
        root = Path(root)
        runtime = root / "runtime"
        runtime.mkdir(mode=0o700)
        address = f"unix:path={root}/ibus-bus"
        env = {**os.environ, "IBUS_ADDRESS": address, "XDG_RUNTIME_DIR": str(runtime),
               "XDG_CONFIG_HOME": str(root / "config"), "XDG_CACHE_HOME": str(root / "cache"),
               "GIO_USE_VFS": "local"}
        env.pop("DISPLAY", None)
        env.pop("WAYLAND_DISPLAY", None)
        daemon = subprocess.Popen([
            str(args.daemon), "--single", "--panel=disable", "--emoji-extension=disable",
            "--cache=none", f"--address={address}",
        ], env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL, preexec_fn=allow_test_tracer)
        clients = []
        try:
            deadline = time.monotonic() + 5
            while not (root / "ibus-bus").exists():
                assert daemon.poll() is None, "Private IBus daemon exited"
                assert time.monotonic() < deadline, "Private bus did not start"
                time.sleep(0.01)

            def connect():
                connection = Gio.DBusConnection.new_for_address_sync(
                    address, Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT |
                    Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION, None, None)
                clients.append(connection)
                return connection

            def call(connection, method, rule):
                connection.call_sync(
                    "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
                    method, GLib.Variant("(s)", (rule,)), GLib.VariantType.new("()"),
                    Gio.DBusCallFlags.NONE, 3000, None)

            client = connect()
            baseline = count_rules(daemon.pid, args.gdb)
            for index in range(args.cycles):
                rule = ("type='signal',sender='org.freedesktop.IBus',"
                        f"interface='org.freedesktop.IBus',path='/regression/Remove{index}'")
                call(client, "AddMatch", rule)
                call(client, "RemoveMatch", rule)
            after_remove = count_rules(daemon.pid, args.gdb)

            for index in range(30):
                temporary = connect()
                call(temporary, "AddMatch", "type='signal',"
                     f"interface='org.freedesktop.IBus',path='/regression/Disconnect{index}'")
                temporary.close_sync(None)
            time.sleep(0.1)
            after_disconnect = count_rules(daemon.pid, args.gdb)
            remove_growth = after_remove - baseline
            disconnect_growth = after_disconnect - after_remove
            print(f"{args.daemon}: baseline={baseline}, after_remove={after_remove}, "
                  f"after_disconnect={after_disconnect}")
            expected = (args.cycles, 30) if args.expect_leak else (0, 0)
            assert (remove_growth, disconnect_growth) == expected, (
                f"Expected rule growth {expected}, got {(remove_growth, disconnect_growth)}")
            print("PASS: " + ("both original leaks reproduced" if args.expect_leak
                              else "RemoveMatch and disconnect leave no stale rules"))
        finally:
            for client in clients:
                if not client.is_closed():
                    client.close_sync(None)
            daemon.terminate()
            try:
                daemon.wait(timeout=5)
            except subprocess.TimeoutExpired:
                daemon.kill()
                daemon.wait()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--daemon", type=Path, required=True)
    parser.add_argument("--gdb", default=shutil.which("gdb"))
    parser.add_argument("--cycles", type=int, default=200)
    parser.add_argument("--expect-leak", action="store_true")
    parser.add_argument("--private-session", action="store_true", help=argparse.SUPPRESS)
    args = parser.parse_args()
    if platform.machine() != "x86_64" or not args.gdb or not args.daemon.is_file():
        parser.error("Requires Linux x86_64, an IBus daemon executable and gdb")
    if args.private_session:
        exercise(args)
    else:
        command = ["dbus-run-session", "--", sys.executable, __file__, "--private-session",
                   "--daemon", str(args.daemon), "--gdb", args.gdb, "--cycles", str(args.cycles)]
        if args.expect_leak:
            command.append("--expect-leak")
        raise SystemExit(subprocess.run(command).returncode)
