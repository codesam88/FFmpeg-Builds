#!/usr/bin/env bash
# Build a .deb package from an FFmpeg-Builds static tarball.
#
# Usage: util/make_deb.sh <tarball> <outdir> [date]
#   date defaults to YYYYMMDD (today).
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 ]]; then
    echo "Usage: $0 <tarball> <outdir> [date]" >&2
    exit 2
fi

tarball="$1"
outdir="$2"
datearg="${3:-}"
if [[ -z "$datearg" ]]; then
    datearg="$(date +%Y%m%d)"
fi

if [[ ! -f "$tarball" ]]; then
    echo "Tarball not found: $tarball" >&2
    exit 1
fi

base="$(basename "$tarball")"

# Derive upstream version number from ffmpeg-(nX.Y.Z) in basename.
if [[ ! "$base" =~ ffmpeg-(n[0-9]+\.[0-9]+\.[0-9]+) ]]; then
    echo "Could not derive ffmpeg-(nX.Y.Z) from basename: $base" >&2
    exit 1
fi
ver="${BASH_REMATCH[1]}"          # e.g. n9.0.2
upstream="${ver#n}"              # e.g. 9.0.2

# Derive arch from .amd64./.arm64. infix.
arch=""
if [[ "$base" =~ \.amd64\. ]]; then
    arch="amd64"
elif [[ "$base" =~ \.arm64\. ]]; then
    arch="arm64"
else
    echo "Unknown arch infix in basename (expected .amd64. or .arm64.): $base" >&2
    exit 1
fi

version="${upstream}-${datearg}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
extract="$work/extract"
stage="$work/stage"
mkdir -p "$extract" "$stage"

tar -xf "$tarball" -C "$extract"

# Determine single top-level directory.
topdir="$(tar -tf "$tarball" | sed -n '1s|/.*||p')"
if [[ -z "$topdir" ]]; then
    echo "Empty tarball: $tarball" >&2
    exit 1
fi
# Validate all entries share the same top-level dir.
bad="$(tar -tf "$tarball" | awk -F/ -v t="$topdir" '$1 != t {print}' | head -n1)"
if [[ -n "$bad" ]]; then
    echo "Tarball has multiple/unknown top-level entries (first bad: $bad)" >&2
    exit 1
fi
src="$extract/$topdir"
if [[ ! -d "$src" ]]; then
    echo "Extracted top dir missing: $src" >&2
    exit 1
fi

# Branch addin from top-dir suffix matching ^[0-9]+\.[0-9]+$ (names the
# package, so different majors install in parallel).
branch=""
suffix="${topdir##*-}"
if [[ "$suffix" =~ ^[0-9]+\.[0-9]+$ ]]; then
    branch="$suffix"
fi

if [[ -n "$branch" ]]; then
    pkg="ffmpeg${branch}-static"      # e.g. ffmpeg8.1-static
    optdir="opt/${pkg}"               # e.g. opt/ffmpeg8.1-static
else
    pkg="ffmpeg-static"
    optdir="opt/ffmpeg-static"
fi

# Validate expected layout.
for req in bin bin/ffmpeg bin/ffprobe bin/ffplay; do
    if [[ ! -e "$src/$req" ]]; then
        echo "Missing expected path in tarball: $req" >&2
        exit 1
    fi
done

# Install root inside the package: fixed /opt path per branch so different
# majors (and any distro ffmpeg) live side-by-side (no Conflicts/Replaces).
mkdir -p \
    "$stage/DEBIAN" \
    "$stage/$optdir/bin" \
    "$stage/$optdir/man" \
    "$stage/$optdir/presets" \
    "$stage/usr/share/doc/${pkg}"

# Binaries.
for b in ffmpeg ffprobe ffplay; do
    cp "$src/bin/$b" "$stage/$optdir/bin/$b"
    chmod 755 "$stage/$optdir/bin/$b"
done

# Man pages (kept inside /opt next to the binaries: the /usr/share/man
# filenames would collide between our own per-branch packages).
if [[ -d "$src/man" ]]; then
    cp -a "$src/man/." "$stage/$optdir/man/"
fi

# Documentation (per-package dir, so branches never clash).
if [[ -d "$src/doc" ]]; then
    cp -a "$src/doc/." "$stage/usr/share/doc/${pkg}/"
fi
if [[ -f "$src/LICENSE.txt" ]]; then
    cp "$src/LICENSE.txt" "$stage/usr/share/doc/${pkg}/LICENSE.txt"
fi

# Presets (kept next to the binaries; distro preset dir is left alone).
if [[ -d "$src/presets" ]]; then
    cp -a "$src/presets/." "$stage/$optdir/presets/"
fi

# DEBIAN/control (no Conflicts/Replaces: co-installable with distro
# ffmpeg and with our other per-branch static packages).
short_desc="Static FFmpeg ${branch:-master} build (tag ${ver})"
{
    echo "Package: ${pkg}"
    echo "Version: ${version}"
    echo "Architecture: ${arch}"
    echo "Maintainer: codesam88 <codesam88@users.noreply.github.com>"
    echo "Section: video"
    echo "Priority: optional"
    echo "Description: ${short_desc}"
    echo " Static build of FFmpeg (${ver}) for ${arch}."
    if [[ -n "$branch" ]]; then
        echo " FFmpeg branch ${branch}."
    fi
    echo " Installs under /${optdir}, alongside any distro ffmpeg and"
    echo " other ffmpegX.Y-static packages."
    echo " Invoke as /${optdir}/bin/ffmpeg (ffprobe, ffplay)."
} > "$stage/DEBIAN/control"
chmod 644 "$stage/DEBIAN/control"

mkdir -p "$outdir"
outdeb="$outdir/${pkg}_${version}_${arch}.deb"
dpkg-deb --root-owner-group --build "$stage" "$outdeb"

echo "Built: $outdeb"
