#!/bin/bash
# Builds ios/plugins/GameCenter from https://github.com/godot-sdk-integrations/godot-ios-plugins (MIT).
# Needs Xcode, scons and git. Run it again with the new tag whenever the project moves to another
# Godot version, since the library has to match the export templates.
#
# game_center.patch makes it work with Godot 4.8, where the app delegate no longer has a window.
set -euo pipefail

GODOT_TAG=${1:-4.8-stable}
PLUGIN_COMMIT=caafb2c7fbfb5c72a64f163c76449274fa49abaa

tools=$(cd "$(dirname "$0")" && pwd)
out="$tools/../ios/plugins/GameCenter"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

git clone -q https://github.com/godot-sdk-integrations/godot-ios-plugins "$work/plugin"
cd "$work/plugin"
git checkout -q "$PLUGIN_COMMIT"
git apply "$tools/game_center.patch"
rm -rf godot
git clone -q --depth 1 -b "$GODOT_TAG" https://github.com/godotengine/godot godot

(cd godot && scons platform=ios target=template_debug \
	core/disabled_classes.gen.h core/object/gdvirtual.gen.h core/version_generated.gen.h \
	core/profiling/profiling.gen.h core/extension/gdextension_interface.gen.h \
	core/extension/ext_wrappers.gen.h modules/modules_enabled.gen.h)

mkdir -p "$out"
cp plugins/gamecenter/gamecenter.gdip "$out/GameCenter.gdip"
sed -i '' 's/gamecenter.xcframework/GameCenter.xcframework/' "$out/GameCenter.gdip"
cp godot/LICENSE.txt "$out/LICENSE"

# Godot's debug templates match release_debug, not debug
for config in debug:release_debug release:release; do
	scons target="${config#*:}" arch=arm64 plugin=gamecenter version=4.0
	mv "bin/libgamecenter.arm64-ios.${config#*:}.a" GameCenter.a
	rm -rf "$out/GameCenter.${config%:*}.xcframework"
	xcodebuild -create-xcframework -library GameCenter.a -output "$out/GameCenter.${config%:*}.xcframework"
done
