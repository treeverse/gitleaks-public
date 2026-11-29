# gitleaks-public

Org-wide gitleaks check for every public treeverse repo: gitleaks' default
secret rules plus `email-address` and `customer-name` rules. Enforced by an org ruleset, so no
workflow is added to the public repos and new public repos are covered
automatically.

## What a PR sees

The check scans only the commits in the PR (added or changed lines). Existing
content is flagged only when a PR adds or changes that line.

On a finding, either remove the value or allow it in the PR's repo:

- **One occurrence:** add the fingerprint printed by the check to `.gitleaksignore`
  (`commit:file:rule:line`), same as for secrets today.
- **By value or path:** add an allowlist to the repo's `.gitleaks.toml`:

  ```toml
  [extend]
  useDefault = true

  [[allowlists]]
  targetRules = ["email-address"]
  regexes = ['''^support@treeverse\.io$''']
  ```

Each repo keeps its own allowlists; this repo holds rules only. If a repo has a
`.gitleaks.toml`, the check extends it, so its existing rules and allowlists apply.
## Customer names

Names come from the org secret `GITLEAKS_CUSTOMER_NAMES`, synced from the private
`treeverse/gitleaks-private` repo. Each list line matches as a whole phrase,
case-insensitive, whole words only; words may be joined by whitespace, `-` or `_`. `-` and `_`
are separators: for a listed `Acme`, `acme`, `acme-prod`, `acme_prod` and
`s3://acme-lakefs` alert; `acme64` and `xacme` don't.

- The check never prints a matched name, only file and line.
- If the secret is missing, the check fails.
- **Fork PRs skip this rule** (a notice says so): results would let anyone test
  names against the list. Secrets and emails are still checked. Names merged
  through forks are caught by the private full scan in `gitleaks-private`.
- Never write a real customer name in this repo, its PRs or issues; use
  placeholders like `Acme`.

**To allow a customer-name finding, use `.gitleaksignore`.** The fingerprint
holds no name. Avoid a `customer-name` allowlist in `.gitleaks.toml`: the repo is
public, so the regex would publish the name it allows.

Allowlisted in the email rule for everyone: `example.com`, GitHub noreply,
`git@...` remotes, `@2x` image names.

## Layout

- `.github/workflows/gitleaks.yml` — the required workflow.
- `.github/workflows/full-scan.yml` — manual full-history report over all public
  repos (secrets and emails; customer names run from `gitleaks-private`).
- `rules/email.toml` — the email rule.
- `scripts/names-rule.py` — builds the `customer-name` rule from the secret.
- `scripts/scan.sh` — builds the config and runs gitleaks.

## Org setup

Org ruleset (Settings → Rules → Rulesets → New branch ruleset):

- Target: public repositories, default branch.
- Rule "Require workflows to pass before merging":
  `treeverse/gitleaks-public`, `.github/workflows/gitleaks.yml`, ref `main`.
- Evaluate mode first, then Active.

## Local run

```sh
export CUSTOMER_NAMES="$(cat ../gitleaks-private/customer-names.txt)"
GITLEAKS_BIN=gitleaks scripts/scan.sh /path/to/repo            # full history
GITLEAKS_BIN=gitleaks scripts/scan.sh /path/to/repo main..HEAD # range
```
