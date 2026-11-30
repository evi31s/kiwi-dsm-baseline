# KIWI DSM Baseline — Architecture

Version: 2026.11.1 | Date: 2026-11-30 | Status: LAB validation

## 1. Purpose

Build a reproducible, maintainable, vendor-aligned foundation for Synology administration, inventory, auditing and controlled automation. Develop and validate in an independent lab before production adoption. Prefer simplicity, supported interfaces, traceability, separation of code and operational data, portable Git workflows and minimal dependencies.

## 2. System boundary and reference platforms

DSM is a Linux-based appliance, not a general-purpose Debian distribution. Do not assume standard Linux package management, service configuration, filesystem layout or permissions apply unchanged.

| Platform | Role |
|---|---|
| DS923+ | Tested lab reference |
| DS718+ | Planned validation |
| DS925neo+ | Possible replacement; compatibility unverified |
| DSM 7.4.1 | Target; build 90080 Update 2 observed |
| Debian 13 / XFCE | Development and administration |
| macOS / UTM | Development VM host |

Do not hardcode disk count, volume names or network configuration.

## 3. Responsibilities

Debian hosts development, Git, static analysis, tests and remote administration. GitHub hosts versioned source and generic documentation; standard Git and SSH remain portable. DSM executes small native tools. Containers provide application dependencies but share the DSM kernel; VMs provide their own OS and kernel. DEVONthink or protected local storage holds private inventories and operational documentation.

## 4. Native runtime

Observed on DS923+ on 2026-11-30:

| Component | Version / observation |
|---|---|
| Architecture / kernel | x86_64 / 4.4.302+ |
| Login shell | /bin/sh, resolving to Bash |
| Bash | 4.4.23 |
| Other executable shell | /bin/ash |
| Python / Python3 | 3.8.15 |
| jq | 1.5 |
| curl | 7.86.0 |
| rsync | 3.1.2 |
| iproute2 | ss160111 |
| systemd | 219 |
| Git | 2.39.1; Git Server package 2.39.1-1079 |

These are observations, not guarantees or security patch assessments. Entries in /etc/shells need not exist. Bash invoked as sh behaves differently from native Bash.

Use POSIX sh for simple scripts and Bash 4.4 for complex native tools. Explicitly select the interpreter. Python 3.8 is past upstream support; restrict native use to small standard-library helpers. Use modern Python with uv on Debian or in containers. Do not install pip dependencies into DSM system Python or require additional package managers.

### Deterministic execution

The first streamed inventory missed Synology tools because noninteractive SSH supplied a reduced PATH. Three follow-up tests (original PATH, corrected PATH and package listing, Git resolution/version) were confirmed successful by the operator; raw follow-up outputs were not supplied.

```bash
ORIGINAL_PATH=${PATH-}
export PATH="/usr/sbin:/usr/bin:/sbin:/bin:/usr/syno/sbin:/usr/syno/bin:/usr/local/sbin:/usr/local/bin"
export LC_ALL=C
```

Record both paths. Do not rely on login profiles, aliases or PTY allocation. Do not edit global profiles. For privileged execution verify that executable paths and code are trusted and not writable by unprivileged users; use absolute paths where appropriate.

Discover tools at runtime. ip, netstat, systemctl, journalctl, rsync, curl, jq, awk, sed, grep, find, tar, gzip and xz were observed. ss, lsblk and Docker were absent in the initial inventory. Resolve Synology tools through the defined PATH; Git fallback is /var/packages/Git/target/bin/git.

## 5. Administration and security

Use a personal DSM administrator with TOTP; disable default admin and guest accounts when not needed. SSH uses separate passphrase-protected keys for administration and Git development; use a read-only deploy key if required. Verify host fingerprints, avoid agent forwarding, restrict SSH to management networks and do not assume DSM TOTP protects SSH. Use sudo explicitly, without blanket NOPASSWD. Design service identities only when needed. SSH with and without PTY worked on retest; the earlier discrepancy remains unexplained.

| Area | Policy |
|---|---|
| /etc, /etc.defaults | Read for diagnosis; supported changes only |
| /usr, /bin, /sbin, /usr/syno | Vendor runtime; no custom replacement files or links |
| /var/packages | DSM-managed package internals |
| /proc, /sys | Read-only diagnostics by default |
| /volume* | Defined shared folders; respect DSM ACLs and ownership |
| RAID, LVM, Btrfs | Read-only CLI; changes via Storage Manager |
| Services and network | Prefer supported DSM interfaces |

Avoid recursive chmod/chown on homes or DSM data, direct edits to passwd, sudoers, generated network files and internal databases. Updates may overwrite manual changes.

## 6. Storage and networking

Observed reference storage: four 4 TB HDDs, no physical SSD cache. md0 RAID1 hosts DSM/ext4; md1 RAID1 backs disk swap; md2 RAID5 backs LVM, device mapper and Btrfs data volume. Two zram devices supplement swap. Btrfs Data single and Metadata DUP are compatible with underlying RAID redundancy. cachedev_0 does not establish SSD caching. Do not change RAID/Btrfs profiles manually. Detect volumes dynamically; finish RAID synchronization before load or failure tests. RAID is not backup.

DSM uses policy routing and interface-specific tables. Capture ip addr show, ip rule show, ip route show table all, resolv.conf and ip neigh show. Begin installation with one management interface. Adding a second interface previously disrupted HTTPS; disconnecting it restored access, but asymmetric routing remains a hypothesis. Test multiple interfaces, VLANs, gateways and container networking separately. Do not edit routing based on unusual-looking entries alone. DHCP/DNS are external; decoupling them from the router is a separate project. Listening sockets do not establish reachability; validate IPv4, IPv6 and firewall boundaries separately.

## 7. Deployment and data organization

Use a dedicated DSM shared folder, for example /volume1/automation, with repositories/, config/, secrets/, logs/, state/ and tmp/. Version only source and generic templates. Validate permissions before production.

Use SSH streaming for one-off read-only diagnostics and fast iteration; Git deployment for persistent tools.

```bash
ssh -T NAS-ALIAS '/bin/bash -s -- --section system' \
    < scripts/audit/dsm-inventory.sh
```

In the lab, git pull --ff-only is acceptable. For releases record reviewed commit IDs or tags. Public repositories can be fetched over HTTPS; private repositories may use read-only deploy keys. Never automatically pull immediately before privileged execution. Protect privileged code, configuration and transitively loaded files from unprivileged modification; a tag alone is not a trust boundary.

## 8. Tool architecture

| Class | Responsibility | Changes configuration |
|---|---|---|
| Inventory | Discover actual state | No |
| Audit | Compare actual and desired state | No |
| Apply | Implement reviewed changes | Yes |
| Verify | Recheck outcomes | No |

Inventory is independent of desired state. Audit requires explicit desired state. Apply should support planning, preconditions, idempotence where possible and recovery. Verify closes the loop. Use stdout for reports, stderr for diagnostics, Markdown initially and JSON when required. No implicit sudo. Report UTC time, version, host and execution context. Distinguish OK, SKIPPED, UNAVAILABLE, DENIED and ERROR; classify denial only with reliable evidence. Exit 0 means collection success, not health; 1 incomplete collection; 2 invalid arguments. Extract shared libraries only when multiple tools need them.

## 9. Development and repository

Use Vim/VSCodium on Debian. English is the project documentation and code language. Develop, syntax-check, run ShellCheck and tests, stream to lab, review, commit, release, deploy and verify. CalVer YYYY.MM.n starts at 1 each month; use consistent versions and tags (v2026.11.1). The 0.1.0 prototype predates this rule.

Repository: README.md, CHANGELOG.md, .editorconfig, .gitignore, docs/architecture.md, docs/development-guidelines.md, docs/tools/, scripts/audit/, config/, tests/. Public source must not contain actual inventories, internal addresses, hostnames, accounts, serial numbers, notification recipients, secrets or site-specific security rules. Review staged changes; gitignore is not a security boundary.

## 10. Initial DSM baseline

1. Install DSM with one management interface; establish management connectivity.
2. Secure personal administrator and configure Synology account for required functions.
3. Configure notifications early and verify actual test-message receipt, before lengthy storage operations where possible.
4. Configure SSH and home service if needed; verify key access.
5. Configure storage through DSM, collect initial inventory and monitor RAID synchronization.
6. Install official Git package and only required tools.
7. Validate network services, access restrictions, backup and recovery.
8. Add containers, VMs and other packages only as needed.

Review cloud, discovery and support services and dependencies before disabling anything; avoid blind systemctl changes.

## 11. Validation status

| Item | Status |
|---|---|
| DS923+ reference | Observed |
| SSH keys with/without PTY | Operator confirmed |
| Initial streamed inventory | Tested; package listing failed |
| PATH follow-up tests | Operator confirmed successful |
| Git CLI | Observed |
| Inventory 2026.11.1 | Implemented; DSM retest pending |
| Extended mode / ShellCheck / release deployment | Pending validation |
| Notification receipt / RAID completion | Not independently established |
| Other models / containers / production hardening / recovery | Pending |

## 12. Evidence and maintenance

Based on manual lab observations, the 2026-11-30 16:03:49 UTC inventory (0.1.0), operator confirmations and project decisions. Keep raw evidence private. Maintain generic architecture here, coding rules in development-guidelines.md, usage in docs/tools and changes in CHANGELOG.md. Distinguish observations, decisions and pending tests.
