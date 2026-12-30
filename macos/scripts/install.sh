#!/bin/bash
set -e

echo "🚀 Building pCosmos..."
./scripts/build_app.sh

echo "📦 Installing pCosmos to /Applications..."
killall pCosmos 2>/dev/null || true
rm -rf /Applications/pCosmos.app
cp -R pCosmos.app /Applications/pCosmos.app
xattr -cr /Applications/pCosmos.app
codesign --force --deep --sign - /Applications/pCosmos.app

echo "✨ pCosmos is now installed in /Applications!"
echo "You can launch it from Spotlight (Cmd + Space -> pCosmos), Launchpad, or Finder."
open /Applications/pCosmos.app

if [ -d /Applications/LocalCosmos.app ]; then
    echo "ℹ️  The old LocalCosmos.app is still in /Applications. Your settings were carried over, so you can delete it."
fi
