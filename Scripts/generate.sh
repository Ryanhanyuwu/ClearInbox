set -euo pipefail
xcodebuild -version
command -v xcodegen >/dev/null || brew install xcodegen
sips -z 1024 1024 Artwork/Icon.png --out App/Assets.xcassets/AppIcon.appiconset/Icon.png
xcodegen generate
