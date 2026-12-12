#!/bin/sh
# Example workload receiving a CSV of nonnegative item quantities and integer unit prices.
set -eu
LC_ALL=C awk -F, '
    NF != 3 || $1 !~ /^[A-Z0-9]+$/ || $2 !~ /^[0-9]+$/ || $3 !~ /^[0-9]+$/ || seen[$1]++ { bad=1; exit }
    { cost += $2 * $3; count++ }
    END { if (bad || !count) exit 1; printf "items=%d total_minor_units=%.0f\n", count, cost }
' "$1"
