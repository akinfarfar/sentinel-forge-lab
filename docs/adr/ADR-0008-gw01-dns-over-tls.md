# ADR-0008: GW01 resolves DNS over TLS (Quad9) because upstream UDP/53 is intercepted

- **Status:** Accepted
- **Date:** 2026-12-06
- **Deciders:** project owner

This ADR is written as an incident record: symptom → diagnosis → decision.

## Context

### Symptom

SIEM01 (VMnet2, DNS = GW01 `192.168.70.254`) intermittently failed with
`Temporary failure in name resolution`:

- ~15:25Z during `apt full-upgrade` (a second run on the console worked);
- 17:17Z during `wget` of the Splunk package from `download.splunk.com`. `wget` left a **0-byte file**, which then
  **failed the SHA512 check** — the verification chain worked as designed and nothing unverified was installed.

### Diagnosis (all on 2026-12-06)

| # | Test | Result | Meaning |
|---|---|---|---|
| 1 | `dig download.splunk.com @192.168.70.254` (SIEM01) | `SERVFAIL` | GW01's Unbound fails |
| 2 | `dig download.splunk.com @1.1.1.1` (SIEM01) | answer | Name exists; problem is GW01's resolution path (query left via egress rule 5) |
| 3 | `dig +cd … @192.168.70.254` (checking disabled) | still no answer | Not only a validation failure of a good answer |
| 4 | `date -u` on GW01 | correct (NTP) | DNSSEC signature times not the cause |
| 5 | Unbound infra cache | no "lame" servers | Not one broken authoritative server |
| 6 | GW01 IPv6 | no IPv6 address; Unbound still tried AAAA name-server addresses | Adds timeouts, not the root cause |
| 7 | `drill -D @192.5.6.30 splunk.com NS` (a `.com` TLD server) over **UDP** vs **TCP** | UDP answer **127 bytes**, TCP answer **484 bytes** | DNSSEC records (RRSIG/DS) **stripped** from the UDP answer |
| 8 | `drill @192.0.2.1 example.com` — `192.0.2.1` is TEST-NET-1 (RFC 5737), **no server exists there** | **UDP: an answer came back**, from GW01 **and** from the Windows host; TCP: failed | Someone on the path **answers UDP/53 on behalf of any IP** |

**Root cause:** UDP/53 to any destination is transparently intercepted upstream of the home network and answered by
a resolver that strips DNSSEC data. Unbound on GW01 validates DNSSEC (wizard default, runbook step 7), sees answers
without the expected signatures for signed zones, and returns `SERVFAIL`. TCP/53 was not intercepted.

The ISP-supplied ONT/router was checked: no DNS redirection, URL filter, MAC filter or parental control is enabled.
The interception is therefore **most likely ISP-side** (consistent with ISP-level DNS redirection practices) — likely,
**not proven**.

## Alternatives considered

1. **DNS over TLS (DoT) forwarding** from Unbound to a public validating resolver on TCP/853 — encrypted, not
   interceptable without breaking TLS; one trusted upstream.
2. **Turn off redirection on the router** — not possible: the router has no such feature enabled; the cause is upstream.
3. **Unbound `tcp-upstream: yes`** (full recursion over TCP/53) — keeps recursion; slower (TCP handshake to every
   authoritative server), plain-text, and the ISP could start intercepting TCP/53 too.
4. **Disable DNSSEC validation** — makes the symptom disappear. **Rejected:** DNSSEC is exactly what *detected* the
   tampering; turning it off would accept modified answers silently.

## Decision

Option 1. GW01 Unbound forwards all zones (`.`) over TLS to **Quad9**:

- `9.9.9.9` and `149.112.112.112`, port **853**, TLS authentication name **`dns.quad9.net`**;
- configured in the GUI (*Services → Unbound DNS → DNS over TLS*), rendered by OPNsense to `/var/unbound/etc/dot.conf`;
- **DNSSEC validation stays on locally** in Unbound (Quad9 also validates — two independent checks).

## Why

It removes the interception without giving up DNSSEC, needs no change outside the lab, and is a standard, supported
OPNsense feature. Quad9 is a non-profit, filters known-malicious domains, and has two anycast addresses.

## Consequences

- Trust moves to **Quad9** (it sees every lab query). Accepted for a lab; documented here.
- The ISP still sees TLS destination IPs (Quad9) and timing, but not query content.
- If Quad9 is unreachable, GW01 resolution fails (no plain-DNS fallback by design). A second DoT provider may be added.
- **Lab VMs can still bypass GW01 DNS**: egress rule 5 (ADR-0006) allows UDP/TCP 53 and 853 to the internet
  (test 2 above used it). PLANNED: block 53/853 egress except from GW01, so all lab DNS is logged at GW01.
- Splunk download and Ubuntu updates on SIEM01 work again.

## Evidence (VERIFIED 2026-12-06 18:33Z)

- `/var/unbound/etc/dot.conf` (excerpt):

  ```text
  forward-zone:
    name: "."
    forward-tls-upstream: yes
    forward-addr: 9.9.9.9@853#dns.quad9.net
    forward-addr: 149.112.112.112@853#dns.quad9.net
  ```

- `drill -D isc.org @127.0.0.1` on GW01 → flags include **`ad`** (validated).
- `drill dnssec-failed.org @127.0.0.1` → **`SERVFAIL`** (deliberately broken zone is still rejected = validation on).
- `tcpdump -ni vmx0 port 53 or port 853` on GW01 while resolving: only **TCP to 149.112.112.112.853**, **no port 53**.
- From SIEM01: `splunk.com` resolves `NOERROR` via `192.168.70.254`; the Splunk package download succeeded
  (SF-03 runbook, step 10).

## Open items (PENDING)

- GW01 `config.xml` backup **before** this change: not confirmed — take a backup now (outside Git).
- WAN IPv6 = None: recorded in the GW01 runbook (step 9) but listed as open during this incident — re-confirm with a
  screenshot of *Interfaces → WAN*.
- Block lab DNS bypass (see Consequences).

## Lessons

- `grep -r` inside the Unbound chroot (`/var/unbound`) hangs on device nodes → grep specific files.
- `sudo` inside a background job (`&`) is stopped when it asks for a password → use `sudo sh -c '…'` in the foreground.
- `unbound-control` needs root.
- A resolver that answers for a non-existent IP (TEST-NET) is the quickest proof of interception.

## Revisit trigger

- The interception is confirmed gone (test 8 over UDP times out), or
- Quad9 availability/latency causes visible lab issues, or
- DC01 becomes the lab's DNS server (GW01 then becomes its forwarder).
