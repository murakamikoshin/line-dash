#!/bin/bash
# この Mac(Xcode 15.2)でのビルド確認。広告 SDK 13 は Xcode 15.2 でビルドできないので 11.2.0 に差し替えた
# 一時プロジェクトを作ってビルドする(提出用は GitHub Actions で 13 のままビルドする)。
# 使い方: tools/build_local.sh
set -e
cd "$(dirname "$0")/.."
sed -e 's/    exactVersion: 13.12.0/    exactVersion: 11.2.0/' -e 's/^name: LineDash$/name: LineDashLocal/' project.yml > .local-project.yml
grep -q '11.2.0' .local-project.yml
~/.local/xcodegen-dl/xcodegen/bin/xcodegen --spec .local-project.yml >/dev/null
xcodebuild -project LineDashLocal.xcodeproj -scheme LineDash -destination 'generic/platform=iOS' -derivedDataPath /private/tmp/claude-501/ld_local CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error:|BUILD" | sort -u
rm -rf LineDashLocal.xcodeproj .local-project.yml
