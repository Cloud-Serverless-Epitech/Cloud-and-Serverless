# Cloud-and-Serverless

## Setup

Every commit and tag must be signed (GPG or SSH). Once per clone, enable the hook that checks your signing config:

```sh
git config core.hooksPath .githooks
```

`main` is protected: work on a branch and merge through a pull request (1 approval, signed commits only).

## Contributing

- Pull requests to `main` run Terraform formatting, validation, signed-commit checks, and dev/prd plans for `infra/foundation`.
- Plans use the `dev-plan` and `prd-plan` GitHub environments and read-only planner service accounts. Fork pull requests do not receive GCP plan credentials.
- A signed `v*` tag on a commit reachable from `main` applies `infra/foundation` to dev, then prd. The prd deployment requires an environment approval.
- To destroy an environment, run the `Terraform Destroy` workflow from `main`, choose `dev` or `prd`, and enter the matching `DESTROY-dev` or `DESTROY-prd` confirmation.
