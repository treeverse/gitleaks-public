#!/usr/bin/env bash
# Usage: CUSTOMER_NAMES=... scan.sh <repo-dir> [git-log-range]
# Default gitleaks rules + email and customer-name rules, plus the scanned
# repo's own .gitleaks.toml and .gitleaksignore. No range scans full history.
# SKIP_NAMES=1: no customer-name rule. ONLY_NAMES=1: only that rule.
#
# SECURITY: <repo-dir> may be untrusted fork code next to a secret.
# Never execute or source anything from it in this script or its job.
set -euo pipefail

src="$(cd "$1" && pwd)"
range="${2:-}"
here="$(cd "$(dirname "$0")/.." && pwd)"
gitleaks="${GITLEAKS_BIN:-gitleaks}"
work="$(mktemp -d)"
cfg="$work/gitleaks.toml"
report="$work/report.json"

names_rule=""
if [ "${SKIP_NAMES:-}" = "1" ]; then
  echo "::notice::Customer-name check skipped (fork PR or public full scan)."
# Fail closed: a missing list must not silently pass.
elif ! names_rule="$(python3 "$here/scripts/names-rule.py")"; then
  echo "::error::Customer names list is missing (secret GITLEAKS_CUSTOMER_NAMES)."
  exit 2
fi
# List now lives only in the generated config.
unset CUSTOMER_NAMES

# Repo config stays top-level; gitleaks drops targetRules allowlists of extended configs.
{
  if [ -f "$src/.gitleaks.toml" ]; then
    cat "$src/.gitleaks.toml"
    echo
  fi
  if ! grep -qE '^[[:space:]]*\[extend\]' "$src/.gitleaks.toml" 2>/dev/null; then
    printf '[extend]\nuseDefault = true\n\n'
  fi
  cat "$here/rules/email.toml"
  echo
  echo "$names_rule"
} > "$cfg"

args=(git "$src" --config "$cfg" --gitleaks-ignore-path "$src"
  --redact --no-banner --exit-code 0
  --report-format json --report-path "$report")
if [ -n "$range" ]; then
  args+=(--log-opts "--no-merges $range")
fi
if [ "${ONLY_NAMES:-}" = "1" ]; then
  args+=(--enable-rule customer-name)
fi
if ! (cd "$work" && "$gitleaks" "${args[@]}"); then
  echo "::error::gitleaks failed to run; check the repo's .gitleaks.toml is valid gitleaks v8 config."
  exit 2
fi

count="$(jq length "$report")"
if [ "$count" -eq 0 ]; then
  echo "gitleaks: no leaks found"
  exit 0
fi

jq -r '.[] | "::error file=\(.File),line=\(.StartLine),title=\(.RuleID)::\(.Description). To allow, add to .gitleaksignore: \(.Fingerprint)"' "$report"

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "### gitleaks: $count finding(s)"
    echo
    echo "| Rule | File | Line | Commit | Fingerprint |"
    echo "|---|---|---|---|---|"
    jq -r '.[] | "| \(.RuleID) | `\(.File)` | \(.StartLine) | `\(.Commit[0:12])` | `\(.Fingerprint)` |"' "$report"
    echo
    echo "Remove the value, or add its fingerprint to \`.gitleaksignore\`."
    echo "Allow by value: add an \`[[allowlists]]\` entry to the repo's \`.gitleaks.toml\`."
  } >> "$GITHUB_STEP_SUMMARY"
fi
exit 1
