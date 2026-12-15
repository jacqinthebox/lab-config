.PHONY: render-build build-controllers build-providers build-configs build-apps \
	flux-build-controllers flux-build-providers flux-build-configs flux-build-apps \
	reconcile reconcile-controllers reconcile-providers reconcile-configs reconcile-apps \
	annotate annotate-controllers annotate-providers annotate-configs annotate-apps

# Render each Flux layer. Fails if a layer is broken.
render-build:
	kustomize build gitops/overlays/common/controllers > /dev/null
	kustomize build gitops/overlays/common/providers/azure > /dev/null
	kustomize build gitops/overlays/common/configs/azure > /dev/null
	kustomize build gitops/overlays/aks-lab-dev-we-01/apps > /dev/null

build-controllers:
	kustomize build gitops/overlays/common/controllers

build-providers:
	kustomize build gitops/overlays/common/providers/azure

build-configs:
	kustomize build gitops/overlays/common/configs/azure

build-apps:
	kustomize build gitops/overlays/aks-lab-dev-we-01/apps

# Render a layer as Flux does, with the post-build values from the cluster.
flux-build-controllers:
	flux build kustomization gitops-controllers -n flux-system --path gitops/overlays/common/controllers

flux-build-providers:
	flux build kustomization gitops-providers -n flux-system --path gitops/overlays/common/providers/azure

flux-build-configs:
	flux build kustomization gitops-configs -n flux-system --path gitops/overlays/common/configs/azure

flux-build-apps:
	flux build kustomization gitops-apps -n flux-system --path gitops/overlays/aks-lab-dev-we-01/apps

# Fetch the latest commit now instead of waiting.
reconcile:
	flux reconcile source git gitops -n flux-system

# Apply one layer now, also without a new commit.
reconcile-controllers:
	flux reconcile kustomization gitops-controllers -n flux-system --with-source

reconcile-providers:
	flux reconcile kustomization gitops-providers -n flux-system --with-source

reconcile-configs:
	flux reconcile kustomization gitops-configs -n flux-system --with-source

reconcile-apps:
	flux reconcile kustomization gitops-apps -n flux-system --with-source


# The same with kubectl: a new timestamp makes Flux reconcile at once.
annotate:
	kubectl annotate --overwrite -n flux-system gitrepository/gitops reconcile.fluxcd.io/requestedAt="$$(date +%s)"

annotate-controllers:
	kubectl annotate --overwrite -n flux-system kustomization/gitops-controllers reconcile.fluxcd.io/requestedAt="$$(date +%s)"

annotate-providers:
	kubectl annotate --overwrite -n flux-system kustomization/gitops-providers reconcile.fluxcd.io/requestedAt="$$(date +%s)"

annotate-configs:
	kubectl annotate --overwrite -n flux-system kustomization/gitops-configs reconcile.fluxcd.io/requestedAt="$$(date +%s)"

annotate-apps:
	kubectl annotate --overwrite -n flux-system kustomization/gitops-apps reconcile.fluxcd.io/requestedAt="$$(date +%s)"
