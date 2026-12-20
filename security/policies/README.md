# Admission policies

These Kyverno policies form the Kubernetes admission layer for TrustIssues.

- require-nonroot rejects a Pod whose workload security context does not explicitly require a non-root process.
- require-signed-images verifies the release identity from GitHub Actions using Sigstore keyless signing, then pins the image digest before the Pod starts.

The policies are scoped to the trustissues namespace. Apply them after the workload manifests include the matching security contexts and the release workflow publishes signed images. A rejected admission is evidence that the cluster stopped a configuration or supply-chain violation before execution.

## Review

Use kubectl apply --dry-run=server -f security/policies/ to validate against a live cluster.

Use kubectl get clusterpolicy trustissues-require-nonroot trustissues-require-signed-images to inspect enforcement status.
