#!/bin/bash
# shellcheck disable=SC2329  # functions are invoked indirectly by check/trace
# Run inside a privileged container with host network and PID namespaces:
# check the features that need root on the host. Use "make test-privileged".
rc=0
tmp=$(mktemp -d)
hostdir=/mnt/rootdir/var/tmp

check() {
    local name=$1; shift
    if "$@" > "$tmp/log" 2>&1; then
        echo "ok      $name"
    else
        echo "FAILED  $name"
        tail -n 8 "$tmp/log" | sed 's/^/          /'
        rc=1
    fi
}

# Run a tracer for some seconds while generating activity, then look for a
# pattern in its output.
trace() {
    local pattern=$1 activity=$2; shift 2
    timeout -s INT -k 5 6 "$@" > "$tmp/trace" 2>&1 &
    local pid=$!
    sleep 3
    $activity
    wait "$pid"
    grep -E -m1 "$pattern" "$tmp/trace" || { tail -n 8 "$tmp/trace"; return 1; }
}

open_file()   { cat "$tmp/perfutils-marker" > /dev/null; }
run_process() { /usr/bin/uname > /dev/null; }
ping_lo()     { python3 -c 'import socket; socket.socket(socket.AF_INET, socket.SOCK_DGRAM).sendto(b"x", ("127.0.0.1", 9))'; }
disk_io()     { dd if=/dev/zero of="$hostdir/perfutils-dd" bs=1M count=8 oflag=direct 2> /dev/null; rm -f "$hostdir/perfutils-dd"; }

flame_graph() {
    perf record -F 99 -a -g -o "$tmp/perf.data" -- sleep 3 &&
    perf script -i "$tmp/perf.data" > "$tmp/script" &&
    stackcollapse-perf.pl "$tmp/script" > "$tmp/folded" &&
    [ -s "$tmp/folded" ] &&
    flamegraph.pl "$tmp/folded" > "$tmp/cpu.svg" &&
    grep -q '<title>' "$tmp/cpu.svg"
}

fio_host() {
    fio --name=check --ioengine=sync --fdatasync=1 --rw=write --bs=2300 \
        --size=1m --directory="$hostdir" --unlink=1
}

touch "$tmp/perfutils-marker"
echo "host kernel: $(uname -r)"
echo "lockdown:    $(cat /sys/kernel/security/lockdown 2> /dev/null || echo unknown)"

check "kernel BTF"               test -r /sys/kernel/btf/vmlinux
check "debugfs mounted"          mountpoint -q /sys/kernel/debug
check "host PID namespace"       test "$(cat /proc/2/comm)" = kthreadd
check "system-wide flame graph"  flame_graph
check "bpftrace"                 trace perfutils-marker open_file bpftrace -e 'tracepoint:syscalls:sys_enter_openat { printf("%s\n", str(args.filename)); }'
check "bpf-opensnoop"            trace perfutils-marker open_file bpf-opensnoop
check "bpf-execsnoop"            trace uname run_process bpf-execsnoop
check "bpf-biolatency"           trace '\|\*' disk_io bpf-biolatency
check "bpftool"                  bpftool prog show
check "strace"                   strace -f -o "$tmp/strace" true
check "tcpdump"                  trace '127\.0\.0\.1' ping_lo tcpdump -l -n -i lo udp port 9
check "iotop"                    iotop -b -n 1
check "nftables"                 nft list ruleset
check "dmidecode"                dmidecode -t system
check "fio on host disk"         fio_host

rm -rf "$tmp"
[ $rc -eq 0 ] && echo "privileged test passed"
exit $rc
