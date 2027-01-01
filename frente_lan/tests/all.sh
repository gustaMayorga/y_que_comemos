#!/usr/bin/env bash
# Corre todo (~2 min). Uso: GODOT=/ruta/a/godot tests/all.sh
cd "$(dirname "$0")/.." || exit 1
export GODOT="${GODOT:-godot}"
t=$(mktemp -d); rc=0
python3 tests/check_specs.py || rc=1
"$GODOT" --headless --path . --import >"$t/import" 2>&1
if grep -q "SCRIPT ERROR" "$t/import"; then grep -A2 "SCRIPT ERROR" "$t/import"; exit 1; fi
"$GODOT" --headless --path . -s tests/run_tests.gd || rc=1
run() { "${@:2}" >"$t/$1" 2>&1 || touch "$t/$1.fail"; }
run touch "$GODOT" --headless --path . -s tests/touch_test.gd -- --auto --local --room=49 --wait=0.5 --map=0
# de a pocos escenarios a la vez: saturar la CPU falsea los resultados
r=0; for n in sala caida tarde; do r=$((r+1)); (run $n env ROOM=$r python3 tests/lan_test.py $n) & sleep 0.2; done; wait
(run solo0 env ROOM=4 MAP=0 python3 tests/lan_test.py solo) & sleep 0.2; (run solo1 env ROOM=5 MAP=1 python3 tests/lan_test.py solo) &
(run vehiculos env ROOM=10 python3 tests/lan_test.py vehiculos) & wait
for n in touch sala caida tarde solo0 solo1 vehiculos; do echo "== $n"; grep -E "ok  |FALLA |ms/paso|SCRIPT ERROR" "$t/$n"; [ -e "$t/$n.fail" ] && { echo "!! $n falló"; rc=1; }; done
rm -rf "$t"; [ $rc = 0 ] && echo "TODO OK"; exit $rc
