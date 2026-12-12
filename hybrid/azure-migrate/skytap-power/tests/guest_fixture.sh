#!/bin/sh
set -eu
# Make only the AIX native tools into deterministic fixture commands.
cd "$LAB_ROOT"
work=$(pwd)
src=$(cd "$SRC_ROOT" && pwd)
mkdir -p "$work/bin"
for name in uname oslevel lparstat lspv lsvg lsfs df lslv mksysb; do
    cat > "$work/bin/$name" <<'SH'
#!/bin/sh
case "${0##*/}" in
    uname) echo AIX;;
    oslevel) echo 7300-02-03-0000;;
    lparstat) echo "Partition Name : pilot-lpar";;
    lspv) echo "hdisk0 0123456789 rootvg active";;
    lsvg) case "${1:-}" in -p) echo hdisk0;; -l) echo hd4;; *) echo rootvg;; esac;;
    lsfs) echo '/dev/hd4:/:jfs2';;
    df) case "$2" in */staging) echo 'nas:/test 1000 0 1000 0% /staging';; *) echo '/dev/hd4 1000 0 1000 0% /';; esac;;
    lslv) echo "LOGICAL VOLUME: hd4 VOLUME GROUP: ${TEST_VG:-rootvg}";;
    mksysb) [ "$1" = '-i' ] && echo 'Synthetic backup bytes' > "$2";;
esac
SH
    chmod +x "$work/bin/$name"
done
PATH="$work/bin:$PATH"
export PATH
mkdir "$work/staging"
cp "$src/aix/pilot-smoke.sh" "$work/app"
chmod +x "$work/app"
sh "$src/aix/guest.sh" capture "$work/source" "$work/app" "$src/aix/sample.csv" "$work/staging/image"
test -s "$work/source/image.sha256"
sh "$src/aix/guest.sh" verify "$work/restored" "$work/app" "$src/aix/sample.csv"
if TEST_VG=datavg sh "$src/aix/guest.sh" capture "$work/bad" "$work/app" "$src/aix/sample.csv" "$work/staging/wrong"; then exit 1; fi
test ! -e "$work/staging/wrong"
