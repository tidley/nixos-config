# IVPN and Nostr VPN reliability

## Incident: 2026-12-06

IVPN 3.16.1 remained INITIALISED waiting for a WireGuard handshake after
joining Wi-Fi. The immediate repair was IVPN's supported credential rotation:
`ivpn wgkeys -regenerate`, performed while a working IVPN OpenVPN TCP connection
provided connectivity. Reconnecting WireGuard then succeeded on the original
server and UDP port, on the same Wi-Fi, with Nostr VPN running.

This strongly implicates stale/mismatched IVPN WireGuard credential or remote
registration state. Local diagnostics cannot establish which credential
component or provider-side state was invalid. The old keys were nine days old,
inside the configured ten-day rotation interval; age alone does not explain
the failure. No keys or account state belong in Git or the Nix store.

### Evidence

| Trial | Result |
| --- | --- |
| Original London WireGuard, UDP 443, Nostr running | No handshake; physical capture showed three outgoing initiations and no responses in 15 seconds |
| Same connection with the Nostr daemon actually stopped | Same failure; two outgoing initiations and no responses in 12 seconds; zero WireGuard receive bytes |
| Another London endpoint, UDP 2049 | No handshake or incoming response in a short trial |
| Amsterdam WireGuard, UDP 443 | Ten outgoing initiations, no responses in a 50-second capture |
| London OpenVPN, TCP 443 | OpenVPN reported CONNECTED about one second after connection setup began |
| Original London WireGuard after credential rotation | Handshake within roughly two seconds of starting the trial; bidirectional physical traffic; over 100 KiB received after 50 seconds |

The WireGuard transport route, queried with its dynamically obtained fwmark,
used the physical default gateway throughout. Private mesh host routes stayed
in the main table. IVPN's server exception accepted the outgoing handshakes;
the physical capture proves they left the laptop. There was no Nostr egress
table or Nostr policy-routing override during the failing trials. These results
do not support a coexistence conflict or a general block of WireGuard on this
Wi-Fi: the original WireGuard endpoint worked after credential rotation.

Internet loss during failure was expected fail-closed behavior: IVPN had
installed its tunnel default route, firewall and tunnel DNS before establishing
the handshake. The inaccessible tunnel resolver was a consequence of the
failure, not its cause.

### Successful checks after repair

- Internet route selected IVPN's WireGuard interface and policy table.
- Private mesh destination route selected `utun100`.
- `/etc/resolv.conf` selected IVPN's tunnel DNS; public name resolution worked.
- Internet probe: 5/5 replies, mean 20.732 ms, compared with approximately
  21 ms before connecting in the initial diagnostics.
- Private-peer probe: 5/5 replies, mean 54.790 ms.
- Devbox SSH command succeeded; the existing SSHFS shared mount answered
  filesystem queries.
- Remote Hermes HTTP endpoint returned status 200 when queried through devbox
  SSH while WireGuard and Nostr VPN were both running.
- Nostr was already running when the repaired WireGuard connection started.
- Wi-Fi disconnect/reconnect recovered without manually reconnecting or
  restarting either VPN. After an 18-second settling interval, internet and
  private-peer probes both returned 3/3 replies.
- With the tunnel disconnected and IVPN firewall explicitly enabled, an
  internet probe returned 0/2 replies. Reconnecting restored 3/3 replies.

Not fully verified: IVPN-first/Nostr-second startup after the repair (fresh
administrator authentication timed out), a different Wi-Fi network,
suspend/resume, reboot with initially unavailable Wi-Fi, authenticated remote
Hermes Desktop operation, or enforcement of a selected Nostr exit policy.
Devbox connectivity alone is not an end-to-end Hermes Desktop test.

## Ownership and privacy

IVPN owns the default internet tunnel, kill switch, resolver and its mutable
account credentials. Keep the pinned Nixpkgs and VPN packages unchanged.
Credential rotation repairs account state and persists across reboot; a NixOS
rebuild must not replace it with a fixed credential file.

Nostr VPN owns private peer-specific routes. Its egress-guard oneshot restores
durable desired exit protection before networking, reading root-owned state
under `/var/lib/nvpn/egress`. It does not save a physical Wi-Fi gateway. It has
no stop hook: stopping the daemon must not release saved protection.

In the observed configuration Nostr reported `internet_source: direct`, no exit
node, and exit leak protection disabled. This means mesh-only routing with IVPN
as the external internet VPN; it legitimately does not install `nvpn_egress`.
The guard service being active (exited) does not imply that fail-closed Nostr
exit routing is selected. Do not enable a Nostr internet exit to solve an IVPN
handshake failure: that is a separate routing architecture.

The pinned Nostr 4.1.23 implementation reconciles active desired exit policy
inside its daemon, including checking installed kernel policy. Its boot guard
should not be replaced with gateway-specific rules or periodic restarts.
See upstream `crates/nostr-vpn-cli/src/linux_exit_intent.rs` and
`linux_exit_guard.rs` at tag `v4.1.23`.

No firewall exceptions, packet marks, routing tables or network-event restart
hooks were added for this incident. Existing LAN access exceptions remain in
effect. Packet capture inspected transport headers only, without saving a pcap.
No protection was removed to establish a working handshake.

## Recurrence and rollback

For the same symptom, first distinguish transport failure from DNS failure.
Read the selected endpoint and mark with `wg show wgivpn endpoints` and
`wg show wgivpn fwmark`, query the marked transport route, and capture only that
endpoint on the physical egress interface. Never publish `wg showconf`, private
keys, account settings or full unreviewed support bundles.

If several WireGuard endpoints fail with outgoing initiations and no responses,
compare OpenVPN TCP with the kill switch enabled. If OpenVPN works, IVPN's
supported key regeneration is a useful targeted repair before altering local
routing or firewall policy. Keep diagnostic connection trials bounded and
restore a working protected connection after failure. A CLI process timeout
alone does not disconnect a connection attempt owned by the daemon.

The pre-investigation NixOS system generation remains available; no system
rebuild or runtime routing/firewall patch was needed. These repository changes
are documentation/comments only. Rotated credentials cannot usefully be rolled
back to the invalid registration: use IVPN's supported regeneration again if
necessary. OpenVPN TCP 443 was verified as a protected diagnostic fallback,
while the final working connection uses WireGuard UDP 443.
