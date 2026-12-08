#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
adb_command=(adb)
if [[ -n ${ANDROID_SERIAL:-} ]]; then
    adb_command+=(-s "$ANDROID_SERIAL")
fi

package=com.sam4015.multimail.debug
activity=eu.faircode.email.ActivityMain
apk_files=(app/build/outputs/apk/github/debug/*.apk)
artifacts=${SMOKE_ARTIFACTS_DIR:-artifacts}
mkdir -p "$artifacts"

capture_diagnostics() {
    "${adb_command[@]}" logcat -d -v threadtime > "$artifacts/logcat.txt" || true
    "${adb_command[@]}" shell dumpsys window > "$artifacts/window.txt" || true
    "${adb_command[@]}" shell dumpsys activity activities > "$artifacts/activities.txt" || true
}
trap capture_diagnostics EXIT

if (( ${#apk_files[@]} != 1 )) || [[ ! -f ${apk_files[0]} ]]; then
    echo "Expected exactly one GitHub Debug APK." >&2
    exit 1
fi

"${adb_command[@]}" shell settings put global device_provisioned 1
"${adb_command[@]}" shell settings put secure user_setup_complete 1
"${adb_command[@]}" shell locksettings set-disabled true
"${adb_command[@]}" shell input keyevent KEYCODE_WAKEUP
"${adb_command[@]}" shell wm dismiss-keyguard
"${adb_command[@]}" install -r "${apk_files[0]}"
"${adb_command[@]}" logcat -c

for theme in light dark; do
    night=no
    if [[ $theme == dark ]]; then
        night=yes
    fi
    "${adb_command[@]}" shell cmd uimode night "$night"
    "${adb_command[@]}" shell am force-stop "$package"
    "${adb_command[@]}" shell am start -W -n "$package/$activity" | tee "$artifacts/launch-$theme.txt"
    grep -q '^Status: ok' "$artifacts/launch-$theme.txt"

    consecutive=0
    for attempt in {1..30}; do
        "${adb_command[@]}" shell dumpsys window > "$artifacts/window-$theme.txt"
        "${adb_command[@]}" shell dumpsys activity activities > "$artifacts/activities-$theme.txt"
        if grep -F 'mCurrentFocus=' "$artifacts/window-$theme.txt" | grep -qF "$package/" &&
           grep -E '(mResumedActivity=|topResumedActivity=|ResumedActivity:)' "$artifacts/activities-$theme.txt" | grep -qF "$package/"; then
            consecutive=$((consecutive + 1))
            if (( consecutive == 3 )); then
                break
            fi
        else
            consecutive=0
        fi
        sleep 2
    done

    "${adb_command[@]}" exec-out screencap -p > "$artifacts/multimail-$theme.png"
    if (( consecutive < 3 )); then
        echo "MultiMail did not remain focused in $theme mode." >&2
        exit 1
    fi
done

"${adb_command[@]}" logcat -d -b crash > "$artifacts/crashes.txt"
"${adb_command[@]}" logcat -d -b events > "$artifacts/events.txt"
if grep -Eq 'Process: com[.]sam4015[.]multimail[.]debug([,: ]|$)' "$artifacts/crashes.txt" ||
   grep -Eq 'am_anr.*com[.]sam4015[.]multimail[.]debug([,: ]|$)' "$artifacts/events.txt"; then
    echo "Android recorded a MultiMail crash or ANR." >&2
    exit 1
fi
