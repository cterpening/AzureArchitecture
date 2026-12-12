#!/bin/sh
set -eu
install -m 0400 -o munge -g munge /keys/munge.key /etc/munge/munge.key
runuser -u munge -- /usr/sbin/munged --key-file=/etc/munge/munge.key
case "$1" in
  controller) exec /usr/sbin/slurmctld -D -vv ;;
  worker) exec /usr/sbin/slurmd -D -vv ;;
esac
exit 2
