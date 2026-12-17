#!/usr/bin/env bash
# Bump the pinned checkmate and checkmate-capture versions and repair their
# hashes:
#
#   1. rewrite `version` in the package files (server: backend and frontend)
#   2. run `nix build .#<attr>`, take the `got: sha256-...` from each
#      hash-mismatch failure, and write it into the matching hash slot
#   3. finish with `nix flake check`
#
# Hash slots, in file order:
#   server:  backend and frontend: 1 = source (both files), 2 = npmDepsHash
#   capture: 1 = source, 2 = vendorHash
#
# The client package-lock.json in nix/pkgs/checkmate-frontend is a repaired copy
# (upstream's lockfile lacks resolved/integrity fields). A bump does not
# regenerate it: if upstream's client lockfile changed, repair it by hand.
#
# A build failure that is NOT a hash mismatch is reported verbatim.
#
# Usage (from the repository root):
#   nix run .#checkmate-update -- [--check] [PKG...]
#       report current vs newest upstream tag for each package (default:
#       both) and change nothing.
#   nix run .#checkmate-update -- [--no-check] [PKG...]
#       bump the listed packages (default: both) to the newest stable tag in
#       their current major series, then fix hashes.
#   nix run .#checkmate-update -- [--no-check] PKG VERSION [PKG VERSION ...]
#       bump explicit packages to explicit versions.
#
# PKG is one of: server capture.
#
# Environment: OWNER (default bluewave-labs) — overridable for testing.

set -euo pipefail

OWNER=${OWNER:-bluewave-labs}
PKGS="server capture"

die() { echo "checkmate-update: $*" >&2; exit 1; }

usage() {
  cat <<'EOF'
Usage:
  nix run .#checkmate-update -- [--check] [PKG...]
  nix run .#checkmate-update -- [--no-check] [PKG...]
  nix run .#checkmate-update -- [--no-check] PKG VERSION [PKG VERSION ...]

PKG is one of: server capture. Run from the repository root.
EOF
}

is_pkg() {
  case $1 in
    server | capture) return 0 ;;
    *) return 1 ;;
  esac
}

# Files holding the version pin (one line each).
pkg_files() {
  case $1 in
    server)
      echo nix/pkgs/checkmate-backend/package.nix
      echo nix/pkgs/checkmate-frontend/package.nix
      ;;
    capture) echo nix/pkgs/checkmate-capture/package.nix ;;
  esac
}

# Flake attributes built for each package.
pkg_attrs() {
  case $1 in
    server) echo "checkmate-backend checkmate-frontend" ;;
    capture) echo "checkmate-capture" ;;
  esac
}

# GitHub repository per package.
pkg_repo() {
  case $1 in
    server) echo Checkmate ;;
    capture) echo capture ;;
  esac
}

current_version() { # pkg -> version pinned in its package files (first file)
  awk '/version = "/ { sub(/^.*version = "/, ""); sub(/".*/, ""); print; exit }' \
    "$(pkg_files "$1" | head -n 1)"
}

list_versions() { # pkg -> all stable upstream versions, one per line
  curl -fsSL --max-time 30 \
    -H 'Accept: application/vnd.github+json' \
    "https://api.github.com/repos/$OWNER/$(pkg_repo "$1")/tags?per_page=100" \
    | sed -n 's/.*"name": *"v\([^"]*\)".*/\1/p' \
    | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' || true
}

# Reads a version list on stdin; prints the newest entry in the major series
# of $1, falling back to the global newest, so a major jump is an explicit
# decision (`checkmate-update PKG VERSION`).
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
  while read -r file; do
    rewrite_file "$file" \
      -v new="$ver" '
      !done && /version = "/ { sub(/"[^"]*"/, "\"" new "\""); done = 1 }
      { print }'
  done < <(pkg_files "$pkg")
}

# Replaces the Nth `hash = "sha256-..."` / `*Hash = "sha256-..."` line.
set_hash() { # file occurrence new-hash
  rewrite_file "$1" \
    -v occ="$2" -v new="$3" '
    /[Hh]ash[ ]*=[ ]*"sha256-/ {
      n++
      if (n == occ) sub(/sha256-[A-Za-z0-9+\/=]+/, new)
    }
    { print }'
}

# Maps a failing fixed-output derivation to one or more "file occurrence"
# lines. The upstream source hash is shared by backend and frontend, so a
# source mismatch is written into both files.
hash_targets() { # pkg drv-path
  local pkg=$1 drv=$2
  case $pkg in
    server)
      case $drv in
        *checkmate-backend*npm-deps*) echo "nix/pkgs/checkmate-backend/package.nix 2" ;;
        *checkmate-frontend*npm-deps*) echo "nix/pkgs/checkmate-frontend/package.nix 2" ;;
        *) pkg_files server | while read -r f; do echo "$f 1"; done ;;
      esac
      ;;
    capture)
      case $drv in
        *go-modules*) echo "$(pkg_files capture) 2" ;;
        *) echo "$(pkg_files capture) 1" ;;
      esac
      ;;
  esac
}

fix_attr() { # pkg attr
  local pkg=$1 attr=$2 out got drv file occ attempt=1
  while :; do
    echo ">> nix build .#$attr (attempt $attempt)"
    if out=$(nix build ".#$attr" 2>&1); then
      echo ">> $attr builds OK"
      return 0
    fi
    got=$(printf '%s\n' "$out" | grep 'got:' | grep -oE 'sha256-[A-Za-z0-9+/=]+' | head -n 1 || true)
    drv=$(printf '%s\n' "$out" \
      | grep 'hash mismatch in fixed-output derivation' \
      | grep -oE "'[^']+'" | head -n 1 | tr -d "'" || true)
    if [ -z "$got" ] || [ -z "$drv" ]; then
      echo "!! $attr failed without a hash mismatch — tail of the build output:" >&2
      printf '%s\n' "$out" | tail -n 40 >&2
      return 1
    fi
    while read -r file occ; do
      echo ">> $attr: writing $got into hash #$occ of $file ($(basename "$drv"))"
      set_hash "$file" "$occ" "$got"
    done < <(hash_targets "$pkg" "$drv")
    attempt=$((attempt + 1))
    [ "$attempt" -le 6 ] || die "$attr still hash-mismatches after 6 attempts"
  done
}

fix_hashes() { # pkg
  local pkg=$1 attr
  for attr in $(pkg_attrs "$pkg"); do
    fix_attr "$pkg" "$attr"
  done
}

bump_one() { # pkg version
  local pkg=$1 ver=$2 cur
  cur=$(current_version "$pkg")
  if [ "$cur" = "$ver" ]; then
    echo "== checkmate-$pkg already at $ver, verifying"
  else
    echo "== checkmate-$pkg: $cur -> $ver"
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
      vs=$(list_versions "$pkg") || die "cannot list upstream tags for checkmate-$pkg"
      [ -n "$vs" ] || die "no stable upstream tags found for checkmate-$pkg"
      newest=$(printf '%s\n' "$vs" | sort -V | tail -n 1)
      latest=$(printf '%s\n' "$vs" | latest_from_list "$ver")
      if [ "$ver" = "$latest" ]; then
        printf '%-18s %-14s up to date\n' "checkmate-$pkg" "$ver"
      else
        printf '%-18s %-14s -> %s\n' "checkmate-$pkg" "$ver" "$latest"
      fi
      if [ "$newest" != "$latest" ]; then
        printf '%-18s %-14s (newest anywhere: %s — major jump, bump explicitly)\n' \
          "checkmate-$pkg" "" "$newest"
      fi
    done
    exit 0
  fi

  if [ ${#posargs[@]} -gt 0 ]; then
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
        || die "cannot list upstream tags for checkmate-$pkg"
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
