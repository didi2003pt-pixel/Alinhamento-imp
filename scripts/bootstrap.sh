#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target="$root/.build/alignment_center"
if [[ -e "$target" ]]; then
  echo "Diretório de build já existe: $target. Remova-o se quiser regenerar os ficheiros nativos."
  exit 1
fi
mkdir -p "$(dirname "$target")"
flutter create --no-pub --platforms=android,ios --org pt.multipneus --project-name alignment_center "$target"
cp -R "$root/app/." "$target/"
python3 - "$target" <<'PY'
from pathlib import Path
import sys
root = Path(sys.argv[1])
p = root / 'android/app/src/main/AndroidManifest.xml'
s = p.read_text()
p.write_text(s.replace('android:label="alignment_center"', 'android:label="MULTIPNEUS"'))
p = root / 'ios/Runner/Info.plist'
s = p.read_text()
p.write_text(s.replace('<string>Alignment Center</string>', '<string>MULTIPNEUS</string>'))
PY
echo "Projeto Flutter preparado em $target"
