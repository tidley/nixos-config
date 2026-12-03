# IBus 1.5.33 match-rule lifecycle backports

This module fixes the input-latency/one-core CPU problem investigated on
2026-11-29. It keeps the pinned Nixpkgs revision and IBus version, appending
two small upstream fixes to the existing Nixpkgs patches:

* [`a67d95beced69a4728c878d6ae6103029a53e700`](https://github.com/ibus/ibus/pull/2926):
  normalize `org.freedesktop.IBus` to `:1.0` in `RemoveMatch`, just as
  `AddMatch` already does. Without this, ordinary context-proxy subscriptions
  cannot be removed and accumulate while clients remain connected.
* [`6d3332d3e8edeff081e6e7e27059d114002eefd2`](https://github.com/ibus/ibus/issues/2948):
  destroy a rule when client disconnection removes its final recipient.
  Previously that check was unreachable on the removal path.

`default.nix` overrides only `ibus-with-plugins`'s IBus argument. The system
IBus daemon and its plugin bundle receive the fixes; the global `pkgs.ibus`
attribute is not replaced, avoiding a rebuild of its GTK/GNOME reverse
dependencies. NixOS still assembles the configured engine list, including
Phonon. No restart timer, input-source reset loop, or dependency update is added.

## Build and regression checks

The package build runs the existing headless `bus/test-matchrule` test plus
the upstream two-client disconnect regression adapted to the 1.5.33 harness.
The full graphical upstream suite is not enabled.

From this configuration checkout, build the exact configured bundle:

```sh
nix build --no-link --print-out-paths \
  "path:$PWD#nixosConfigurations.nixos.config.i18n.inputMethod.package"
```

`regression.py` starts a disposable IBus daemon inside a private session bus,
performs 200 unique AddMatch/RemoveMatch pairs and 30 client disconnects, then
checks the internal rule count. It never connects to the desktop input bus.
GDB reads only the private daemon's rule-list length. Ptrace permission is
enabled only on that test child; no global ptrace/perf policy is changed.
The structural rule-count check is specific to the IBus 1.5.33 x86_64 ABI.

Run in an environment with Python GI, D-Bus and GDB (for example the Phonon
runtime Nix shell, with `--gdb /path/to/gdb`):

```sh
python modules/ibus-match-rules/regression.py \
  --daemon /path/to/original-ibus/bin/ibus-daemon --expect-leak
python modules/ibus-match-rules/regression.py \
  --daemon /path/to/patched-ibus/bin/ibus-daemon
```

Observed same-version results:

| Build | Baseline rules | After 200 remove pairs | After 30 disconnects |
| --- | ---: | ---: | ---: |
| Original 1.5.33 | 0 | 200 | 230 |
| Backported 1.5.33 | 0 | 0 | 0 |

The existing Phonon packaged-engine integration test passed against the
configured patched bundle. All 97 Phonon Python tests also passed.

## Activation and current session

`configuration.nix` imports this module. Apply it through the normal NixOS
rebuild after reviewing other pending configuration changes. Until new files
are tracked by Git, an explicit `path:` flake includes them:

```sh
sudo nixos-rebuild switch --flake "path:$HOME/nixos-config#nixos"
```

During diagnosis, the user approved activation of only the tested IBus bundle,
without applying unrelated pending home/package edits. That live activation
uses a login-session-only drop-in:

```
$XDG_RUNTIME_DIR/systemd/user/org.freedesktop.IBus.session.GNOME.service.d/90-match-rule-backport.conf
```

Its bundle is protected from garbage collection by the indirect root
`$XDG_RUNTIME_DIR/ibus-match-rule-backport`. Both are temporary; this session's
override is not a substitute for activating the declarative module before a
future login/reboot. After the normal rebuild, remove just these two diagnostic
artifacts and reload user units; do not use `systemctl revert`, which could
remove unrelated overrides. A new login also clears the runtime artifacts.

Verify the effective command with:

```sh
systemctl --user show org.freedesktop.IBus.session.GNOME.service \
  -p ExecStart -p DropInPaths -p MainPID
ibus engine
```

After live activation with Phonon active: IBus was mostly idle (0–1.5% CPU
across the typing-check window), its 20-request Ping median was 0.175 ms,
and its rule table contained 175 live rules and zero empty rules. The user
confirmed responsive typing and working Right Ctrl dictation. A multi-day
soak and activation via a normal system generation remain to be verified.
