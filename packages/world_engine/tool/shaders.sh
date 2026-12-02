#!/bin/sh
# Rebuilds assets/gpu/world.shaderbundle (Flutter GPU shaders of the 3D views, specs/camera.md v2)
# with the impellerc of the installed Flutter SDK. Run after editing shaders/ or upgrading Flutter.
set -e
cd "$(dirname "$0")/.."
FLUTTER_ROOT="${FLUTTER_ROOT:-$(dirname "$(dirname "$(readlink -f "$(command -v flutter)")")")}"
case "$(uname -s)" in
  Darwin) HOST=darwin-x64 ;;
  Linux) HOST=linux-x64 ;;
  *) echo "unsupported host" >&2; exit 1 ;;
esac
ART="$FLUTTER_ROOT/bin/cache/artifacts/engine/$HOST"
mkdir -p assets/gpu
"$ART/impellerc" --sl=assets/gpu/world.shaderbundle \
  --shader-bundle='{"WorldVertex":{"type":"vertex","file":"shaders/world.vert"},"WorldFragment":{"type":"fragment","file":"shaders/world.frag"},"DecalVertex":{"type":"vertex","file":"shaders/decal.vert"},"DecalFragment":{"type":"fragment","file":"shaders/decal.frag"}}' \
  --include=shaders --include="$ART/shader_lib"
echo "assets/gpu/world.shaderbundle"
