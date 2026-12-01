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
p.write_text(s.replace('android:label="alignment_center"', 'android:label="${appLabel}"'))
p = root / 'ios/Runner/Info.plist'
data = plistlib.loads(p.read_bytes())
data['CFBundleDisplayName'] = 'MULTIPNEUS'
data['NSCameraUsageDescription'] = 'Fotografar os resultados do alinhamento.'
data['NSPhotoLibraryUsageDescription'] = 'Importar fotografias dos resultados do alinhamento.'
p.write_bytes(plistlib.dumps(data))
p = root / 'ios/Runner.xcodeproj/project.pbxproj'
s = p.read_text()
p.write_text(re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;', 'IPHONEOS_DEPLOYMENT_TARGET = 15.5;', s))
# Stable TEST signing, active only when CI provides a keystore derived from
# the MULTIPNEUS_TEST_SIGNING_SEED secret (scripts/test_signing.py). Without
# it, local and fork builds keep the default debug key. Production signing
# is separate and never configured here.
p = root / 'android/app/build.gradle.kts'
p.write_text(p.read_text() + '''
// MULTIPNEUS_VERIFICATION=1 builds a separate install (other package, same
// test key, own storage) to test restoring a backup on the same phone
// before the installed app is replaced. Normal builds are unchanged.
val multipneusVerification = System.getenv("MULTIPNEUS_VERIFICATION") == "1"
android {
    defaultConfig {
        manifestPlaceholders["appLabel"] =
            if (multipneusVerification) "MULTIPNEUS Verificação" else "MULTIPNEUS"
        if (multipneusVerification) applicationIdSuffix = ".verificacao"
    }
}
val multipneusTestKeystore: String? = System.getenv("MULTIPNEUS_TEST_KEYSTORE")
if (multipneusTestKeystore != null) {
    android {
        signingConfigs {
            create("multipneusTest") {
                storeFile = file(multipneusTestKeystore)
                storeType = "pkcs12"
                storePassword = System.getenv("MULTIPNEUS_TEST_KEYSTORE_PASSWORD")
                keyAlias = "multipneus-teste"
                keyPassword = System.getenv("MULTIPNEUS_TEST_KEYSTORE_PASSWORD")
            }
        }
        buildTypes {
            getByName("debug") { signingConfig = signingConfigs.getByName("multipneusTest") }
            getByName("release") { signingConfig = signingConfigs.getByName("multipneusTest") }
        }
    }
}
''')
# R8 in release builds: ML Kit references optional script recognisers that
# are not bundled (only Latin is used).
(root / 'android/app/proguard-rules.pro').write_text('''-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
''')
PY
echo "Projeto Flutter preparado em $target"
