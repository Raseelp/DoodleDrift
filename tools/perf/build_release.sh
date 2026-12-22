cd /c/Users/rasee/Desktop/DoodleDrift
ES="$APPDATA/Godot/editor_settings-4.7.tres"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$(grep -m1 '^export/android/debug_keystore = ' "$ES" | sed 's/.*= "\(.*\)"/\1/')"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(grep -m1 '^export/android/debug_keystore_pass = ' "$ES" | sed 's/.*= "\(.*\)"/\1/')"
mkdir -p build
/c/Users/rasee/Desktop/Godot/Godot_v4.7.2-stable_win64_console.exe --headless --audio-driver Dummy --path . --export-release "Android" build/DoodleDrift-release.apk > build/export.log 2>&1
echo "exit $?"; ls -la build/DoodleDrift-release.apk
BT=$(ls -d "$LOCALAPPDATA"/Android/Sdk/build-tools/* | tail -1)
"$BT/apksigner.bat" verify --print-certs build/DoodleDrift-release.apk | grep -i "SHA-256" | head -1
