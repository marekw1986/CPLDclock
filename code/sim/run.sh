#!/bin/bash
# Runs the clock testbench in ISim (ISE 14.7). Usage: code/sim/run.sh [test numbers, default 1-6]
# Needs unprivileged user namespaces; build files go to a temporary folder.
#
# This simulates the VHDL source, not the fitted CPLD. It does not model the
# chip's power-up state or delays, so it cannot catch wrong power-up values
# (it passes with or without the ShiftRegister start value in PushButton.vhd).
ISE=${ISE:-/opt/Xilinx/14.7/ISE_DS}
if [ -z "$CLOCK_TB_NS" ]; then
	# Private mount namespace: the gcc swap below is invisible to the rest of the system.
	CLOCK_TB_NS=1 exec unshare -Urm bash "$(readlink -f "$0")" "$@"
fi
tests=${*:-1 2 3 4 5 6}
set --   # settings64.sh would read our arguments
code=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
cd "$tmp" || exit 1

# ISim calls /usr/bin/gcc directly, and GCC 14 rejects the C code it generates.
gcc=$(readlink -f /usr/bin/gcc)
cp -L "$gcc" realgcc
printf '#!/bin/sh\nexport GCC_EXEC_PREFIX=/usr/lib/gcc/\nexec "%s/realgcc" -std=gnu89 -fpermissive -w "$@"\n' "$tmp" > gccwrap
chmod +x gccwrap
mount --bind gccwrap "$gcc" || exit 1
source "$ISE/settings64.sh" >/dev/null 2>&1

# FDivCnt has no start value in the source, so give the simulator one.
sed "s/signal FDivCnt : unsigned (14 downto 0);/signal FDivCnt : unsigned (14 downto 0) := (others => '0');/" \
	"$code/FDivider.vhd" > FDivider.vhd
printf 'run all\nquit\n' > run.tcl

run() {
	mkdir "$1" && cd "$1" || return 1
	echo 'vhdl work "../FDivider.vhd"' > p.prj
	for f in dcf77_rx PushButton bcdcnt60_ld bcdcnt24_ld decconv clock sim/clock_tb; do
		echo "vhdl work \"$code/$f.vhd\"" >> p.prj
	done
	fuse -prj p.prj -o tb.exe work.clock_tb -generic_top "TEST=$1" > fuse.log 2>&1 || { cat fuse.log; return 1; }
	./tb.exe -tclbatch ../run.tcl > run.log 2>&1
	grep -E 'PASS|FAIL|DONE|lasts|minus|reads' run.log
	grep -q 'DONE, failures: 0' run.log
}

pids=()
for t in $tests; do run "$t" > "out$t" 2>&1 & pids+=($!); done
rc=0
for p in "${pids[@]}"; do wait "$p" || rc=1; done
for t in $tests; do echo "== test $t"; cat "out$t"; done
[ $rc = 0 ] && echo "All passed" || echo "FAILED"
exit $rc
