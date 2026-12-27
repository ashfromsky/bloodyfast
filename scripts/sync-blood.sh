#!/usr/bin/env sh
set -eu

tag="${1:-v0.0.25}"
root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
ref_dir="$root/.reference/blood"
skill_dir="$root/.agents/skills/blood"

mkdir -p "$root/.reference" "$root/.agents/skills"

if [ -d "$ref_dir/.git" ]; then
  git -C "$ref_dir" fetch --depth 1 origin tag "$tag"
  git -C "$ref_dir" checkout --detach "$tag"
else
  rm -rf "$ref_dir"
  git clone --depth 1 --branch "$tag" https://github.com/anomalyco/blood.git "$ref_dir"
fi

if [ ! -f "$ref_dir/skills/blood/SKILL.md" ]; then
  echo "missing skills/blood/SKILL.md in $ref_dir ($tag)" >&2
  exit 1
fi

rm -rf "$skill_dir"
cp -r "$ref_dir/skills/blood" "$skill_dir"
echo "Synced .reference/blood and .agents/skills/blood to $tag"
