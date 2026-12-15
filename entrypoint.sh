#!/bin/bash
set -e -o pipefail

echo -e "                    ________           ________________"       
echo -e "_______________________  __/    ____  ___  /___(_)__  /"_______
echo -e "___  __ \  _ \_  ___/_  /________  / / /  __/_  /__  /__  ___/"
echo -e "__  /_/ /  __/  /   _  __//_____/ /_/ // /_ _  / _  / _(__  )" 
echo -e "_  .___/\___//_/    /_/         \__,_/ \__/ /_/  /_/  /____/"  
echo -e "/_/\n"                                                           
echo -e "### Performance analysis and troubleshooting tools collection ###\n" 

# Mount kernel debugfs (needed by some tracing tools). Not fatal: the other tools
# still work when the container is not privileged.
if ! mountpoint -q /sys/kernel/debug; then
    mount -t debugfs none /sys/kernel/debug 2>/dev/null || \
        echo "warning: cannot mount debugfs, some tracing tools may not work" >&2
fi

exec "$@"
