#!/usr/bin/env bash
# Reclaim downloaded providers and modules; terraform init restores them.
set -euo pipefail
root=.
dry_run=false
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=true ;;
    -*) echo "Unknown option: $arg" >&2; exit 2 ;;
    *) root=$arg ;;
  esac
done
root=$(cd -- "$root" && pwd -P)
while IFS= read -r -d '' directory; do
  for target in "$directory/providers" "$directory/modules"; do
    [[ -d "$target" && ! -L "$target" ]] || continue
    if "$dry_run"; then
      printf 'Would remove %s\n' "$target"
    else
      rm -rf -- "$target"
    fi
  done
done < <(find "$root" -type d -name .git -prune -o -type d -name .terraform -prune -print0)
