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
import plistlib
import re
root = Path(sys.argv[1])
p = root / 'android/app/src/main/AndroidManifest.xml'
s = p.read_text()
p.write_text(s.replace('android:label="alignment_center"', 'android:label="MULTIPNEUS"'))
p = root / 'ios/Runner/Info.plist'
data = plistlib.loads(p.read_bytes())
data['CFBundleDisplayName'] = 'MULTIPNEUS'
data['NSCameraUsageDescription'] = 'Fotografar os resultados do alinhamento.'
data['NSPhotoLibraryUsageDescription'] = 'Importar fotografias dos resultados do alinhamento.'
p.write_bytes(plistlib.dumps(data))
p = root / 'ios/Runner.xcodeproj/project.pbxproj'
s = p.read_text()
p.write_text(re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.5;', s))
PY
echo "Projeto Flutter preparado em $target"
