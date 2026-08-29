#!/bin/bash
set -e

echo "🚀 Building LocalCosmos..."
./scripts/build_app.sh

echo "📦 Installing LocalCosmos to /Applications..."
killall LocalCosmos 2>/dev/null || true
rm -rf /Applications/LocalCosmos.app
cp -R LocalCosmos.app /Applications/LocalCosmos.app
xattr -cr /Applications/LocalCosmos.app
codesign --force --deep --sign - /Applications/LocalCosmos.app

echo "✨ LocalCosmos is now installed in /Applications!"
echo "You can launch it from Spotlight (Cmd + Space -> LocalCosmos), Launchpad, or Finder."
open /Applications/LocalCosmos.app
