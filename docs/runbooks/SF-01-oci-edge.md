# SF-01 Runbook: OCI cloud edge (`sf-edge01`)

_All steps below were performed and **VERIFIED on 2026-12-05 (UTC)** unless marked otherwise._
Region: Toronto (YYZ, home region). Tenancy identifiers, OCIDs, namespace and CSI are intentionally omitted.

Placeholders: `<HOME_IP>/32` = owner's home public IP, `<EDGE_PUBLIC_IP>` = instance public IPv4.

## Result at a glance

| Item | Value |
|---|---|
| VCN | `sf-vcn` 10.70.0.0/16, DNS `sfvcn.oraclevcn.com`, IPv6 off |
| Internet gateway | `sf-igw`; default route table 0.0.0.0/0 → `sf-igw` |
| Subnet | `sf-public` 10.70.1.0/24, regional, public, DNS label `public` |
| NSG | `sf-nsg-ssh`: ingress TCP 22 from `<HOME_IP>/32` only |
| Instance | `sf-edge01`, VM.Standard.A1.Flex 1 OCPU / 4 GB, Ubuntu 24.04 aarch64, 80 GB boot |
| Private IP | 10.70.1.43 (`enp0s6`) |
| Hardening | full-upgrade, unattended-upgrades, sshd drop-in (no root, no X11, MaxAuthTries 3) |

---

## Step 1: Account and quota checks (read-only)

- **Goal:** know what exists and what costs money before creating anything.
- **Principle:** on a *Pay As You Go* account, anything above the Always Free allowance is billed; check limits first.
- **Checks:** tenancy Active, home region YYZ; plan Pay As You Go (credit card); Compute > Instances, Boot Volumes and
  Block Volumes empty; Limits, Quotas and Usage → A1 core and memory limits shown as **Dynamic**, usage 0.
- **Verification:** console screenshots (see `evidence/SF-01/`).
- **Rollback:** not needed (read-only).

## Step 2: Remove a leftover VCN from an earlier lab

- **Goal:** start from a clean tenancy with no forgotten exposure.
- **Found:** VCN `SOC-TPot-Lab` 10.0.0.0/24 (created 2026-06-11). Its security list allowed all protocols from a
  single /32 and TCP 443 from 0.0.0.0/0. No instances were attached.
- **What happened:** the first *Delete VCN* failed with **409 Conflict** because the default route table still had a
  0.0.0.0/0 → internet gateway rule, so the IGW could not be removed.
- **Fix (reverse dependency order):** remove the route rule → terminate the IGW → delete the VCN.
- **Verification:** VCN list empty.
- **Lesson:** delete cloud resources in **reverse order of dependency** (rules → gateways → subnets → VCN).
  The same order applies when tearing down `sf-vcn` (see Rollback at the end).

## Step 3: Budget guardrail

- **Goal:** be warned early about any unexpected spend.
- **Config:** budget `BUTCEKONTROL`, €1/month, scope root compartment, alert rule **Actual spend ≥ 10%** → 2 e-mail recipients.
- **Verification:** budget Active, alert rule visible in console.
- **Rollback:** delete the budget (not recommended).

## Step 4: VCN `sf-vcn`

- **Goal:** a dedicated address space that does not overlap the host networks (checked in SF-00).
- **Config:** CIDR 10.70.0.0/16, DNS label `sfvcn` → `sfvcn.oraclevcn.com`, IPv6 disabled.
- **Verification:** state Available.
- **Rollback:** delete VCN (only after Steps 5–7 are undone).

## Step 5: Internet gateway and route

- **Goal:** give the public subnet a path to the internet.
- **Config:** IGW `sf-igw`; default route table rule 0.0.0.0/0 → `sf-igw`.
- **Verification:** rule present in default route table.
- **Rollback:** remove route rule, then terminate IGW.

## Step 6: Harden the default security list

- **Goal:** the subnet-wide list should not expose SSH to the internet; SSH is granted per-VNIC by an NSG instead.
- **Principle:** security lists apply to every VNIC in the subnet; NSGs apply only to VNICs that join them (least privilege).
- **Change:** removed ingress TCP 22 from 0.0.0.0/0. Kept ICMP type 3,4 from 0.0.0.0/0 (path MTU discovery)
  and ICMP type 3 from 10.70.0.0/16. Egress: all.
- **Verification:** default SL shows only the ICMP ingress rules.
- **Rollback:** re-add the removed rule (not recommended).

## Step 7: Subnet and NSG

- **Subnet:** `sf-public` 10.70.1.0/24, regional, public, DNS label `public`, default route table + default SL.
- **NSG:** `sf-nsg-ssh`, stateful ingress TCP 22 from `<HOME_IP>/32`, description "SSH from home".
- **Note:** the home IP is dynamic. If SSH suddenly times out, check the current public IP and update the NSG rule.
  Emergency access without SSH: OCI **Console Connection** (serial console).
- **Verification:** subnet Available; NSG has exactly one ingress rule.
- **Rollback:** delete NSG (after detaching VNICs), then subnet.

## Step 8: SSH key (on the Windows host)

- **Command:** `ssh-keygen -t ed25519 -a 64 -f ~/.ssh/sentinel-forge-oci` (with passphrase).
- **Principle:** `-a 64` raises KDF rounds, making an offline passphrase guess on a stolen private key slower.
- **Fingerprint:** ED25519 `SHA256:GJAvb5ANH4/+IeP8K3kVBTvL6aQggdHj6WvhB6WhA3o`.
- Only the `.pub` file is uploaded; the private key never leaves the host and is never committed.

## Step 9: Create instance `sf-edge01`

Review screen was checked before pressing Create.

| Setting | Value |
|---|---|
| Placement | AD-1, on-demand capacity |
| Image | Canonical Ubuntu 24.04 (build 2026.11.05-0) |
| Shape | VM.Standard.A1.Flex, 1 OCPU, 4 GB |
| Networking | VNIC `sf-edge01-vnic`, hostname `sf-edge01`, subnet `sf-public`, public IPv4, NSG `sf-nsg-ssh` |
| SSH key | upload `sentinel-forge-oci.pub` |
| Boot volume | 80 GB, 10 VPU/GB (≈4,800 IOPS, 38.4 MB/s), in-transit encryption on, Oracle-managed key |
| Metadata | IMDS authorization header (v2) required |
| Shielded / confidential | Disabled, see [ADR-0003](../adr/ADR-0003-a1-no-shielded-instance.md) |

Notes:

- The console cost estimator showed **€3.16/month** for the boot volume. This is list price and ignores the Always
  Free allowance. **PENDING:** confirm €0 in Cost Analysis the following day.
- The SSH key line looked concatenated in the console view; verified on the instance that
  `~/.ssh/authorized_keys` contains exactly 1 line.

## Step 10: First login and verification

```bash
ssh -i ~/.ssh/sentinel-forge-oci ubuntu@<EDGE_PUBLIC_IP>
uname -m; lsb_release -d; nproc; free -h; df -h /; ip -4 addr show enp0s6
wc -l ~/.ssh/authorized_keys
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

Observed: `aarch64`, Ubuntu 24.04.5 LTS, kernel 7.0.0-1013-oracle, nproc 1, 3.8 Gi RAM, no swap, `/` 77 G (2.3 G used),
private IP 10.70.1.43 on `enp0s6`, authorized_keys 1 line.

**Host key (TOFU check):** the fingerprint shown at first connect, ED25519
`SHA256:936EwOWU+VL+MJA8v95aiqDEuxgW55HZzUewEiCz+p8`, matched the one read from inside the instance.

## Step 11: OS baseline

### 11a. Updates

```bash
sudo apt update && sudo apt full-upgrade -y
sudo reboot
```

- 81 packages upgraded; kernel 7.0.0-1013 → **7.0.0-1020-oracle** after reboot; `/var/run/reboot-required` cleared.
- **Mistake to remember:** `sudo` applies only to the command it prefixes. In `sudo apt update && apt full-upgrade`
  the second command runs without root and fails; each command in a `&&` chain needs its own `sudo`.
- `needrestart` lists services using old libraries and offers to restart them; a kernel update still needs a reboot.
- `nftables` / `libnftables1` stayed "upgradable": **phased update** at 70% rollout. Left for unattended-upgrades;
  not forced.

### 11b. Automatic security updates and time

- `unattended-upgrades` enabled; `/etc/apt/apt.conf.d/20auto-upgrades` has both
  `APT::Periodic::Update-Package-Lists "1";` and `APT::Periodic::Unattended-Upgrade "1";`.
- `timedatectl`: time zone UTC, NTP synchronized.

### 11c. SSH daemon hardening

`/etc/ssh/sshd_config.d/10-sentinel-forge.conf`:

```text
PermitRootLogin no
X11Forwarding no
MaxAuthTries 3
```

- **Principle:** for most sshd options the **first value read wins**. Drop-ins are read in name order, so `10-` is read
  before cloud-init's `50-cloud-init.conf` and takes precedence.
- Apply: `sudo sshd -t && sudo systemctl reload ssh` (syntax check first; keep the current session open).
- **Verification (live):** new session as `ubuntu` → OK; as `root` → `Permission denied (publickey)` even after the
  correct key passphrase.
- **Rollback:** `sudo rm /etc/ssh/sshd_config.d/10-sentinel-forge.conf && sudo systemctl reload ssh`.

---

## Full teardown (reverse dependency order)

Terminate `sf-edge01` (delete boot volume) → delete NSG `sf-nsg-ssh` → delete subnet `sf-public` →
remove default route rule → terminate `sf-igw` → delete `sf-vcn`.

## Open follow-ups

| Item | Status |
|---|---|
| Cost Analysis shows €0 for the boot volume / instance | PENDING (check next day) |
| Swap on a 4 GB instance once the Wazuh agent runs | PENDING (decision) |
| Wazuh agent + FIM on `sf-edge01` | PLANNED (after SF-SIEM01) |
| VMnet1/VMnet8 host adapter static IP fix (SF-00 item) | PENDING (approval) |
