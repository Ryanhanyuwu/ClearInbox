set -euo pipefail
xcodebuild -version
command -v xcodegen >/dev/null || brew install xcodegen
xcodegen generate
