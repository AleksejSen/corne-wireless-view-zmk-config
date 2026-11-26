#!/usr/bin/env bash
# Runs inside the container. Builds every target listed in build.yaml.
#
# Usage: zmk-build [--update] [--pristine] [target-filter]
#   --update     force `west update` even if west.yml is unchanged
#   --pristine   clean build directories before building
#   target-filter  only build targets whose shield contains this string (e.g. corne_left)
set -euo pipefail

CONFIG_REPO=/zmk-config
WORKSPACE=/workspace
OUT_DIR="$CONFIG_REPO/firmware"

force_update=0
pristine=auto
filter=""
for arg in "$@"; do
    case "$arg" in
        --update) force_update=1 ;;
        --pristine) pristine=always ;;
        *) filter="$arg" ;;
    esac
done

# West needs the manifest inside the workspace, so keep a copy of west.yml there.
mkdir -p "$WORKSPACE/config"
if ! cmp -s "$CONFIG_REPO/config/west.yml" "$WORKSPACE/config/west.yml"; then
    cp "$CONFIG_REPO/config/west.yml" "$WORKSPACE/config/west.yml"
    force_update=1
fi

cd "$WORKSPACE"
if [ ! -d .west ]; then
    west init -l config
    force_update=1
fi
if [ "$force_update" = 1 ]; then
    west update --fetch-opt=--filter=tree:0
    west zephyr-export
fi

# Parse the include list of build.yaml into "board|shield|snippet|cmake-args" lines.
mapfile -t targets < <(python3 - "$CONFIG_REPO/build.yaml" <<'EOF'
import sys, yaml
data = yaml.safe_load(open(sys.argv[1])) or {}
for t in data.get("include", []):
    print("|".join(str(t.get(k, "")) for k in ("board", "shield", "snippet", "cmake-args")))
EOF
)

mkdir -p "$OUT_DIR"
built=()
for t in "${targets[@]}"; do
    IFS='|' read -r board shield snippet cmake_args <<<"$t"
    [ -n "$filter" ] && [[ "$shield $board" != *"$filter"* ]] && continue

    name="${shield:+${shield// /-}-}${board//\//_}-zmk"
    build_dir="$WORKSPACE/build/$name"
    echo "=== Building $name ==="

    west_args=(-p "$pristine" -s zmk/app -d "$build_dir" -b "$board")
    [ -n "$snippet" ] && west_args+=(-S "$snippet")
    cmake=(-DZMK_CONFIG="$CONFIG_REPO/config")
    [ -n "$shield" ] && cmake+=(-DSHIELD="$shield")
    # shellcheck disable=SC2206
    [ -n "$cmake_args" ] && cmake+=($cmake_args)

    west build "${west_args[@]}" -- "${cmake[@]}"

    for ext in uf2 hex bin; do
        if [ -f "$build_dir/zephyr/zmk.$ext" ]; then
            cp "$build_dir/zephyr/zmk.$ext" "$OUT_DIR/$name.$ext"
            built+=("firmware/$name.$ext")
            break
        fi
    done
done

# Hand the output back to the host user.
if [ -n "${HOST_UID:-}" ]; then
    chown -R "$HOST_UID:${HOST_GID:-$HOST_UID}" "$OUT_DIR"
fi

echo
echo "Built:"
printf '  %s\n' "${built[@]}"
