#!/bin/bash
# Run inside the image: check that the expected tools are installed and start.
rc=0
PATH=$PATH:/usr/libexec/pcp/bin

for tool in \
    perf flamegraph.pl stackcollapse-perf.pl strace ltrace valgrind eu-stack \
    bpftrace bpftool bpftop bpf-opensnoop bpf-biolatency bpf-execsnoop \
    pmstat pcp pcp-atop pmrep sar iostat htop iotop nmon glances lsof ps numactl \
    ip tc ethtool iw iperf3 tcpdump iptraf-ng iftop netstat dig iptables nft ab wget \
    fio hdparm lvs nvme warp dmidecode lspci openssl man python3
do
    command -v "$tool" > /dev/null || { echo "MISSING: $tool"; rc=1; }
done

for cmd in "perf --version" "bpftrace --version" "bpftool version" "strace -V" \
    "fio --version" "warp --version" "pmstat --version" "bpf-opensnoop --version"
do
    $cmd > /dev/null 2>&1 || { echo "FAILED: $cmd"; rc=1; }
done

if /pmcd_service.sh start > /dev/null 2>&1 && pmprobe -h localhost kernel.all.load > /dev/null; then
    /pmcd_service.sh stop > /dev/null 2>&1
else
    echo "FAILED: pmcd"
    rc=1
fi

[ $rc -eq 0 ] && echo "smoke test passed"
exit $rc
