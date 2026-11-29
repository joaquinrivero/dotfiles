#!/bin/sh
# posts this machine's default-route IP to a secret gist when it changes, as <name>.txt, one file per host;
# retries while the network comes up after boot. Readers use host-ip <name>.
#   ~/.config/publish-ip.gist  the gist id
#   ~/.config/publish-ip.name  the name to publish under (the SSH alias others use); default: this Mac's LocalHostName
log() { printf '%s %s\n' "$(date '+%F %T')" "$*"; }
gist=$(cat "$HOME/.config/publish-ip.gist") || { log "missing ~/.config/publish-ip.gist"; exit 1; }
name=$(cat "$HOME/.config/publish-ip.name" 2>/dev/null || scutil --get LocalHostName | tr '[:upper:]' '[:lower:]')
cache=$HOME/.cache/publish-ip.$name
i=0
while [ $i -lt 12 ]; do
  if="$(route -n get default 2>/dev/null | awk '/interface:/{print $2}')"
  ip=$([ -n "$if" ] && ipconfig getifaddr "$if")
  [ -n "$ip" ] && break
  i=$((i+1)); sleep 10
done
[ -n "$ip" ] || { log "no ip after retries"; exit 1; }
[ "$(cat "$cache" 2>/dev/null)" = "$ip" ] && { log "unchanged $name $ip"; exit 0; }
GH_TOKEN=$(gh auth token --user joaquinrivero) || { log "gh token failed"; exit 1; }
export GH_TOKEN
tmp=$(mktemp -d)
printf '%s  %s\n' "$ip" "$(date)" > "$tmp/$name.txt"
i=0
until gh gist edit "$gist" -a "$tmp/$name.txt" 2>/dev/null || gh gist edit "$gist" -f "$name.txt" "$tmp/$name.txt"; do
  i=$((i+1)); [ $i -ge 6 ] && { log "gist edit failed for $name $ip"; rm -rf "$tmp"; exit 1; }
  sleep 10
done
rm -rf "$tmp"
echo "$ip" > "$cache" && log "published $name $ip"
