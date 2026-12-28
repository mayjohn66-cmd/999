#!/bin/bash
# v6.9 시험을 한꺼번에 돌린다 (한 번에 3개씩).  bash tests/run_v5.sh [갈래 …]
# 갈래를 적지 않으면 전부: rules assets fingers sim-fast sim-busy sim-calm walk throw coins …
# GODOT=godot 실행 파일을 바꿀 때 쓴다. HOME은 임시 폴더라서 내 저장 파일은 건드리지 않는다.
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-godot}
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
ALL="flock colors charge ultimate talk mods toast whistle sky helpers feeders refill tools manners friends spec_walk spec_throw first throw bread ending neighbors snack coins looks skip load title phone walk street rules assets fingers sim-fast sim-busy sim-calm"

one() {
	local home; home=$(mktemp -d -p "$OUT")
	local script=tests/v5_plaza.gd args=("--" "$1") ok=V5_PLAZA_OK
	case $1 in
		rules) script=tests/v5_rules.gd args=() ok=V5_RULES_OK ;;
		assets) script=tests/v5_assets.gd args=() ok=V5_ASSETS_OK ;;
		fingers) script=tests/juice_fingers.gd args=() ok=JUICE_FINGERS_OK ;;
		sim-*) script=tools/balance_sim.gd args=("--" "${1#sim-}") ok=BALANCE_SIM_OK ;;
	esac
	local began=$SECONDS log="$OUT/$1.log"
	HOME=$home timeout 170 "$GODOT" --headless --fixed-fps 60 --path . -s "res://$script" "${args[@]}" </dev/null >"$log" 2>&1
	local state=통과
	grep -q "^$ok" "$log" || state=실패
	grep -q "SCRIPT ERROR\|Parse Error\|Assertion failed" "$log" && state=실패
	printf '%s  %-10s %3d초  %s\n' "$state" "$1" $((SECONDS-began)) "$(grep -m1 "개 확인\|: 평균 " "$log")"
	if [ $state = 실패 ]; then
		grep "FAIL: \|SCRIPT ERROR\|Parse Error\|Assertion\|   at: " "$log" | awk '!seen[$0]++' | head -14 | cut -c1-230 | sed 's/^/        /'
		touch "$OUT/failed"
	fi
}

for name in ${*:-$ALL}; do
	while [ "$(jobs -rp | wc -l)" -ge "${JOBS:-3}" ]; do sleep .2; done
	one "$name" &
done
wait
[ -e "$OUT/failed" ] && { echo "V5_FAIL"; exit 1; }
echo "V5_ALL_OK"
