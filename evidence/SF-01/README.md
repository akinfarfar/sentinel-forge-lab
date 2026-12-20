# SF-01 evidence index

Evidence for the [SF-01 runbook](../../docs/runbooks/SF-01-oci-edge.md). Screenshots usually contain identifiers;
keep originals **outside Git** and commit only sanitized copies or text excerpts.

## Masking rules for this phase

- **Billing / subscription screens show postal address, e-mail and card details: never commit them, not even masked.**
- Mask tenancy name, OCIDs, object storage namespace, CSI, user names and e-mails.
- Replace the home public IP with `<HOME_IP>` and the instance public IP with `<EDGE_PUBLIC_IP>`.
- Never include private keys or `~/.ssh` contents other than the `.pub` fingerprint.

## Expected files

| # | File (suggested name) | Content | Step | Commit? |
|---|---|---|---|---|
| 1 | `01-tenancy-region.png` | Tenancy status Active, home region YYZ | 1 | masked only |
| 2 | `02-plan-payg.png` | Plan type Pay As You Go | 1 | **no** (billing) |
| 3 | `03-empty-compute-volumes.png` | Instances, boot volumes, block volumes empty | 1 | yes |
| 4 | `04-a1-limits.png` | A1 core/memory limits Dynamic, usage 0 | 1 | yes |
| 5 | `05-leftover-vcn-deleted.png` | VCN list empty after deleting `SOC-TPot-Lab` | 2 | yes |
| 6 | `06-budget-alert.png` | Budget €1 + alert rule 10% (recipients masked) | 3 | masked only |
| 7 | `07-sf-vcn.png` | `sf-vcn` 10.70.0.0/16 Available | 4 | yes |
| 8 | `08-route-igw.png` | Route 0.0.0.0/0 → `sf-igw` | 5 | yes |
| 9 | `09-default-sl.png` | Default SL with ICMP-only ingress | 6 | yes |
| 10 | `10-subnet-nsg.png` | `sf-public` + `sf-nsg-ssh` rule | 7 | masked (`<HOME_IP>`) |
| 11 | `11-create-review.png` | Create Instance review screen | 9 | masked |
| 12 | `12-first-login.txt` | Step 10 command output | 10 | masked (`<EDGE_PUBLIC_IP>`) |
| 13 | `13-full-upgrade.txt` | upgrade summary, `uname -r` after reboot | 11a | yes |
| 14 | `14-unattended-time.txt` | `20auto-upgrades`, `timedatectl` | 11b | yes |
| 15 | `15-sshd-test.txt` | `sshd -T` excerpt + ubuntu OK / root denied | 11c | masked |
| 16 | `16-cost-analysis.png` | Cost Analysis 2026-12-01…05 €0.00, all services (VERIFIED 2026-12-06) | follow-up | masked only |

## Screenshots

Not published in this copy; see [SCREENSHOTS.md](SCREENSHOTS.md).
