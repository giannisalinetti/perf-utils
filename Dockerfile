FROM docker.io/library/fedora:latest

LABEL org.opencontainers.image.title="perf-utils" \
      org.opencontainers.image.description="Performance analysis and troubleshooting tools" \
      org.opencontainers.image.authors="Gianni Salinetti <gsalinet@redhat.com>" \
      org.opencontainers.image.source="https://github.com/giannisalinetti/perf-utils"

# Performance and troubleshooting tools, grouped by purpose:
# profiling and tracing, eBPF, system monitoring, network, storage, general
RUN dnf upgrade -y --refresh && \
    dnf install -y --setopt=install_weak_deps=False \
        perf flamegraph flamegraph-stackcollapse flamegraph-stackcollapse-perf \
        strace ltrace valgrind elfutils \
        bpftrace bpftool bpftop libbpf-tools \
        pcp pcp-system-tools pcp-atop pcp-pmda-trace sysstat htop iotop-c nmon glances \
        lsof procps-ng numactl \
        iproute iproute-tc ethtool iw iperf3 tcpdump iptraf-ng iftop net-tools \
        bind-utils iptables-nft nftables httpd-tools wget \
        fio hdparm lvm2 nvme-cli \
        dmidecode pciutils openssl man-db python3 && \
    dnf clean all

# MinIO warp (S3 benchmark) is not packaged in Fedora.
# When bumping the version, update both checksums.
ARG WARP_VERSION=1.8.2
ARG WARP_SHA256_AMD64=fc7661a6b952800fbc8422cf0f72ae82726f82aa80065d15f50125f8bf5ca5fa
ARG WARP_SHA256_ARM64=eac81b9dc74c9dcc00daf15c0c04200d1a668614dda936307886b9b966629fd2
RUN case "$(uname -m)" in \
        x86_64)  arch=amd64; sum="${WARP_SHA256_AMD64}" ;; \
        aarch64) arch=arm64; sum="${WARP_SHA256_ARM64}" ;; \
        *) echo "unsupported architecture: $(uname -m)" >&2; exit 1 ;; \
    esac && \
    curl -fsSL -o /usr/local/bin/warp \
        "https://dl.min.io/aistor/warp/release/linux-${arch}/archive/warp.v${WARP_VERSION}" && \
    echo "${sum}  /usr/local/bin/warp" | sha256sum -c - && \
    chmod 0755 /usr/local/bin/warp

COPY --chmod=0755 entrypoint.sh pmcd_service.sh /

ENTRYPOINT ["/entrypoint.sh"]
CMD ["/bin/bash"]
