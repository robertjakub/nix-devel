#!/usr/bin/env bash
# Bump the pinned traefik-proxy-admin version and repair its hashes:
#
#   1. rewrite `version` in nix/pkgs/traefik-proxy-admin/package.nix
#   2. run `nix build .#traefik-proxy-admin`, take the `got: sha256-...` from
#      each hash-mismatch failure, and write it into the matching hash slot
#   3. finish with `nix flake check`
#
# Hash slots, in file order:
#   1 = source (fetchFromGitHub), 2 = pnpmDeps (fetchPnpmDeps)
#
# A build failure that is NOT a hash mismatch is reported verbatim.
#
# Usage (from the repository root):
#   nix run .#traefik-proxy-admin-update -- [--check]
#       report current vs newest upstream tag and change nothing.
#   nix run .#traefik-proxy-admin-update -- [--no-check]
#       bump to the newest stable tag in the current major series, then fix
#       hashes.
#   nix run .#traefik-proxy-admin-update -- [--no-check] VERSION
#       bump to an explicit version.
#
# Environment: OWNER (default I-am-PUID-0) — overridable for testing.

set -euo pipefail

OWNER=${OWNER:-I-am-PUID-0}
REPO=traefik-proxy-admin
FILE=nix/pkgs/traefik-proxy-admin/package.nix

die() { echo "traefik-proxy-admin-update: $*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage:
  nix run .#traefik-proxy-admin-update -- [--check]
  nix run .#traefik-proxy-admin-update -- [--no-check]
  nix run .#traefik-proxy-admin-update -- [--no-check] VERSION

Run from the repository root.
EOF
}

current_version() {
  awk '/version = "/ { sub(/^.*version = "/, ""); sub(/".*/, ""); print; exit }' "$FILE"
}

list_versions() { # all stable upstream versions, one per line
  curl -fsSL --max-time 30 \
    -H 'Accept: application/vnd.github+json' \
    "https://api.github.com/repos/$OWNER/$REPO/tags?per_page=100" \
    | sed -n 's/.*"name": *"v\([^"]*\)".*/\1/p' \
    | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' || true
}

# Reads a version list on stdin; prints the newest entry in the major series
# of $1, falling back to the global newest, so a major jump is an explicit
# decision (`traefik-proxy-admin-update VERSION`).
latest_from_list() { # current-version
  local major in_series
  major=${1%%.*}
  in_series=$(grep "^$major\." || true)
  if [ -n "$in_series" ]; then
    printf '%s\n' "$in_series"
  else
    cat
  fi | sort -V | tail -n 1
}

rewrite_file() { # file awk-program...
  local file=$1
  shift
  local tmp
  tmp=$(mktemp "$(dirname "$file")/.update-sh.XXXXXX") || die "mktemp failed"
  awk "$@" "$file" >"$tmp" || { rm -f "$tmp"; die "rewriting $file failed"; }
  mv "$tmp" "$file"
}

bump_version() { # version
  rewrite_file "$FILE" \
    -v new="$1" '
    !done && /version = "/ { sub(/"[^"]*"/, "\"" new "\""); done = 1 }
    { print }'
}

# Replaces the Nth `hash = "sha256-..."` line (occurrence 1 = src, 2 = pnpmDeps).
set_hash() { # occurrence new-hash
  rewrite_file "$FILE" \
    -v occ="$1" -v new="$2" '
    /[Hh]ash[ ]*=[ ]*"sha256-/ {
      n++
      if (n == occ) sub(/sha256-[A-Za-z0-9+\/=]+/, new)
    }
    { print }'
}

fix_hashes() {
  local out got drv occ attempt=1
  while :; do
    echo ">> nix build .#traefik-proxy-admin (attempt $attempt)"
    if out=$(nix build ".#traefik-proxy-admin" 2>&1); then
      echo ">> traefik-proxy-admin builds OK"
      return 0
    fi
    got=$(printf '%s\n' "$out" | grep 'got:' | grep -oE 'sha256-[A-Za-z0-9+/=]+' | head -n 1 || true)
    drv=$(printf '%s\n' "$out" \
      | grep 'hash mismatch in fixed-output derivation' \
      | grep -oE "'[^']+'" | head -n 1 | tr -d "'" || true)
    if [ -z "$got" ] || [ -z "$drv" ]; then
      echo "!! traefik-proxy-admin failed without a hash mismatch — tail of the build output:" >&2
      printf '%s\n' "$out" | tail -n 40 >&2
      return 1
    fi
    case $drv in
      *pnpm-deps*) occ=2 ;;
      *) occ=1 ;;
    esac
    echo ">> traefik-proxy-admin: writing $got into hash #$occ of $FILE ($(basename "$drv"))"
    set_hash "$occ" "$got"
    attempt=$((attempt + 1))
    [ "$attempt" -le 6 ] || die "traefik-proxy-admin still hash-mismatches after 6 attempts"
  done
}

main() {
  local check_only=0 no_check=0 ver cur latest vs newest
  local posargs=()

  [ -f flake.nix ] && [ -d nix/pkgs ] \
    || die "run from the nix-devel repository root (flake.nix not found here)"

  while [ $# -gt 0 ]; do
    case $1 in
      --check) check_only=1 ;;
      --no-check) no_check=1 ;;
      -h | --help) usage; exit 0 ;;
      -*) usage >&2; die "unknown option: $1" ;;
      *) posargs+=("$1") ;;
    esac
    shift
  done

  cur=$(current_version)
  [ -n "$cur" ] || die "cannot read current version from $FILE"

  if [ "$check_only" -eq 1 ]; then
    vs=$(list_versions) || die "cannot list upstream tags for $REPO"
    [ -n "$vs" ] || die "no stable upstream tags found for $REPO"
    newest=$(printf '%s\n' "$vs" | sort -V | tail -n 1)
    latest=$(printf '%s\n' "$vs" | latest_from_list "$cur")
    if [ "$cur" = "$latest" ]; then
      printf '%-24s %-10s up to date\n' "$REPO" "$cur"
    else
      printf '%-24s %-10s -> %s\n' "$REPO" "$cur" "$latest"
    fi
    if [ "$newest" != "$latest" ]; then
      printf '%-24s %-10s (newest anywhere: %s — major jump, bump explicitly)\n' \
        "$REPO" "" "$newest"
    fi
    exit 0
  fi

  if [ ${#posargs[@]} -gt 1 ]; then
    die "expected at most one VERSION argument"
  elif [ ${#posargs[@]} -eq 1 ]; then
    ver=${posargs[0]}
  else
    vs=$(list_versions) || die "cannot list upstream tags for $REPO"
    ver=$(printf '%s\n' "$vs" | latest_from_list "$cur")
    [ -n "$ver" ] || die "no stable upstream tags found for $REPO"
  fi
  case $ver in *[!0-9A-Za-z.-]*) die "suspicious version '$ver'" ;; esac

  if [ "$ver" = "$cur" ]; then
    echo "== $REPO already at $ver, verifying"
  else
    echo "== $REPO: $cur -> $ver"
    bump_version "$ver"
  fi
  fix_hashes

  if [ "$no_check" -eq 1 ]; then
    echo "== done (nix flake check skipped)"
  else
    echo "== nix flake check"
    nix flake check
    echo "== all good"
  fi
}

main "$@"
