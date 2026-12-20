#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 -m venv build/dmg-env
build/dmg-env/bin/python -m pip install 'dmgbuild==2.0.0' 'Pillow==13.0.0'
build/dmg-env/bin/python scripts/dmg-art.py
scripts/build-app.sh
build/dmg-env/bin/dmgbuild -s scripts/dmg-settings.py NotchMio build/NotchMio-arm64.dmg
hdiutil verify build/NotchMio-arm64.dmg
(cd build && shasum -a 256 NotchMio-arm64.dmg > NotchMio-arm64.dmg.sha256)
