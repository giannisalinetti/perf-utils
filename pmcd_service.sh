#!/bin/bash
# Start or stop pmcd (Performance Co-Pilot daemon) without an init system

pmcd_rc=/usr/libexec/pcp/lib/pmcd

case "$1" in
    start)
        # With --pid=host this also detects a pmcd running on the host
        if pidof pmcd > /dev/null; then
            echo "pmcd is already running"
            exit 0
        fi
        mkdir -p /run/pcp
        exec "$pmcd_rc" start
        ;;
    stop)
        exec "$pmcd_rc" stop
        ;;
    -h|--help)
        echo "Usage: $(basename "$0") start|stop"
        ;;
    *)
        echo "Usage: $(basename "$0") start|stop" >&2
        exit 1
        ;;
esac
