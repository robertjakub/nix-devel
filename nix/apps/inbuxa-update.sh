#!/usr/bin/env bash
# Bump the pinned inbuxa versions and repair their hashes:
#
#   1. rewrite `version` in nix/pkgs/inbuxa-<pkg>/package.nix
#   2. run `nix build .#inbuxa-<pkg>`, harvest the `got: sha256-...` from
#      each hash-mismatch failure, and write it into the file (src hash,
#      then the npm deps hash for admin/webmail) until it builds
#   3. finish with `nix flake check`
#
# A build failure that is NOT a hash mismatch is reported verbatim. It is
# almost always a stale patch: re-diff nix/pkgs/inbuxa-<pkg>/*-nix-fixes.patch
# against the new upstream tag by hand.
#
# Usage (from the repository root):
#   nix run .#inbuxa-update -- [--check] [PKG...]
#       report current vs newest upstream tag for each package (default:
#       all four) and change nothing.
#   nix run .#inbuxa-update -- [--no-check] [PKG...]
#       bump the listed packages (default: all four) to the newest tag in
#       their current version series (27.*), then fix hashes.
#   nix run .#inbuxa-update -- [--no-check] PKG VERSION [PKG VERSION ...]
#       bump explicit packages to explicit versions (use this to change
#       version series, e.g. server 28.0.0).
#
# PKG is one of: server admin webmail cli.
#
# Environment: GITEA (default https://git.coffeylabs.org), OWNER (default
# inbuxa) — overridable for testing.

set -euo pipefail

GITEA=${GITEA:-https://git.coffeylabs.org}
OWNER=${OWNER:-inbuxa}
PKGS="server admin webmail cli"

die() { echo "inbuxa-update: $*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage:
  nix run .#inbuxa-update -- [--check] [PKG...]
  nix run .#inbuxa-update -- [--no-check] [PKG...]
  nix run .#inbuxa-update -- [--no-check] PKG VERSION [PKG VERSION ...]

PKG is one of: server admin webmail cli. Run from the repository root.
EOF
}

is_pkg() {
  case $1 in
    server | admin | webmail | cli) return 0 ;;
    *) return 1 ;;
  esac
}

pkg_file() {
  case $1 in
    server | admin | webmail | cli) echo "nix/pkgs/inbuxa-$1/package.nix" ;;
  esac
}

# Tag prefix upstream uses per package (webmail: inbuxa-v<version>, rest: v<version>).
pkg_tag_prefix() {
  case $1 in
    webmail) echo inbuxa-v ;;
    *) echo v ;;
  esac
}

current_version() { # pkg -> version pinned in its package file
  awk '/version = "/ { sub(/^.*version = "/, ""); sub(/".*/, ""); print; exit }' \
    "$(pkg_file "$1")"
}

list_versions() { # pkg -> all upstream versions, one per line
  local prefix
  prefix=$(pkg_tag_prefix "$1")
  curl -fsSL --max-time 30 \
    "$GITEA/api/v1/repos/$OWNER/inbuxa-$1/tags?limit=50" \
    | grep -o "\"name\":\"${prefix}[^\"]*\"" | cut -d'"' -f4 | sed "s/^${prefix}//"
}

# Reads a version list on stdin; prints the newest entry from the series of
# $1 (its leading version segment, e.g. 27), falling back to the global
# newest — so the historical calver tag (2026.10.26) never shadows the
# current series, and a series jump is an explicit-decision bump.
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

bump_version() { # pkg version
  local pkg=$1 ver=$2 file
  file=$(pkg_file "$pkg")
  rewrite_file "$file" \
    -v new="$ver" '
    !done && /version = "/ { sub(/"[^"]*"/, "\"" new "\""); done = 1 }
    { print }'
}

# Replaces the Nth `hash = "sha256-..."` line in the file (occurrence 1 is
# the src hash, 2 the npm deps hash, the second hash-carrying line).
set_hash() { # file occurrence new-hash
  rewrite_file "$1" \
    -v occ="$2" -v new="$3" '
    /[Hh]ash[ ]*=[ ]*"sha256-/ {
      n++
      if (n == occ) sub(/sha256-[A-Za-z0-9+\/=]+/, new)
    }
    { print }'
}

fix_hashes() { # pkg
  local pkg=$1 file out got drv occ attempt=1
  file=$(pkg_file "$pkg")
  while :; do
    echo ">> nix build .#inbuxa-$pkg (attempt $attempt)"
    if out=$(nix build ".#inbuxa-$pkg" 2>&1); then
      echo ">> inbuxa-$pkg builds OK"
      return 0
    fi
    got=$(printf '%s\n' "$out" | grep 'got:' | grep -oE 'sha256-[A-Za-z0-9+/=]+' | head -n 1 || true)
    drv=$(printf '%s\n' "$out" \
      | grep 'hash mismatch in fixed-output derivation' \
      | grep -oE "'[^']+'" | head -n 1 | tr -d "'" || true)
    if [ -z "$got" ] || [ -z "$drv" ]; then
      echo "!! inbuxa-$pkg failed without a hash mismatch — tail of the build output:" >&2
      printf '%s\n' "$out" | tail -n 40 >&2
      echo "!! If nix/pkgs/inbuxa-$pkg/*-nix-fixes.patch no longer applies, re-diff it against the new tag." >&2
      return 1
    fi
    # The failing drv decides which hash to write — the build-plan prelude
    # lists downstream drvs (like -npm-deps) that never ran, so it must not
    # be trusted.
    case $drv in
      *npm-deps*) occ=2 ;;
      *) occ=1 ;;
    esac
    echo ">> inbuxa-$pkg: writing $got into hash #$occ of $file"
    set_hash "$file" "$occ" "$got"
    attempt=$((attempt + 1))
    [ "$attempt" -le 4 ] || die "inbuxa-$pkg still hash-mismatches after 4 attempts"
  done
}

bump_one() { # pkg version
  local pkg=$1 ver=$2 cur
  cur=$(current_version "$pkg")
  if [ "$cur" = "$ver" ]; then
    # Already bumped — but an earlier interrupted run can have left stale
    # hashes behind, so verify with a build (free when the store is warm).
    echo "== inbuxa-$pkg already at $ver, verifying"
  else
    echo "== inbuxa-$pkg: $cur -> $ver"
    bump_version "$pkg" "$ver"
  fi
  fix_hashes "$pkg"
}

main() {
  local check_only=0 no_check=0 use_pairs=0
  local posargs=() pairs=() targets=$PKGS

  [ -f flake.nix ] && [ -d nix/pkgs ] \
    || die "run from the nix-devel repository root (flake.nix not found here)"

  while [ $# -gt 0 ]; do
    case $1 in
      --check) check_only=1 ;;
      --no-check) no_check=1 ;;
      -h | --help) usage; exit 0 ;;
      --) shift; while [ $# -gt 0 ]; do posargs+=("$1"); shift; done; break ;;
      -*) usage >&2; die "unknown option: $1" ;;
      *) posargs+=("$1") ;;
    esac
    shift
  done

  local i=0 pkg ver
  if [ "$check_only" -eq 1 ]; then
    targets=${posargs[*]:-$PKGS}
    for pkg in $targets; do
      is_pkg "$pkg" || die "unknown package '$pkg' (want: $PKGS)"
      ver=$(current_version "$pkg")
      local vs newest latest
      vs=$(list_versions "$pkg") || die "cannot list upstream tags for inbuxa-$pkg"
      [ -n "$vs" ] || die "no upstream tags found for inbuxa-$pkg"
      newest=$(printf '%s\n' "$vs" | sort -V | tail -n 1)
      latest=$(printf '%s\n' "$vs" | latest_from_list "$ver")
      if [ "$ver" = "$latest" ]; then
        printf '%-16s %-14s up to date\n' "inbuxa-$pkg" "$ver"
      else
        printf '%-16s %-14s -> %s\n' "inbuxa-$pkg" "$ver" "$latest"
      fi
      if [ "$newest" != "$latest" ]; then
        printf '%-16s %-14s (newest anywhere: %s — series jump, bump explicitly)\n' \
          "inbuxa-$pkg" "" "$newest"
      fi
    done
    exit 0
  fi

  if [ ${#posargs[@]} -gt 0 ]; then
    # Explicit pairs, or bare package names meaning "latest in current series".
    case $((${#posargs[@]} % 2)) in
      0) use_pairs=1 ;;
      *)
        for pkg in "${posargs[@]}"; do
          is_pkg "$pkg" || die "unknown package '$pkg' (want: $PKGS)"
        done
        targets=${posargs[*]}
        ;;
    esac
  fi

  if [ "$use_pairs" -eq 1 ]; then
    pairs=("${posargs[@]}")
  else
    for pkg in $targets; do
      ver=$(current_version "$pkg")
      ver=$(list_versions "$pkg" | latest_from_list "$ver") \
        || die "cannot list upstream tags for inbuxa-$pkg"
      pairs+=("$pkg" "$ver")
    done
  fi

  i=0
  while [ "$i" -lt "${#pairs[@]}" ]; do
    pkg=${pairs[$i]} ver=${pairs[$((i + 1))]}
    is_pkg "$pkg" || die "unknown package '$pkg' (want: $PKGS)"
    case $ver in *[!0-9A-Za-z.-]*) die "suspicious version '$ver'" ;; esac
    bump_one "$pkg" "$ver"
    i=$((i + 2))
  done

  if [ "$no_check" -eq 1 ]; then
    echo "== done (nix flake check skipped)"
  else
    echo "== nix flake check"
    nix flake check
    echo "== all good"
  fi
}

main "$@"
