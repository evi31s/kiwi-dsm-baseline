#!/bin/bash
# Read-only DSM inventory. Bash 4.4 compatible.
set -u
ORIGINAL_PATH=${PATH-}
export PATH="/usr/sbin:/usr/bin:/sbin:/bin:/usr/syno/sbin:/usr/syno/bin:/usr/local/sbin:/usr/local/bin"
export LC_ALL=C
VERSION=2026.11.1
SECONDS=0
sections=(system hardware identity shell tools storage network services packages)
selected=all
extended=0
issues=0
declare -A counts=([OK]=0 [SKIPPED]=0 [UNAVAILABLE]=0 [DENIED]=0 [ERROR]=0)
status() {
    local state=$1 required=${2:-1}
    counts[$state]=$((counts[$state]+1))
    printf "\nStatus: %s\n" "$state"
    if [[ $state != OK && $state != SKIPPED ]] && (( required )); then issues=$((issues+1)); fi
}
usage() {
    printf '%s\n' 'Usage: dsm-inventory.sh [--section NAME] [--extended] [--format markdown]' '       dsm-inventory.sh --help | --version' "Sections: ${sections[*]}" 'Extended checks require execution as root; no automatic sudo.'
}
while (( $# )); do
    case "$1" in
        --help|-h) usage; exit 0 ;;
        --version) printf '%s\n' "$VERSION"; exit 0 ;;
        --extended) extended=1; shift ;;
        --section|--format)
            if (( $# < 2 )); then usage >&2; exit 2; fi
            if [[ $1 == --section ]]; then selected=$2; else
                [[ $2 == markdown ]] || { echo 'Unsupported format' >&2; exit 2; }
            fi
            shift 2 ;;
        *) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
    esac
done
valid=0
for section in all "${sections[@]}"; do [[ $selected == "$section" ]] && valid=1; done
(( valid )) || { echo 'Unknown section' >&2; exit 2; }
# Capture both streams as indented Markdown code blocks, preserving failures.
run() {
    local output rc=0
    printf '\n**Command:** '
    printf '`%s` ' "$@"
    printf '\n\n'
    if ! command -v "$1" >/dev/null 2>&1; then
        printf '    NOT AVAILABLE\n'; status UNAVAILABLE; return 0
    fi
    output=$("$@" 2>&1) || rc=$?
    printf '%s\n' "$output" | sed 's/^/    /'
    if (( rc )); then
        printf '\nExit status: %s\n' "$rc"
        status ERROR
    else
        status OK
    fi
}
read_file() {
    if [[ -r $1 ]]; then run cat "$1"; elif [[ -e $1 ]]; then printf '\nFile not readable: `%s`\n' "$1"; status DENIED; else printf '\nFile unavailable: `%s`\n' "$1"; status UNAVAILABLE; fi
}
privileged() {
    if (( ! extended )); then printf '\nSkipped (use --extended): `%s`\n' "$*"; status SKIPPED; return; fi
    if (( EUID != 0 )); then printf '\nSkipped (root required): `%s`\n' "$*"; status DENIED; return; fi
    run "$@"
}
section_system() {
    read_file /etc.defaults/VERSION
    if [[ -r /etc/VERSION ]]; then read_file /etc/VERSION; fi
    run uname -a
    run uptime
}
section_hardware() {
    run awk -F: '/^processor[[:space:]]*:/ {n++} /^model name[[:space:]]*:/ && !m++ {print $0} /^cpu cores[[:space:]]*:/ && !c++ {print $0} END {print "Logical CPUs: " n}' /proc/cpuinfo
    run free -m
    run grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree):' /proc/meminfo
}
section_identity() { run hostname; run id; printf '\nHome: `%s`\n' "${HOME:-unknown}"; }
section_shell() {
    printf '\nSHELL: `%s`\n\nOriginal PATH: `%s`\n\nEffective PATH: `%s`\n' "${SHELL:-unknown}" "$ORIGINAL_PATH" "$PATH"
    run ls -l /bin/sh
    run readlink -f /bin/sh
    run bash --version
    if [[ -r /etc/shells ]]; then
        printf '\nShell executables:\n\n'
        while IFS= read -r s; do
            [[ $s == /* ]] || continue
            if [[ -x $s ]]; then printf '    %s AVAILABLE\n' "$s"; else printf '    %s NOT AVAILABLE\n' "$s"; fi
        done < /etc/shells
    fi
}
section_tools() {
    local cmd path
    printf '\nExecutable discovery:\n\n'
    for cmd in bash sh python python3 git rsync curl wget jq awk sed grep find tar gzip xz ip ss netstat lsblk systemctl journalctl synopkg synoacltool docker; do
        path=$(command -v "$cmd" 2>/dev/null) || path='NOT AVAILABLE'
        printf '    %-18s %s\n' "$cmd" "$path"
    done
    for cmd in python python3 rsync curl jq systemctl; do
        if command -v "$cmd" >/dev/null 2>&1; then run "$cmd" --version; fi
    done
    if command -v git >/dev/null 2>&1; then run git --version
    elif [[ -x /var/packages/Git/target/bin/git ]]; then run /var/packages/Git/target/bin/git --version; fi
    if command -v ip >/dev/null 2>&1; then run ip -V; fi
    if command -v docker >/dev/null 2>&1; then run docker --version; fi
}
section_storage() {
    read_file /proc/mdstat
    run df -h
    run mount
    read_file /proc/swaps
    if command -v lsblk >/dev/null 2>&1; then run lsblk; fi
    privileged pvs
    privileged vgs
    privileged lvs
    local volume
    for volume in /volume[0-9]*; do
        [[ $volume =~ ^/volume[0-9]+$ && -d $volume ]] || continue
        privileged btrfs filesystem show "$volume"
        privileged btrfs filesystem usage "$volume"
    done
}
section_network() { run ip addr show; run ip rule show; run ip route show table all; read_file /etc/resolv.conf; run ip neigh show; }
section_services() {
    if (( extended && EUID == 0 )); then run netstat -lntup; else run netstat -lntu; fi
    if (( extended && EUID != 0 )); then printf '\nProcess attribution skipped: root required.\n'; status DENIED; fi
}
section_packages() { run synopkg list; }
host=$(hostname 2>/dev/null) || host=unknown
dsm=$(awk -F'"' '/^productversion=/{print $2; exit}' /etc.defaults/VERSION 2>/dev/null) || dsm=unknown
printf '# DSM System Inventory\n\n- Host: %s\n- DSM: %s\n- Tool version: %s\n- UTC: %s\n- Extended: %s\n- Effective UID: %s\n- Classification: internal / sensitive\n' "$host" "${dsm:-unknown}" "$VERSION" "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$extended" "$EUID"
if [[ ! -r /etc.defaults/VERSION ]]; then printf '\nWarning: DSM marker not found; results may not represent DSM.\n'; fi
for section in "${sections[@]}"; do
    if [[ $selected == all || $selected == "$section" ]]; then
        printf '\n## %s\n' "$section"
        "section_$section"
    fi
done
printf '\n## Collection summary\n\n- Failed or unavailable requested checks: %s\n' "$issues"
for state in OK SKIPPED UNAVAILABLE DENIED ERROR; do
    printf -- '- %s: %s\n' "$state" "${counts[$state]}"
done
printf -- '- Duration: %s seconds\n' "$SECONDS"
if (( issues )); then printf 'Inventory completed with %s issue(s).\n' "$issues" >&2; exit 1; fi
exit 0
