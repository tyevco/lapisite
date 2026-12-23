#!/usr/bin/env bash
# Usage: require-signature.sh <image ref> <public key>
set -euo pipefail

ref="$1"
key=/etc/pki/containers/lapisite.pub
policy=/etc/containers/policy.json

install -Dm644 "$2" "${key}"

jq --arg ref "${ref}" --arg key "${key}" \
    '.transports.docker[$ref] = [{
        type: "sigstoreSigned",
        keyPath: $key,
        signedIdentity: {type: "matchRepository"}
    }]' "${policy}" >/tmp/policy.json
install -m644 /tmp/policy.json "${policy}"

cat >/etc/containers/registries.d/lapisite.yaml <<EOF
docker:
  ${ref}:
    use-sigstore-attachments: true
EOF
