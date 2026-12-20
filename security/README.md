# TrustIssues security controls

This directory contains the controls that make the lab a security project instead of a plain container demo.

## Supply-chain control

The Security Gate workflow generates a CycloneDX Software Bill of Materials (SBOM) for the application source and runs Trivy against it. The signed-release workflow is tag-driven. It builds the three services with Docker Buildx, publishes immutable tags to GHCR, creates an SBOM for each image, signs each image with Cosign keyless signing through Sigstore, and attaches the SBOM as an attestation.

The release identity is tied to this repository's GitHub Actions workflow. Kubernetes can verify that identity before admission.

## Policy-as-code control

Kyverno policies in policies/ enforce two deployment rules in the trustissues namespace.

1. Every workload must declare a non-root security context.
2. Every TrustIssues image must be signed and digest-pinned before it starts.

## Evidence boundary

The repository contains the implementation and verification steps. A passed GitHub Actions run, registry digest and Kyverno admission event must be captured after the GitHub account runner is available. The current account reports a billing lock for hosted runners, so those three remote results are intentionally not claimed as passed.
