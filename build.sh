#!/bin/zsh
# Builds Overhush.app, installs it into /Applications and restarts it in the background.
#   ./build.sh only         build without installing
#   ./build.sh dmg [file]   create Overhush.dmg for a release
# Signing: the certificate from local.sh if there is one, otherwise ad hoc.
# With a fixed certificate the permissions survive a rebuild.
set -e; cd "${0:a:h}"
[[ -f local.sh ]] && source ./local.sh
B=~/Library/Caches/Overhush-Build; A=$B/Overhush.app
rm -rf $B; mkdir -p $A/Contents/MacOS $A/Contents/Resources
cp Info.plist $A/Contents/
cp -R en.lproj de.lproj $A/Contents/Resources/
# actool remembers icons by name, so it gets its own
cp -R Symbol.icon $B/Overhush.icon
xcrun actool $B/Overhush.icon --compile $A/Contents/Resources --platform macosx --minimum-deployment-target 27.0 \
  --app-icon Overhush --output-partial-info-plist $B/icon.plist >/dev/null
swiftc -O -target arm64-apple-macos27.3 *.swift -o $A/Contents/MacOS/overhush
K=(); [[ -n $OVERHUSH_KEYCHAIN ]] && K=(--keychain $OVERHUSH_KEYCHAIN)
codesign --force -s "${OVERHUSH_IDENTITY:--}" $K $A 2>/dev/null
[[ $1 == only ]] && exit 0
if [[ $1 == dmg ]]; then
  # App, arrow to Applications and a note about the first launch (layout in dmg/)
  Z="${2:-$PWD/Overhush.dmg}"; rm -f "$Z"
  DMGBUILD=$(command -v dmgbuild || true)
  [[ -z $DMGBUILD ]] && python3 -m venv $B/venv >/dev/null && $B/venv/bin/pip install -q dmgbuild && DMGBUILD=$B/venv/bin/dmgbuild
  $DMGBUILD -s dmg/settings.py -D app=$A Overhush "$Z" >/dev/null
  echo "$Z"; exit 0
fi
pkill -x overhush 2>/dev/null && sleep 2 || true
rm -rf /Applications/Overhush.app; ditto $A /Applications/Overhush.app
open -g /Applications/Overhush.app --args --background
