#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
src="$here/../../flutter_overlay_spike"
dest="$1/flutter"
mkdir "$dest"
cd "$dest"
cp -R "$src"/{assets,lib,l10n.yaml,pubspec.yaml,pubspec.lock} .
rsync -a --exclude=ephemeral --exclude=xcuserdata "$src/macos/" macos/
cp "$here/main.dart" lib/main.dart
sed -i '' 's/io.github.sanitor.ai1stpri/io.github.sanitor.m7bench/g' macos/Runner/Configs/AppInfo.xcconfig
sed -i '' '/let prefs = UserDefaults.standard/,/let flutterViewController = FlutterViewController()/ { /let flutterViewController = FlutterViewController()/!d; }' macos/Runner/MainFlutterWindow.swift
flutter pub get --offline
flutter build macos --release --no-pub
