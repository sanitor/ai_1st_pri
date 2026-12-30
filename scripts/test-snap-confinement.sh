#!/bin/bash
# Disposable Ubuntu CI runner only. No real workspace, credentials or Orca.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_ENVIRONMENT:-} == github-hosted ]]
test ! -e /opt/Orca
host=/opt/Orca/resources/bin/orca-ide
trap 'sudo rm -f "$host"' EXIT
mkdir -p probe/meta
cp -r extracted/runtime probe/
printf '#!/bin/sh\necho fixture-only\n' > fixture
sudo install -D -m 755 fixture "$host"
cat > probe/check <<'SH'
#!/bin/sh
cd "$SNAP/runtime"
exec ./node -e '
let cli
try { cli = require("./sources/linux.cjs").orcaCli() }
catch (e) { if (e.code !== "ORCA_CLI_MISSING") throw e }
const path = "/opt/Orca/resources/bin/orca-ide"
const found = cli === path
console.log("Host Orca fixture discovered:", found)
if (process.argv[1] === "classic") {
  if (!found || require("node:child_process").execFileSync(path, [], {encoding:"utf8"}).trim() !== "fixture-only") process.exit(1)
} else if (found || require("node:fs").existsSync(path)) process.exit(1)
' "$1"
SH
chmod +x probe/check
for mode in classic strict; do
  cat > probe/meta/snap.yaml <<YAML
name: classroom-probe-$mode
version: '1'
summary: Test local CLI discovery
description: Disposable integration fixture
base: core24
confinement: $mode
apps:
  classroom-probe-$mode:
    command: check
YAML
  flags=()
  if [[ $mode == strict ]]; then
    echo '    plugs: [home, desktop, desktop-legacy, x11, wayland, network]' >> probe/meta/snap.yaml
  else
    flags+=(--classic)
  fi
  snap pack probe
  sudo snap install --dangerous "${flags[@]}" ./classroom-probe-"$mode"_*.snap
  if [[ $mode == strict ]]; then snap connections "classroom-probe-$mode"; fi
  "/snap/bin/classroom-probe-$mode" "$mode"
done
