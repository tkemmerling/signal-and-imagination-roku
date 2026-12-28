# Workspace safety

Run these commands from the project root with Python 3.12. They need no installation, network, device, cloud access or credentials. Use a trusted copy of the source. The checker reads local files and Git metadata and never repairs a finding.

| Command | Use | Scope |
| --- | --- | --- |
| `python -I -B -S scripts/check-workspace.py` | Extracted ZIP or checkout | Inspect source paths, links and package inputs without Git. |
| `python -I -B -S scripts/check-workspace.py --repository` | Contributor checkout, including forks | Also check the Git root, index entries and effective ignore rules. |
| `python -I -B -S scripts/check-workspace.py --operator` | Designated independent checkout | Also require a standalone Git directory, one worktree and a single origin targeting the published upstream for fetch and push. |

Use the operator check before publishing from the designated checkout. The normal [offline checks](../README.md#local-checks) run the portable check and 36 simulated tests. Run the tests separately with `python -I -B -S scripts/test-workspace.py -v`. Tests use disposable files and simulate Git responses and filesystem link attributes.

## Responding to findings

- Exit 0 means the requested checks passed. Exit 1 means a violation or incomplete verification. Invalid command arguments return 2.
- For a path violation, inspect changed project paths and Markdown links. Keep source dependencies inside this tree. Use configuration for operator-selected media and installed tools.
- For linked inputs, preserve the originals. Review the package list and use independent copies of approved files.
- For private files, inspect the staged names and ignore rules privately. Follow the [security guide](../SECURITY.md) for exposed credentials.
- For Git errors, check tool availability, worktree registrations, object storage, environment overrides and both remote destinations. Avoid deleting worktrees or changing shared metadata. Prefer a fresh independent checkout in an unused directory after approval.
- Report skipped checks separately. Keep local paths, secrets and raw diagnostic output out of shared reports.

## Limits

The path scan checks common quoted source literals and inline Markdown links using the containing directory as the reference point. Review dynamically assembled paths, environment lookups and runtime configuration manually. The scan does not validate arbitrary program behavior, inspect Git history or verify remote ownership online.

Ignored tool and private directories are excluded from recursive inspection. The repository check examines indexed names and modes, including forcibly added files. It complements the CI secret scan and manual review of the complete diff. A passing check does not authorize a push or any live operation.
