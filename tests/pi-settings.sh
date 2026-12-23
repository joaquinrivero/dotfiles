#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export HOME="$WORK/home" GIT_CONFIG_GLOBAL="$WORK/global" PI_CODING_AGENT_DIR="$WORK/agent"
mkdir -p "$HOME/.gitconfig.d" "$PI_CODING_AGENT_DIR" "$WORK/bin"
# Fake device management: enrolled while $WORK/mdm exists.
printf '#!/bin/sh\nif [ -e "%s/mdm" ]; then echo "MDM enrollment: Yes (User Approved)"; else echo "MDM enrollment: No"; fi\n' "$WORK" > "$WORK/bin/profiles"
chmod +x "$WORK/bin/profiles"
export PATH="$WORK/bin:$PATH"
# A personal Mac may hold the Adobe Git identity.
git config --file "$HOME/.gitconfig.d/adobe.inc" user.email jrivero@adobe.com

settings="$PI_CODING_AGENT_DIR/settings.json"
printf '%s\n' '{"theme":"light","defaultProvider":"adobe","defaultModel":"presto","skills":["~/src/agents/skills"],"packages":[{"source":"~/src/adobe-pi"},"~/src/rivero-pi","npm:my-package"],"enabledModels":["adobe/presto","github-copilot/gpt-6-luna","openai/gpt-5"]}' > "$WORK/old.json"
ln -s "$WORK/old.json" "$settings"
git init -q "$HOME/src/rivero-pi" && git -C "$HOME/src/rivero-pi" remote add origin git@github.com:joaquinrivero/rivero.git
expect_profile() {
    test "$(node "$ROOT/pi/setup/settings.mjs")" = "$1"
    node - "$settings" "$1" <<'JS'
const assert = require('node:assert/strict');
const settings = require(process.argv[2]);
const work = process.argv[3] === 'adobe';
assert.equal(settings.theme, 'catppuccin-mocha');
assert.deepEqual(settings.skills, []);
assert.ok(settings.packages.includes('git:github.com/joaquinrivero/agents'));
assert.ok(settings.packages.includes('~/src/rivero-pi'));
assert.ok(!settings.packages.includes('git:github.com/joaquinrivero/rivero'));
assert.equal(settings.defaultProvider, undefined);
assert.equal(settings.defaultModel, undefined);
assert.ok(settings.packages.includes('npm:my-package'));
assert.deepEqual(settings.enabledModels, ['openai/gpt-5']);
assert.equal(settings.packages.filter(entry => entry === 'git:github.com/joaquinrivero/adobe-pi').length, Number(work));
assert.ok(!settings.packages.some(entry => entry.source === '~/src/adobe-pi'));
JS
}

expect_profile personal
test ! -L "$settings"
grep -q '"defaultProvider":"adobe"' "$WORK/old.json"
touch "$WORK/mdm"
expect_profile adobe
expect_profile adobe
rm "$WORK/mdm"
expect_profile personal
printf '%s\n' '{"defaultProvider":"github-copilot","defaultModel":"local-choice","enabledModels":["github-copilot/local-choice"]}' > "$settings"
node "$ROOT/pi/setup/settings.mjs" >/dev/null
node -e 'const s = require(process.argv[1]); require("node:assert/strict").deepEqual([s.defaultModel, s.enabledModels], ["local-choice", ["github-copilot/local-choice"]]);' "$settings"
printf 'Pi settings checks passed (personal, Adobe, symlink migration, local checkouts).\n'
