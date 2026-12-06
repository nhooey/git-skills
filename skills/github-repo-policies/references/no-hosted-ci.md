# No hosted CI (team stance)

Repositories commit no hosted CI configuration: no `.github/workflows/`, no `garnix.yaml`, and no CircleCI/Travis/Buildkite config.

- **Tests as flake checks:** put tests, lint, and formatting in the flake's `checks` and run `nix flake check` locally before every push and before opening a PR.
- **Manual release verification:** test published packages or releases end to end locally.
- **Expected PR state:** zero check runs on a PR is normal—do not wait for CI or report missing checks as a fault, and omit `required_status_checks` from the default-branch ruleset.
- **Migration audit:** if an existing repo has hosted CI files, move their checks into the flake first, then remove the CI files in a separate PR.
- **Exemption:** repositories whose purpose is benchmarking or testing hosted CI itself (such as `nhooey/nix-github-actions-cache-bench`) keep their workflows while still running flake checks locally.
