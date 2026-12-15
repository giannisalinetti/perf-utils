# perf-utils

A container image with performance analysis and troubleshooting tools, for hosts
where you cannot or do not want to install packages: Fedora CoreOS, RHEL CoreOS
and other immutable or locked-down systems.

The image is built on the latest Fedora release and is available at
`quay.io/gbsalinetti/perf-utils`.

> **Warning:** some tools (strace, for example) can noticeably slow down the
> processes they observe, and the container runs privileged with access to the
> host file system. Be careful on production systems.

## What is inside

| Area | Tools |
|---|---|
| Profiling and tracing | perf, flamegraph, strace, ltrace, valgrind, elfutils |
| eBPF | bpftrace, bpftool, bpftop, libbpf-tools |
| System monitoring | pcp, sysstat, htop, iotop, nmon, glances, lsof, numactl |
| Network | iproute, tc, ethtool, iw, iperf3, tcpdump, iptraf-ng, iftop, net-tools, dig, iptables, nftables, ab |
| Storage | fio, hdparm, lvm2, nvme-cli, warp (S3) |
| Hardware | dmidecode, pciutils |

The eBPF tools from `libbpf-tools` carry a `bpf-` prefix: `bpf-opensnoop`,
`bpf-biolatency`, `bpf-execsnoop` and so on. They need no kernel headers, only a
kernel with BTF (`/sys/kernel/btf/vmlinux` must exist on the host).

## Running it

### On a host
```
$ sudo podman run -it --rm --pull=newer \
  --privileged --network=host --pid=host \
  -v /lib/modules:/lib/modules:ro -v /:/mnt/rootdir \
  quay.io/gbsalinetti/perf-utils
```

The [perf-utils](perf-utils) script runs a similar command with podman or docker:
```
$ sudo ./perf-utils
```

The host file system is available under `/mnt/rootdir`.

### On OpenShift or Kubernetes
No manifest is needed. The host file system is available under `/host`:
```
$ oc debug node/<node> --image=quay.io/gbsalinetti/perf-utils
$ kubectl debug node/<node> -it --profile=sysadmin --image=quay.io/gbsalinetti/perf-utils
```

For a pod that outlives your session, use the Helm chart. It needs
**cluster-admin** privileges:
```
$ helm install ./helm/perf-utils --set nodeName=master-0 --generate-name
$ oc exec -it master-0-perfutils -- /bin/bash
```

## Recipes

### CPU flame graph
Sample all CPUs for 30 seconds and write the graph to the host:
```
# perf record -F 99 -a -g -o /tmp/perf.data -- sleep 30
# perf script -i /tmp/perf.data | stackcollapse-perf.pl | flamegraph.pl > /mnt/rootdir/var/tmp/cpu.svg
```

### eBPF tracing
```
# bpf-biolatency 10 1     # block I/O latency histogram over 10 seconds
# bpf-opensnoop           # files being opened, system-wide
# bpf-execsnoop           # new processes
# bpftop                  # running eBPF programs and their cost
```

### Performance Co-Pilot
The container has no init system, so start `pmcd` by hand:
```
# /pmcd_service.sh start
# pcp atop
# /pmcd_service.sh stop
```

### Storage latency for etcd
Fio is a tool to benchmark storage IOPS and can be useful to evaluate disk 
performances with etcd.
This example shows a write/sync test on an RHCOS system. The directory 
used is the /var/tmp of the system (which is writable) mounted in the 
`/mnt/rootdir/var/tmp` folder in the container:
```
# fio --rw=write --ioengine=sync --fdatasync=1 \
--directory=/mnt/rootdir/var/tmp --size=22m --bs=2300 --name=fiotest
```

The output shows sync percentiles in usecs. One of the main etcd best practices is to 
ensure that the `wal_fsync_duration_seconds` 99th percentile must be under
10ms. This means that etcd should take less than 10ms to write to the wal file,
including both `write` and `fdatasync` syscalls. 

The fio command example above simulates the sequential writes of etcd 
(`--rw=write`) followed by fdatasync (`--fdatasync=1`). The size value is an
approximation of an etcd write to the wal file.
Update the size according to the average write value of your cluster (write
syscall returns the written bytes in ssize_t format). The following example
uses strace to track down writes to wal files.
```
# strace -p <etcd_pid> -f -e write,fdatasync -yy 2>&1 | grep '\.wal'
```

The output of the fsync/fdatasync from the fio command should be under 10000 usecs.

If the system is already running a consistent workload (like an etcd instance) 
the output of the fsyncs will be greater.

To run the same benchmark as a Job on a cluster node, set `nodeName` in
[fio_job.yaml](openshift-examples/fio_job.yaml), then:
```
$ oc adm policy add-scc-to-user privileged -z default
$ oc apply -f openshift-examples/fio_job.yaml
$ oc logs job/fio-sample
```

The Job writes to `/var/tmp` on the node. If etcd is on a dedicated disk, change
`--directory` to a path on that disk.

## Building
```
$ make build
$ make test
$ make test-privileged    # uses sudo: checks perf, eBPF and host access on this machine
```

To try the wrapper script with a local build:
```
$ sudo PERF_UTILS_IMAGE=localhost/perf-utils ./perf-utils
```

GitHub Actions builds and tests the image for amd64 and arm64 on every change and
once a month. Publishing to Quay is off by default. To enable it, set the
repository variable `PUBLISH` to `true` and add the secrets `QUAY_USERNAME` and
`QUAY_PASSWORD` (a robot account with write access).

## Maintainer
Gianni Salinetti <gsalinet@redhat.com>
