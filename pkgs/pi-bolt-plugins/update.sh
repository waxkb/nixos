#!/usr/bin/env bash
# Refresh the npm pins in pins.json from the registry.
#
# npm publishes each tarball's SRI hash as dist.integrity (the same value
# `npm view <pkg> dist.integrity` prints), and that is exactly the `hash`
# fetchNpmPackage takes. So one request per package yields version and hash:
# no fake-hash build, no second rebuild.
#
#   ./update.sh                          # latest for every pin
#   ./update.sh pi-context-usage         # one
#   ./update.sh pi-context-usage@2.2.0   # a specific version
#
# Afterwards, check it: `nix build .#pi-bolt`.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

pins=pins.json
updated=$(mktemp "$pins.XXXXXX")
trap 'rm -f "$updated" "$updated.next"' EXIT

names=("$@")
if [ "${#names[@]}" -eq 0 ]; then
	mapfile -t names < <(jq -r 'keys[]' "$pins")
fi

jq . "$pins" >"$updated"

for spec in "${names[@]}"; do
	name=$spec
	tag=latest
	# A trailing @version after the name; a scoped name's leading @ is not one.
	if [[ ${spec:1} == *@* ]]; then
		name=${spec%@*}
		tag=${spec##*@}
	fi

	# Scoped names keep the leading @; the registry redirects the unescaped
	# slash to /%2f and answers either way.
	metadata=$(curl -fsS "https://registry.npmjs.org/${name}/${tag}")
	version=$(jq -er '.version' <<<"$metadata")
	hash=$(jq -er '.dist.integrity' <<<"$metadata")

	old=$(jq -r --arg name "$name" '.[$name].version // "unpinned"' "$pins")
	[ "$old" = "$version" ] && note="unchanged" || note="$old -> $version"

	jq --arg name "$name" --arg version "$version" --arg hash "$hash" \
		'.[$name] = { version: $version, hash: $hash }' "$updated" >"$updated.next"
	mv "$updated.next" "$updated"

	printf '%-28s %s\n' "$name" "$note"
done

mv "$updated" "$pins"
