umask 077
[[ $SSH_ORIGINAL_COMMAND =~ ^[0-9a-f]{64}$ ]]
tmp=$(mktemp .incoming.XXXXXXXX)
trap 'rm -f "$tmp"' EXIT
cat > "$tmp"
printf '%s  %s\n' "$SSH_ORIGINAL_COMMAND" "$tmp" | sha256sum --check --status
ln "$tmp" "$(date -u +%Y%m%dT%H%M%S)-$SSH_ORIGINAL_COMMAND.tar.age"
