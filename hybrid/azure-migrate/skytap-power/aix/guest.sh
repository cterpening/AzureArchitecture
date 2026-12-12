#!/bin/sh
# Run from a quiesced pilot AIX LPAR with the selected workload installed in rootvg.
set -eu
umask 077
export LC_ALL=C
usage() { echo "guest.sh inventory|capture|verify EVIDENCE-DIR APP-CLI DATA-FILE [NEW-MKSYSB]" >&2; exit 2; }
[ "$#" -ge 4 ] && [ "$(uname -s)" = AIX ] || usage
mode=$1 evidence=$2 app=$3 data=$4
case "$app:$data" in /*:/*) ;; *) usage ;; esac
[ -x "$app" ] && [ -f "$data" ] || usage
[ ! -e "$evidence" ] || { echo "Use a new evidence directory." >&2; exit 2; }
case "$mode:$#" in inventory:4|verify:4|capture:5) ;; *) usage ;; esac
mkdir "$evidence"
oslevel -s > "$evidence/oslevel.txt"
lparstat -i > "$evidence/partition.txt"
lspv > "$evidence/physical-volumes.txt"
lsvg > "$evidence/volume-groups.txt"
lsfs -c > "$evidence/filesystems.txt"
while read -r vg; do
    lsvg -p "$vg" > "$evidence/$vg-disks.txt"
    lsvg -l "$vg" > "$evidence/$vg-lvs.txt"
done < "$evidence/volume-groups.txt"
for f in "$app" "$data"; do
    dev=$(df -P "$f" | awk 'END {print $1}')
    case "$dev" in /dev/*) ;; *) echo "$f uses external storage; include it in a separate restore plan." >&2; exit 1;; esac
    vg=$(lslv "${dev#/dev/}" | awk '/VOLUME GROUP:/ {for(i=1;i<NF;i++) if ($i=="GROUP:") print $(i+1)}')
    [ "$vg" = rootvg ] || { echo "$f is outside rootvg; a mksysb alone will not restore it." >&2; exit 1; }
done
openssl dgst -sha256 < "$app" > "$evidence/program.sha256"
openssl dgst -sha256 < "$data" > "$evidence/data.sha256"
"$app" "$data" > "$evidence/application.txt"
[ -s "$evidence/application.txt" ] || { echo 'The smoke application must produce a deterministic result.' >&2; exit 1; }
if [ "$mode" = capture ]; then
    image=$5
    [ ! -e "$image" ] || { echo "Choose a fresh mksysb name." >&2; exit 1; }
    dir=$(dirname "$image")
    df -P "$dir" | awk 'END {if ($1 !~ /:/) exit 1}' || { echo 'Choose an external NFS backup mount.' >&2; exit 1; }
    mksysb -i "$image"
    [ -s "$image" ] || exit 1
    openssl dgst -sha256 < "$image" > "$evidence/image.sha256"
fi
