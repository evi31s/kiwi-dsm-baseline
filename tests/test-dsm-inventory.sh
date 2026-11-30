#!/bin/bash
set -eu
script=$(cd "$(dirname "$0")/../scripts/audit" && pwd)/dsm-inventory.sh
bash -n "$script"
[[ $(bash "$script" --version) == 2026.11.1 ]]
bash "$script" --help | grep -q 'Sections:'
for arg in --invalid --section --format; do
    rc=0; bash "$script" "$arg" >/dev/null 2>&1 || rc=$?
    [[ $rc == 2 ]]
done
rc=0; bash "$script" --section bogus >/dev/null 2>&1 || rc=$?
[[ $rc == 2 ]]
rc=0; bash "$script" --format json >/dev/null 2>&1 || rc=$?
[[ $rc == 2 ]]
output=$(bash "$script" --section identity)
[[ $output == *'## identity'* && $output != *'## storage'* ]]
[[ $output == *'Failed or unavailable requested checks: 0'* ]]
output=$(PATH=/bin bash "$script" --section shell)
[[ $output == *'Original PATH: `/bin`'* ]]
[[ $output == *'/usr/syno/bin'* ]]
[[ $output == *'Status: OK'* ]]
[[ $output == *'Duration:'* ]]
printf '%s\n' 'Smoke tests passed.' 
