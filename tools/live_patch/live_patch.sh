#!/bin/zsh
# live_patch.sh: Apply OpenPhone Legacy Patcher fixes or run read-only diagnostics
# on a booted iPhone 7 / 7 Plus over SSH (USB via usbmuxd or Wi-Fi).
set -euo pipefail

SCRIPT_DIR=${0:A:h}
REPO_ROOT=${SCRIPT_DIR:h:h}
ARTIFACTS="$REPO_ROOT/artifacts"
TOOLS="$REPO_ROOT/tools"
USBMUX_PROXY="$SCRIPT_DIR/usbmux_proxy.py"

MODE="usb"
HOST=""
PORT="2222"
KEY="$ARTIFACTS/portssh_key"
REMOTE_PATH='export PATH=/cores/binpack/usr/bin:/cores/binpack/bin:/cores/binpack/usr/sbin:/cores/binpack/sbin:/usr/bin:/bin:/usr/sbin:/sbin'

DO_THERMAL=0
DO_AUDIO=0
DO_SMS=0
DO_DIAG=0
DO_RESTART_AUDIO=0

usage() {
	cat <<'EOF'
Usage: live_patch.sh [options] <actions>

Connection options:
  --mode usb|wifi      Transport mode (default: usb via usbmuxd)
  --host <ip>          Target IP address (required for --mode wifi)
  --port <port>        SSH port (default: 2222)
  --key <path>         SSH private key (default: artifacts/portssh_key)

Actions:
  --thermal            Deploy stock iPhone 7 thermal thresholds + J171 thermalmonitord patch
  --audio              Deploy audiofix.dylib, patch VirtualAudio (AirPods fix), rewrite D79 tunings
  --sms                Deploy bbspoof.dylib (Qualcomm SMS vector fix) and restart CommCenter
  --restart-audio      Restart audiomxd (clears stuck Actuator / VibeSynthEngine BUSY)
  --diag               Run read-only live health diagnostics
  --all                Run --thermal, --audio, --sms, and --diag
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--mode) MODE="${2:-}"; shift 2 ;;
		--host) HOST="${2:-}"; shift 2 ;;
		--port) PORT="${2:-}"; shift 2 ;;
		--key) KEY="${2:-}"; shift 2 ;;
		--thermal) DO_THERMAL=1; shift ;;
		--audio) DO_AUDIO=1; shift ;;
		--sms) DO_SMS=1; shift ;;
		--restart-audio) DO_RESTART_AUDIO=1; shift ;;
		--diag) DO_DIAG=1; shift ;;
		--all) DO_THERMAL=1; DO_AUDIO=1; DO_SMS=1; DO_DIAG=1; shift ;;
		-h|--help) usage; exit 0 ;;
		*) echo "Unknown argument: $1" >&2; usage >&2; exit 2 ;;
	esac
done

if [[ $DO_THERMAL -eq 0 && $DO_AUDIO -eq 0 && $DO_SMS -eq 0 && $DO_DIAG -eq 0 && $DO_RESTART_AUDIO -eq 0 ]]; then
	echo "No action specified." >&2
	usage >&2
	exit 2
fi

if [[ ! -f "$KEY" ]]; then
	echo "ERROR: SSH key not found: $KEY" >&2
	echo "Generate or specify your device SSH key with --key <path>." >&2
	exit 1
fi

SSH_OPTS=(-T -i "$KEY" -o BatchMode=yes -o ConnectTimeout=8 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR)
TARGET=""
if [[ "$MODE" == "usb" ]]; then
	SSH_OPTS+=(-o "ProxyCommand=python3 \"$USBMUX_PROXY\" $PORT")
	TARGET="root@iphone"
elif [[ "$MODE" == "wifi" ]]; then
	if [[ -z "$HOST" ]]; then
		echo "ERROR: --host <ip> is required when --mode wifi" >&2
		exit 2
	fi
	SSH_OPTS+=(-p "$PORT")
	TARGET="root@$HOST"
else
	echo "ERROR: Invalid mode '$MODE' (expected usb or wifi)" >&2
	exit 2
fi

rssh() {
	local cmd="$1"
	ssh "${SSH_OPTS[@]}" "$TARGET" "$REMOTE_PATH; $cmd"
}

rpush() {
	local local_file="$1" remote_file="$2"
	ssh "${SSH_OPTS[@]}" "$TARGET" "$REMOTE_PATH; cat > '$remote_file'" < "$local_file"
}

rpull() {
	local remote_file="$1" local_file="$2"
	ssh "${SSH_OPTS[@]}" "$TARGET" "$REMOTE_PATH; cat '$remote_file'" > "$local_file"
}

echo "[OpenPhone] Connecting via $MODE ($TARGET:$PORT)..."
HW_MODEL="$(rssh 'sysctl -n hw.model' | tr -d '\r\n')"
IOS_BUILD="$(rssh 'sw_vers -buildVersion' 2>/dev/null | tr -d '\r\n' || echo unknown)"
echo "[OpenPhone] Connected: model=$HW_MODEL build=$IOS_BUILD"

if [[ "$HW_MODEL" != D10AP && "$HW_MODEL" != D101AP && "$HW_MODEL" != D11AP && "$HW_MODEL" != D111AP ]]; then
	echo "ERROR: Unsupported hardware model '$HW_MODEL' (expected D10AP/D101AP/D11AP/D111AP)." >&2
	exit 1
fi

TMPDIR_WORK="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_WORK"' EXIT

if [[ $DO_THERMAL -eq 1 ]]; then
	echo ""
	echo "=== [1] Thermal Monitor Fix ($HW_MODEL) ==="
	TEMPLATE="D20AP-Info.plist"
	[[ "$HW_MODEL" == D11* ]] && TEMPLATE="D21AP-Info.plist"
	PLIST_SRC="$ARTIFACTS/thermal monitor/$TEMPLATE"
	[[ -s "$PLIST_SRC" ]] || { echo "ERROR: Missing $PLIST_SRC" >&2; exit 1; }

	rssh "test -f /System/Library/ThermalMonitor/${HW_MODEL}-Info.plist.orig || cp /System/Library/ThermalMonitor/${HW_MODEL}-Info.plist /System/Library/ThermalMonitor/${HW_MODEL}-Info.plist.orig"
	rpush "$PLIST_SRC" "/System/Library/ThermalMonitor/${HW_MODEL}-Info.plist.new"
	rssh "chmod 644 /System/Library/ThermalMonitor/${HW_MODEL}-Info.plist.new && chown root:wheel /System/Library/ThermalMonitor/${HW_MODEL}-Info.plist.new && mv /System/Library/ThermalMonitor/${HW_MODEL}-Info.plist.new /System/Library/ThermalMonitor/${HW_MODEL}-Info.plist"
	echo "[thermal] Deployed ${HW_MODEL}-Info.plist (from $TEMPLATE, .orig preserved)"

	# Patch thermalmonitord binary only if not already patched
	rssh "test -f /usr/libexec/thermalmonitord.orig || cp /usr/libexec/thermalmonitord /usr/libexec/thermalmonitord.orig"
	rpull "/usr/libexec/thermalmonitord" "$TMPDIR_WORK/thermalmonitord.cur"
	if python3 -I "$TOOLS/thermalfix/patch_thermalmonitord18.py" "$TMPDIR_WORK/thermalmonitord.cur" "$TMPDIR_WORK/thermalmonitord.patched" 2>/dev/null; then
		codesign -d --entitlements :- "$TMPDIR_WORK/thermalmonitord.cur" > "$TMPDIR_WORK/tm_ents.plist" 2>/dev/null || true
		if [[ -s "$TMPDIR_WORK/tm_ents.plist" ]]; then
			codesign -f -s - -i com.apple.thermalmonitord --entitlements "$TMPDIR_WORK/tm_ents.plist" --generate-entitlement-der "$TMPDIR_WORK/thermalmonitord.patched"
		else
			codesign -f -s - -i com.apple.thermalmonitord "$TMPDIR_WORK/thermalmonitord.patched"
		fi
		rpush "$TMPDIR_WORK/thermalmonitord.patched" "/usr/libexec/thermalmonitord.new"
		rssh "chmod 755 /usr/libexec/thermalmonitord.new && chown root:wheel /usr/libexec/thermalmonitord.new && mv /usr/libexec/thermalmonitord.new /usr/libexec/thermalmonitord"
		echo "[thermal] Patched and signed /usr/libexec/thermalmonitord"
	else
		echo "[thermal] /usr/libexec/thermalmonitord already patched (or non-stock 22H390); left unchanged"
	fi

	rssh "killall -9 thermalmonitord 2>/dev/null || true"
	echo "[thermal] Restarted thermalmonitord"
fi

if [[ $DO_AUDIO -eq 1 ]]; then
	echo ""
	echo "=== [2] AudioFix & Call Audio Tuning Symlinks ==="
	AF="$ARTIFACTS/audiofix.dylib"
	[[ -s "$AF" ]] || { echo "ERROR: Missing $AF" >&2; exit 1; }
	BOARD_DIR="${HW_MODEL%AP}"
	BOARD_LOW="${BOARD_DIR:l}"

	rpush "$AF" "/usr/lib/audiofix.dylib.new"
	rssh "chmod 755 /usr/lib/audiofix.dylib.new && chown root:wheel /usr/lib/audiofix.dylib.new && mv /usr/lib/audiofix.dylib.new /usr/lib/audiofix.dylib"
	echo "[audio] Deployed /usr/lib/audiofix.dylib"

	# Ensure audiomxd has LC_LOAD_WEAK_DYLIB /usr/lib/audiofix.dylib
	rpull "/usr/libexec/audiomxd" "$TMPDIR_WORK/audiomxd.cur"
	if python3 -I "$TOOLS/camfix/addlc.py" "$TMPDIR_WORK/audiomxd.cur" "$TMPDIR_WORK/audiomxd.patched" /usr/lib/audiofix.dylib 2>/dev/null; then
		rssh "test -f /usr/libexec/audiomxd.orig || cp /usr/libexec/audiomxd /usr/libexec/audiomxd.orig"
		codesign -d --entitlements :- "$TMPDIR_WORK/audiomxd.cur" > "$TMPDIR_WORK/amxd_ents.plist" 2>/dev/null || true
		if [[ -s "$TMPDIR_WORK/amxd_ents.plist" ]]; then
			codesign -f -s - -i com.apple.audiomxd --entitlements "$TMPDIR_WORK/amxd_ents.plist" --generate-entitlement-der "$TMPDIR_WORK/audiomxd.patched"
		else
			codesign -f -s - -i com.apple.audiomxd "$TMPDIR_WORK/audiomxd.patched"
		fi
		rpush "$TMPDIR_WORK/audiomxd.patched" "/usr/libexec/audiomxd.new"
		rssh "chmod 755 /usr/libexec/audiomxd.new && chown root:wheel /usr/libexec/audiomxd.new && mv /usr/libexec/audiomxd.new /usr/libexec/audiomxd"
		echo "[audio] Injected /usr/lib/audiofix.dylib into /usr/libexec/audiomxd (.orig preserved)"
	else
		echo "[audio] /usr/libexec/audiomxd already contains audiofix.dylib load command"
	fi

	# Patch VirtualAudio.plugin for iOS 18 BTAudioHALPlugin 'avap' premature CFRelease crash-loop (AirPods)
	rssh "test -f /Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio.orig || cp /Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio /Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio.orig"
	rpull "/Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio" "$TMPDIR_WORK/VirtualAudio.cur"
	va_rc=0
	python3 -I "$TOOLS/audiofix/patch_virtualaudio.py" "$TMPDIR_WORK/VirtualAudio.cur" "$TMPDIR_WORK/VirtualAudio.patched" || va_rc=$?
	if [[ $va_rc -eq 0 ]]; then
		codesign -f -s - -i com.apple.audio.CoreAudio.VirtualAudio "$TMPDIR_WORK/VirtualAudio.patched"
		rpush "$TMPDIR_WORK/VirtualAudio.patched" "/Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio.new"
		rssh "chmod 755 /Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio.new && chown root:wheel /Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio.new && mv /Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio.new /Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio"
		echo "[audio] Patched VirtualAudio.plugin (AirPods 'avap' fix, .orig preserved)"
	elif [[ $va_rc -eq 2 ]]; then
		echo "[audio] VirtualAudio.plugin already patched; left unchanged"
	else
		echo "ERROR: VirtualAudio.plugin patch failed (exit $va_rc)" >&2
		exit 1
	fi

	# Create /Library/Audio/Tunings/D79 symlink and real rewritten d79-* / d79_* plists inside VPV5/, AU/, and VAD/
	if rssh "[ -d /Library/Audio/Tunings/$BOARD_DIR ]"; then
		rssh "[ -e /Library/Audio/Tunings/D79 ] || [ -L /Library/Audio/Tunings/D79 ] || ln -s '$BOARD_DIR' /Library/Audio/Tunings/D79"
		mkdir -p "$TMPDIR_WORK/tunings_src" "$TMPDIR_WORK/tunings_d79"
		rssh "cd /Library/Audio/Tunings/$BOARD_DIR && find VPV5 AU VAD -maxdepth 1 -type f \\( -name '${BOARD_LOW}-*' -o -name '${BOARD_LOW}_*' \\) 2>/dev/null | tar -cf - -T -" | tar -xf - -C "$TMPDIR_WORK/tunings_src"
		python3 -I "$TOOLS/audiofix/sync_d79_tunings.py" "$TMPDIR_WORK/tunings_src" "$BOARD_LOW" --out-dir "$TMPDIR_WORK/tunings_d79"
		rssh "rm -f /Library/Audio/Tunings/$BOARD_DIR/VPV5/d79-* /Library/Audio/Tunings/$BOARD_DIR/AU/d79-* /Library/Audio/Tunings/$BOARD_DIR/VAD/d79_*"
		tar --no-mac-metadata -cf - -C "$TMPDIR_WORK/tunings_d79" . | rssh "tar -xf - -C /Library/Audio/Tunings/$BOARD_DIR && chown root:wheel /Library/Audio/Tunings/$BOARD_DIR/VPV5/d79-* /Library/Audio/Tunings/$BOARD_DIR/AU/d79-* /Library/Audio/Tunings/$BOARD_DIR/VAD/d79_* 2>/dev/null || true && chmod 644 /Library/Audio/Tunings/$BOARD_DIR/VPV5/d79-* /Library/Audio/Tunings/$BOARD_DIR/AU/d79-* /Library/Audio/Tunings/$BOARD_DIR/VAD/d79_* 2>/dev/null || true"
		echo "[audio] Installed real rewritten d79 tuning plists in VPV5/, AU/, and VAD/"
	else
		echo "[audio] WARNING: /Library/Audio/Tunings/$BOARD_DIR not found"
	fi

	rssh "killall -9 audiomxd 2>/dev/null || true"
	echo "[audio] Restarted audiomxd"
fi

if [[ $DO_RESTART_AUDIO -eq 1 && $DO_AUDIO -eq 0 ]]; then
	echo ""
	echo "=== [Restart] audiomxd ==="
	rssh "killall -9 audiomxd 2>/dev/null || true"
	echo "[audio] Restarted audiomxd (clears stuck Actuator / VibeSynthEngine BUSY state)"
fi

if [[ $DO_SMS -eq 1 ]]; then
	echo ""
	echo "=== [3] Qualcomm SMS Fix (bbspoof.dylib) ==="
	BB="$ARTIFACTS/bbspoof.dylib"
	[[ -s "$BB" ]] || { echo "ERROR: Missing $BB" >&2; exit 1; }
	rssh "test -f /usr/lib/bbspoof.dylib.orig || (test -f /usr/lib/bbspoof.dylib && cp /usr/lib/bbspoof.dylib /usr/lib/bbspoof.dylib.orig) || true"
	rpush "$BB" "/usr/lib/bbspoof.dylib.new"
	rssh "chmod 755 /usr/lib/bbspoof.dylib.new && chown root:wheel /usr/lib/bbspoof.dylib.new && mv /usr/lib/bbspoof.dylib.new /usr/lib/bbspoof.dylib"
	rssh "killall -9 CommCenter 2>/dev/null || true"
	echo "[sms] Deployed /usr/lib/bbspoof.dylib (.orig preserved) and restarted CommCenter"
fi

if [[ $DO_DIAG -eq 1 ]]; then
	echo ""
	echo "=== [Diagnostics] Live Device Health Report ==="
	rssh '
		echo "Model:       $(sysctl -n hw.model)"
		echo "iOS Build:   $(sw_vers -buildVersion 2>/dev/null || echo unknown)"
		echo "Boot Args:   $(sysctl -n kern.bootargs 2>/dev/null || echo unknown)"
		echo ""
		echo "-- Key Daemons --"
		ps aux | grep -E "thermalmonitord|audiomxd|CommCenter|misd|pfd" | grep -v grep || true
		echo ""
		echo "-- Installed Patches --"
		ls -la /usr/lib/audiofix.dylib /usr/lib/bbspoof.dylib /usr/libexec/thermalmonitord /usr/libexec/audiomxd /Library/Audio/Plug-Ins/HAL/VirtualAudio.plugin/VirtualAudio* /Library/Audio/Tunings/D79 2>&1 || true
		BOARD_DIR=$(sysctl -n hw.model | sed "s/AP$//")
		echo ""
		echo "-- D79 Real Tuning Plist Counts ($BOARD_DIR) --"
		for sub in VPV5 AU VAD; do
			cnt=$(find "/Library/Audio/Tunings/$BOARD_DIR/$sub" -maxdepth 1 -type f \( -name "d79-*" -o -name "d79_*" \) 2>/dev/null | wc -l)
			sym=$(find "/Library/Audio/Tunings/$BOARD_DIR/$sub" -maxdepth 1 -type l \( -name "d79-*" -o -name "d79_*" \) 2>/dev/null | wc -l)
			echo "  $sub: real=$((cnt+0)) symlink=$((sym+0))"
		done
		echo ""
		echo "-- Thermal Status --"
		ls -la /System/Library/ThermalMonitor/$(sysctl -n hw.model)-Info.plist* 2>&1 || true
		echo ""
		echo "-- Battery Info (IORegistry) --"
		ioreg -r -c AppleARMPMUCharger 2>/dev/null | grep -E "\"CycleCount\"|\"Temperature\"|\"InstantAmperage\"|\"MaxCapacity\"|\"CurrentCapacity\"|\"IsCharging\"|\"ChemicalWeightedRa\"" | head -n 15 || true
	'
fi

echo ""
echo "[OpenPhone] Done."
