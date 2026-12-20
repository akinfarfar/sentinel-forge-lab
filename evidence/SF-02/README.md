# SF-02 evidence index

Evidence for the [SF-02 network runbook](../../docs/runbooks/SF-02-vmware-lab-network.md) (items 1–7) and the
[SF-02 GW01 runbook](../../docs/runbooks/SF-02-gw01-opnsense.md) (items 8–21). Keep originals **outside Git**
and commit only sanitized copies or text excerpts.

## Masking rules for this phase

- Replace the home LAN with `<HOME_LAN>/24`; mask MAC addresses, host name and the Windows user name / profile path.
- Commit only the VMware adapters and services; trim unrelated adapters (Wi-Fi, Ethernet, WSL, Hyper-V) from outputs.
- GW01: keep only the last octet of MAC addresses; lab-private IPs (192.168.70/80/90/124.x) and fingerprints may stay.
- **Never commit** `config.xml` (password hashes), private keys, the root password, or screenshots showing the browser's
  bookmarks/profile. Crop GUI screenshots to the page content.

## Expected files

| # | File (suggested name) | Content | Step | Commit? | State |
|---|---|---|---|---|---|
| 1 | `01-registry-vmnetconfig.txt` | `VMnetConfig` subnets for vmnet1 / vmnet8 | 1 | yes | VERIFIED |
| 2 | `02-vmnetdhcp-services.txt` | `vmnetdhcp.conf` excerpt + VMnetDHCP / NAT services Running | 1 | yes | VERIFIED |
| 3 | `03-apipa-before.txt` | VMnet1 / VMnet8 with 169.254.x only | 2 | yes | VERIFIED |
| 4 | `04-adapters-after-fix.txt` | VMnet1 .23.1 and VMnet8 .124.1, PrefixOrigin Dhcp | 4 | yes | VERIFIED |
| 5 | `05-editor-vmnet2-3-4.png` | Virtual Network Editor list with VMnet1/2/3/4/8 | 5 | yes | VERIFIED |
| 6 | `06-vmnet4-host.txt` | VMnet4 192.168.90.1/24 Manual | 5 | yes | VERIFIED |
| 7 | `07-after-reboot.txt` | Step 6 output after a restart | 6 | yes | PENDING |
| 8 | `08-iso-sha256.txt` | `Get-FileHash` output + both expected values (mirror, announcement) | GW01 1 | yes | VERIFIED |
| 9 | `09-gw01-vmx-excerpt.txt` | `firmware`, `ethernetN.virtualDev`, vnet, `memsize` lines (MACs masked) | GW01 2–3 | yes | VERIFIED |
| 10 | `10-mac-mapping.txt` | Console `ifconfig` MACs vs `.vmx` (last octet only) | GW01 4 | yes | VERIFIED |
| 11 | `11-console-assignment.png` | Console menu: WAN vmx0, LAN vmx3 192.168.90.254, OPT1/OPT2 | GW01 5 | yes | VERIFIED |
| 12 | `12-tnc-443.txt` | `Test-NetConnection 192.168.90.254 -Port 443` True from 192.168.90.1 | GW01 6 | yes | VERIFIED |
| 13 | `13-gui-cert-fingerprint.txt` | Console fingerprint and browser fingerprint side by side | GW01 6 | yes | VERIFIED |
| 14 | `14-dashboard-after-update.png` | Dashboard: 26.7.10p2, FreeBSD 15.1-RELEASE-p7, OpenSSL 3.5.10, WAN_DHCP active, interfaces | GW01 8–9 | cropped | VERIFIED |
| 15 | `15-firmware-up-to-date.png` | *System → Firmware*: packages up to date | GW01 8 | yes | VERIFIED |
| 16 | `16-snapshot-list.png` | VMware Snapshot Manager with `GW01-26.7-fresh-install` | GW01 8 | yes | VERIFIED |
| 17 | `17-sshd-T-hostkey.txt` | `sshd -T` excerpt + `/conf/sshd/ssh_host_ed25519_key.pub` fingerprint from console | GW01 10 | yes | VERIFIED |
| 18 | `18-dashboard-segments.png` | Dashboard *Interfaces*: SERVERS .70.254, CLIENTS .80.254, WAN, LAN | GW01 11 | cropped | VERIFIED |
| 19 | `19-lab-seg-rules.png` | *Firewall → Rules → LAB_SEG* with the 5 rules in order (+ aliases, group) | GW01 12 | yes | VERIFIED |
| 20 | `20-pfctl-sr.txt` | `pfctl -sr` excerpt (anti-spoof + LAB_SEG rules) | GW01 12 | yes | VERIFIED |
| 21 | `21-live-traffic-test.txt` | Step 13 test results + firewall live log excerpt (done from SIEM01, see [evidence/SF-03](../SF-03/README.md) items 9–10) | GW01 13 | yes | VERIFIED (spoof test PENDING) |

## Screenshots

Sanitized screenshots in time order: [SCREENSHOTS.md](SCREENSHOTS.md).
