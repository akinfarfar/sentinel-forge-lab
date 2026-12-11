# Security and sanitization policy

This repository is **private** while the lab is being built. A sanitized public release may follow in SF-11.
Write everything as if it could become public later.

## Never commit

- Private keys, certificates with keys, SSH keys (`id_*`, `*.pem`, `*.key`, `*.ppk`), API tokens, passwords, OCI config/keys
- `.env` files or any file with real credentials (commit `.env.example` with placeholders only)
- VM disks, snapshots, ISOs, memory dumps (`*.vmdk`, `*.vmx`, `*.vmsn`, `*.vmem`, `*.iso` …)
- Raw logs, PCAPs, database dumps, real event exports
- Model weights and large datasets
- Personal data of any real person

## Sanitize before committing

Replace these with placeholders before any output goes into a document:

| Data | Placeholder |
|---|---|
| Host computer name | `<HOST>` |
| Windows / Linux user names, home paths | `<USER>`, `%USERPROFILE%` |
| Home LAN, public IPs, ISP details | `<HOME_LAN>/24`, `<PUBLIC_IP>` |
| MAC addresses, disk/adapter serials, GUIDs | `<MAC>`, `<SERIAL>` |
| E-mail addresses, account IDs, OCIDs, tenancy names | `<EMAIL>`, `<OCID>` |

Lab-internal addresses (192.168.70/80/90.0/24, 10.70.0.0/16) and documented defaults are fine to keep.

## Before every commit

```powershell
git status          # review the file list
git diff --cached   # review the exact content being committed
```

## If a secret is committed

1. **Revoke / rotate the secret first** — assume it is compromised once pushed.
2. Remove it from the working tree and add a `.gitignore` rule.
3. Rewrite history only if needed, and only after rotation; record what happened in `STATUS.md`.

## Testing scope

Only systems owned by this project are tested. No scanning or attacks against third-party systems.
Public services are never deliberately left vulnerable.
