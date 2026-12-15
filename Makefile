APP_NAME=perf-utils
REGISTRY=quay.io
NAMESPACE=gbsalinetti

.PHONY: build test test-privileged tag push

# --pull=always: never build on a stale cached fedora:latest
build:
	podman build --pull=always -t $(APP_NAME) .

test:
	podman run --rm --security-opt label=disable \
		-v ./tests/smoke.sh:/smoke.sh:ro $(APP_NAME) /smoke.sh

# Copies the image to root's storage and runs it privileged on this host
test-privileged:
	podman save $(APP_NAME) | sudo podman load
	sudo podman run --rm --privileged --network=host --pid=host \
		-v /lib/modules:/lib/modules:ro -v /:/mnt/rootdir \
		-v ./tests/privileged.sh:/privileged.sh:ro \
		localhost/$(APP_NAME) /privileged.sh

tag:
	podman tag $(APP_NAME) $(REGISTRY)/$(NAMESPACE)/$(APP_NAME):latest

push:
	podman push $(REGISTRY)/$(NAMESPACE)/$(APP_NAME):latest
