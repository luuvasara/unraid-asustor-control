#!/bin/bash
# fcp-source-test.sh - asustor-hwmon names what FanCtrl Plus reacted to (2026.12.12b). FanCtrl Plus 2 writes
# /var/tmp/fanctrlplus2/temp_<plugin>_<n> as "<temp> (<label>)"; before this the hwmon read only FanCtrl Plus 1's
# /var/tmp/fanctrlplus/ and every PWM event said "?°C unknown source". Labels from andrebrait/fanctrlplus 0cfa1a2
# (history_source_label in disk_group_control.sh, fanctrlplus2_refresh_single.sh). Example values only.
set -u
HERE=$(cd "$(dirname "$0")/.." && pwd)
SRC=$HERE/src/usr/local/bin/asustor-hwmon
W=$HERE/tests/.work/fcp; rm -rf "$W"; mkdir -p "$W"
fail=0; ok() { echo "ok   $*"; }; bad() { echo "FAIL $*"; fail=1; }
# the functions under test, taken from the script itself (it runs its loop when executed)
fn() { awk -v n="$1() {" 'index($0, n) == 1 {p = 1} p {print} p && /^}/ {exit}' "$SRC"; }
for f in read_fcp parse_fcp_line hottest_drive log_pwm_change; do
    body=$(fn "$f"); [ -n "$body" ] || { bad "function $f not found in asustor-hwmon"; continue; }; eval "$body"
done
R=$W/root; eval "$(grep -m1 '^FCP_GLOB=' "$SRC")"
attribute_change() { echo "who"; }; action_log() { LAST="$1"; }; STATE_DIR=$W; TS=0
DISKS="disk1=38;cache2=45"; NVME_STR="nvme0=41"; PKG_C=50; CORE_MAX_C=52; RPM=900; BUSY=3

parse() { parse_fcp_line "$1"; [ "$FCP_TEMP|$FCP_SRC" = "$2" ] && ok "parse '$1'" || bad "parse '$1': got '$FCP_TEMP|$FCP_SRC', expected '$2'"; }
parse "51 (CPU)" "51|CPU"
parse "44 (Aux)" "44|Aux"
parse "30 (Idle)" "30|Idle"
parse "45 (Disk)" "45|Disk"
parse "45 (Disk: Group 2)" "45|Disk: Group 2"
parse "47 (Disk: Bay 3, 4 [hot])" "47|Disk: Bay 3  4 [hot]"
parse "45 " "45|"
parse "51 CPU" "51|CPU"
parse "garbage" "|"

why() { parse_fcp_line "$1"; log_pwm_change 60 80; case "$LAST" in *"| $2 |"*) ok "event for '$1'";; *) bad "event for '$1': $LAST";; esac; }
why "51 (CPU)" "FanCtrl Plus: CPU 51°C (pkg 50°C, core max 52°C)"
why "45 (Disk)" "FanCtrl Plus: disk 45°C (hottest cache2=45)"
why "45 (Disk: Group 2)" "FanCtrl Plus: disk 45°C, Group 2 (hottest cache2=45)"
why "44 (Aux)" "FanCtrl Plus: auxiliary sensor 44°C"
why "30 (Idle)" "FanCtrl Plus: idle speed (30°C)"
why "45 " "FanCtrl Plus: 45°C unknown source"

# the file each version writes; with both present FanCtrl Plus 2 wins
mkdir -p "$R/var/tmp/fanctrlplus2" "$R/var/tmp/fanctrlplus"
echo "52 (Disk: Main pool)" > "$R/var/tmp/fanctrlplus2/temp_fanctrlplus2_1"
read_fcp; [ "$FCP_TEMP|$FCP_SRC" = "52|Disk: Main pool" ] && ok "reads FanCtrl Plus 2's state file" || bad "FanCtrl Plus 2 file: '$FCP_TEMP|$FCP_SRC'"
echo "40 (CPU)" > "$R/var/tmp/fanctrlplus/temp_fanctrlplus_1"
read_fcp; [ "$FCP_TEMP" = 52 ] && ok "FanCtrl Plus 2 before 1" || bad "both files: '$FCP_TEMP|$FCP_SRC'"
rm "$R/var/tmp/fanctrlplus2/temp_fanctrlplus2_1"
read_fcp; [ "$FCP_TEMP|$FCP_SRC" = "40|CPU" ] && ok "still reads FanCtrl Plus 1's state file" || bad "FanCtrl Plus 1 file: '$FCP_TEMP|$FCP_SRC'"
rm "$R/var/tmp/fanctrlplus/temp_fanctrlplus_1"
read_fcp; [ "$FCP_TEMP|$FCP_SRC" = "|" ] && ok "no state file: empty" || bad "no file: '$FCP_TEMP|$FCP_SRC'"
rm -rf "$W"
[ $fail = 0 ] && echo "fcp-source: ALL PASSED" || echo "fcp-source: FAILED"
exit $fail
