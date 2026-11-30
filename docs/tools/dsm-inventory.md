# DSM Inventory 2026.11.1

Read-only inventory collector for DSM 7.4.1. Bash 4.4 is the compatibility target. No extra packages required; unavailable commands are reported. This is an inventory, not a compliance audit.

## Usage

```bash
./scripts/audit/dsm-inventory.sh --help
./scripts/audit/dsm-inventory.sh --section network
./scripts/audit/dsm-inventory.sh --format markdown
sudo ./scripts/audit/dsm-inventory.sh --extended
```

Sections: system, hardware, identity, shell, tools, storage, network, services, packages. Extended mode adds LVM, Btrfs and socket process attribution. It never invokes sudo internally. Review the script before running as root, and use a trusted checkout. Normal mode does not request root.

## Remote collection from Debian

```bash
mkdir -p ~/private-inventory
chmod 700 ~/private-inventory
umask 077
ssh -T NAS-ALIAS '/bin/bash -s' \
  < scripts/audit/dsm-inventory.sh \
  > ~/private-inventory/NAS-ALIAS-$(date +%F).md
```

For one section, use remote command `/bin/bash -s -- --section network`. Do not allocate a PTY for redirected output. For extended collection, use a reviewed local copy on DSM and interactive sudo; do not pipe a sudo password.

## Output and exit codes

Markdown to stdout, collection warning to stderr. Command errors are included in the report. 0 = completed without detected collection errors; 1 = partial report; 2 = invalid arguments. Optional absent tools in discovery are informational. Extended checks omitted in standard mode are not errors. Reports contain private infrastructure information; never commit them to the public repository. No anonymization or JSON support in this release.

## Development and verification

```bash
bash -n scripts/audit/dsm-inventory.sh
shellcheck scripts/audit/dsm-inventory.sh tests/test-dsm-inventory.sh
bash tests/test-dsm-inventory.sh
```

Smoke tests cover syntax, argument validation and identity section selection. DSM integration, extended checks and Bash 4.4 execution must be verified on the lab NAS. The script does not intentionally modify system configuration; ordinary SSH, sudo and command execution may generate system logs. Do not treat an exit code of zero as a health assessment.

## Runtime and status

The script sets a deterministic DSM PATH and LC_ALL=C. The shell section records the incoming and effective PATH. The header includes host and DSM version; the summary includes elapsed seconds and counts for OK, SKIPPED, UNAVAILABLE, DENIED and ERROR. DENIED is used for explicit privilege or readability checks; other command failures remain ERROR. Optional tool discovery is informational and not included in the status counts.
