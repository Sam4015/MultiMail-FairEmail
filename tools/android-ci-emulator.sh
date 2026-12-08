#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
export SMOKE_ARTIFACTS_DIR="${SMOKE_ARTIFACTS_DIR:-$PWD/artifacts}"
export ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-5554}"
mkdir -p "$SMOKE_ARTIFACTS_DIR"

image="system-images;android-34;default;x86_64"
virtual_device=multimail-ci
phase="initialize Android SDK tools"
emulator_pid=

finish() {
    local status=$?
    if (( status != 0 )); then
        echo "::error::Android smoke test failed while attempting to $phase. See the emulator diagnostics artifact."
    fi
    if [[ -n "$emulator_pid" ]]; then
        kill "$emulator_pid" 2>/dev/null || true
        wait "$emulator_pid" 2>/dev/null || true
    fi
    exit "$status"
}
trap finish EXIT

sdkmanager="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
avdmanager="$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager"
emulator="$ANDROID_HOME/emulator/emulator"
export PATH="$ANDROID_HOME/platform-tools:$PATH"

phase="install the Android emulator and API 34 system image"
"$sdkmanager" --install emulator platform-tools "$image" > "$SMOKE_ARTIFACTS_DIR/sdk-install.txt" 2>&1

phase="create the API 34 Android virtual device"
printf 'no\n' | "$avdmanager" create avd --force --name "$virtual_device" --package "$image" \
    --device pixel_2 > "$SMOKE_ARTIFACTS_DIR/avd-create.txt" 2>&1

phase="boot Android with KVM"
"$emulator" -avd "$virtual_device" -accel on -port "${ANDROID_SERIAL#emulator-}" -no-window \
    -gpu swiftshader_indirect -memory 3072 -noaudio -no-boot-anim -no-snapshot -camera-back none \
    > "$SMOKE_ARTIFACTS_DIR/emulator.txt" 2>&1 &
emulator_pid=$!
boot_complete=
for attempt in {1..60}; do
    if ! kill -0 "$emulator_pid" 2>/dev/null; then
        exit 1
    fi
    boot_complete=$(timeout 8s adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)
    if [[ $boot_complete == 1 ]]; then
        break
    fi
    sleep 5
done
if [[ $boot_complete != 1 ]]; then
    timeout 15s adb logcat -d -b all > "$SMOKE_ARTIFACTS_DIR/boot-logcat.txt" 2>&1 || true
    exit 1
fi

phase="confirm the Android package manager is responsive"
timeout 20s adb shell pm path android | grep '^package:' > "$SMOKE_ARTIFACTS_DIR/package-manager.txt"

phase="check MultiMail launch in light and dark modes"
bash tools/android-smoke-test.sh
