#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
xcrun swiftc Sources/LidGuard.swift Tests/guard.swift -o build/check-guard
dir="$(mktemp -d)"
trap 'rm -rf "$dir"' EXIT
check="$PWD/build/check-guard"
cd "$dir"
cat > fake-power <<'SH'
#!/bin/sh
case "$*" in
"-g") echo " SleepDisabled   $(cat state)";;
"-g batt") echo "Now drawing from '$(cat power) Power'";;
"-a disablesleep "*) echo "$3" > state; echo "$3" >> events;;
*) exit 1;;
esac
SH
chmod +x fake-power
function simulate {
    "$check" "$1" | sed 's|/usr/bin/pmset|./fake-power|g; s|/bin/sleep 3|/bin/sleep 0.2|g' > run.sh
    test -s run.sh && grep -q 'fake-power' run.sh && ! grep -q pmset run.sh || exit 1
    /bin/sh run.sh
}
echo 0 > state
echo AC > power
sleep 15 & lease=$!
simulate "$lease"
test "$(cat state)" = 1
kill "$lease"
sleep 0.5
test "$(cat state)" = 0
simulate "$$"
echo Battery > power
sleep 0.5
test "$(cat state)" = 0
if simulate "$$"; then exit 1; else test "$?" = 21; fi
echo AC > power
echo 1 > state
if simulate "$$"; then exit 1; else test "$?" = 22; fi
test "$(cat state)" = 1
test "$(tr -d '\n' < events)" = 1010
echo "PASS simulated power loss, lease termination, battery and preexisting setting"
echo 0 > state
dir="$PWD"
cd "$(dirname "$check")/.."
sed -e "s|/usr/bin/pmset|$dir/fake-power|g" -e 's|/bin/sleep 3|/bin/sleep 0.2|g;s/ with administrator privileges//g' Sources/LidGuard.swift > "$dir/MockGuard.swift"
sed -i '' "2i\\
cd '$dir'
" "$dir/fake-power"
if grep -Eq 'pmset|administrator privileges' "$dir/MockGuard.swift"; then exit 1; fi
xcrun swiftc "$dir/MockGuard.swift" Tests/Lease.swift -o "$dir/check-lease"
"$dir/check-lease"
