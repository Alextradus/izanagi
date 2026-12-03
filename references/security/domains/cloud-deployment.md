# Domain: cloud-deployment

## When it applies

The repository holds infrastructure as code (Terraform, CloudFormation, Pulumi), container images, Kubernetes manifests, serverless configuration or IAM policies, or the code reads the cloud's metadata or identity. A setting that lives outside the repository is `to validate`, not assumed.

## Classes

- `workload-identity-overreach` **Workload identity overreach.** A function, a container or a CI role gets IAM permissions far beyond what its code calls, such as `*` on an action or a resource.
- `cross-account-role` **Cross-account role confusion.** A role trust policy lets another account, any principal of a provider, or a CI identity of any repository assume it.
- `public-management-plane` **Management interface exposed.** A database, an admin panel, a metrics endpoint or a debug port is reachable from the internet in the declared network rules.
- `metadata-reachability` **Instance metadata reachable.** User-controlled fetches can reach the cloud metadata service or internal-only services from the workload.
- `privileged-container` **Privileged container.** A container runs as root with host mounts, host network, added capabilities or `privileged: true` that its job does not need.
- `secret-in-config` **Secret in deployment configuration.** A secret is written in a manifest, an environment block, an image layer or a Terraform state the repository tracks.
- `public-storage-policy` **Storage policy too open.** A bucket or blob container policy allows public read or write, or signed URLs without expiry.
