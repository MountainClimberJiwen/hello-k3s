IMAGE   ?= hello-k3s:0.1.0
PROFILE ?= k3s
CONTEXT ?= colima-k3s
KUBECTL := kubectl --context $(CONTEXT)

.PHONY: build deploy test clean

# Build straight into the k8s.io namespace of the VM's containerd, which k3s uses.
build:
	colima nerdctl -p $(PROFILE) -- --namespace k8s.io build -t $(IMAGE) .

deploy:
	$(KUBECTL) apply -f k8s.yaml
	$(KUBECTL) rollout status deploy/hello --timeout=120s

test:
	$(KUBECTL) run hello-check --rm -i --restart=Never --image=busybox:1.37 -- \
		wget -qO- http://hello:8088/healthz
	curl -fsS http://localhost:8088/healthz

clean:
	$(KUBECTL) delete -f k8s.yaml --ignore-not-found
