#!/usr/bin/env bash
# Tests scripts/install.sh: first setup, rerun without overwriting, gap reported,
# missing value refused.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
install="$racine/scripts/install.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echoue() { echo "FAILED: $*" >&2; exit 1; }

mkdir "$tmp/p"
cat >"$tmp/v" <<'FIN'
pile=rust
project=Essai Rapide
spec=docs/spec.md
test_location=dans WSL
decisions=section 14 of the spec
FIN

sortie="$("$install" "$tmp/p" "$tmp/v")"
[[ $(grep -c '^created' <<<"$sortie") -eq 24 ]] || echoue "first setup: $sortie"
grep -qxF 'useDefault = true' "$tmp/p/.gitleaks.toml" || echoue ".gitleaks.toml does not extend the default configuration"
grep -qF 'gitleaks git' "$tmp/p/scripts/check.sh" || echoue "check.sh does not run gitleaks"
for f in .izanagi/config.env .izanagi/.gitignore .claude/settings.json AGENTS.md .github/pull_request_template.md; do
  grep -qxF "created    $f" <<<"$sortie" || echoue "$f not set up: $sortie"
done
[[ ! -e $tmp/p/docs/agents/jalon.md ]] || echoue "docs/agents/jalon.md still set up"
# shellcheck source=../scripts/lib.sh
. "$racine/scripts/lib.sh"
config="$tmp/p/.izanagi/config.env"
[[ $(kv_get "$config" branch) == main ]] || echoue "config.env: branch"
[[ $(kv_get "$config" verification) == scripts/check.sh ]] || echoue "config.env: verification"
[[ $(kv_get "$config" izanagi_version) == "$(plugin_version)" ]] || echoue "config.env: izanagi_version"
[[ $(kv_get "$config" hook_push) == block && $(kv_get "$config" hook_verification) == block ]] || echoue "config.env: hooks"
[[ $(kv_get "$config" decisions) == 'section 14 of the spec' ]] || echoue "config.env: decisions"
[[ $(kv_get "$config" spec) == docs/spec.md ]] || echoue "config.env: spec"
[[ $(kv_get "$config" test_location) == 'dans WSL' ]] || echoue "config.env: test_location"
grep -q '{{' "$config" && echoue "config.env keeps a {{"
[[ $(cat "$tmp/p/.izanagi/.gitignore") == $'journal/*/\nrefusals.log\naudit/\ncache/' ]] || echoue ".izanagi/.gitignore"
grep -qxF 'cve_score=8.0' "$config" && grep -qxF 'cve_epss=0.10' "$config" || echoue "config.env: CVE thresholds"
[[ $(kv_get "$config" hook_destructive) == ask ]] || echoue "config.env: hook_destructive"
# Mutation (decision 111): `yes` when every component's stack has a template.
[[ $(kv_get "$config" mutation) == yes ]] || echoue "config.env: mutation for rust"
[[ $(kv_get "$config" mutation_timeout) == 15 ]] || echoue "config.env: mutation_timeout"
[[ $(kv_get "$config" browser) == no ]] || echoue "config.env: default browser"
[[ $(kv_get "$config" language) == en ]] || echoue "config.env: default language"
[[ $(kv_get "$config" version_component) == rust ]] || echoue "config.env: version_component defaults to the first component"
# The PR template: four headings, each followed by an HTML comment.
pr="$tmp/p/.github/pull_request_template.md"
[[ $(grep -c '^## ' "$pr") -eq 4 ]] || echoue "PR template: four headings expected"
for titre in What Why Verification Risk; do
  grep -qxF "## $titre" "$pr" || echoue "PR template: heading \"$titre\" missing"
  [[ $(grep -A2 -xF "## $titre" "$pr" | grep -c '^<!-- .* -->$') -eq 1 ]] || echoue "PR template: \"$titre\" without an HTML comment line"
done
for regle in 'Read(.env*)' 'Read(!.env.example)' 'Read(*.pem)' 'Read(*.key)' 'Read(id_rsa*)' 'Read(id_ed25519*)' 'Read(id_ecdsa*)' 'Read(credentials*)' 'Edit(.env*)' 'Edit(!.env.example)' 'Edit(*.pem)' 'Edit(*.key)' 'Edit(id_rsa*)' 'Edit(id_ed25519*)' 'Edit(id_ecdsa*)' 'Edit(credentials*)'; do
  grep -qF "\"$regle\"" "$tmp/p/.claude/settings.json" || echoue ".claude/settings.json: rule $regle missing"
done
grep -q '{{' "$tmp/p/AGENTS.md" && echoue "AGENTS.md keeps a {{"
grep -qi 'izanagi' "$tmp/p/AGENTS.md" && echoue "AGENTS.md nomme Izanagi"
grep -qF 'docs/spec.md' "$tmp/p/AGENTS.md" || echoue "AGENTS.md: spec"
grep -qF 'scripts/check.sh' "$tmp/p/AGENTS.md" || echoue "AGENTS.md: verification"
grep -qF '.izanagi/config.env' "$tmp/p/CLAUDE.md" || echoue "CLAUDE.md does not cite config.env"
[[ -x $tmp/p/scripts/check.sh && -x $tmp/p/.githooks/pre-push ]] || echoue "executable bit"
grep -q '{{' "$tmp/p/CLAUDE.md" && echoue "CLAUDE.md keeps a {{"
grep -qF 'The decisions are in section 14 of the spec.' "$tmp/p/docs/agents/domain.md" || echoue "domain.md: decisions badly worded"
[[ $(kv_get "$config" vault) == no ]] || echoue "config.env: vault missing"
grep -q 'github.workflow' "$tmp/p/.github/workflows/ci.yml" || echoue "ci.yml lost its expressions"
[[ -e $tmp/p/docs/agents/vault.md ]] && echoue "vault.md set up without a vault"

# 0.11, decisions 162 to 164: the plugin is declared, the team key, CONTRIBUTING.md in group.
for cle in extraKnownMarketplaces enabledPlugins; do
  grep -qF "\"$cle\"" "$tmp/p/.claude/settings.json" || echoue ".claude/settings.json: $cle missing"
done
grep -qF '"repo": "Alextradus/izanagi"' "$tmp/p/.claude/settings.json" || echoue ".claude/settings.json: marketplace source"
grep -qF '"izanagi@izanagi": true' "$tmp/p/.claude/settings.json" || echoue ".claude/settings.json: enabledPlugins"
ordre="$(grep -o '"permissions"\|"extraKnownMarketplaces"\|"enabledPlugins"' "$tmp/p/.claude/settings.json" | tr '\n' ' ')"
[[ $ordre == '"permissions" "extraKnownMarketplaces" "enabledPlugins" ' ]] || echoue ".claude/settings.json: key order: $ordre"
[[ $(cat "$tmp/p/.claude/.gitignore") == settings.local.json ]] || echoue ".claude/.gitignore"
grep -qF '/plugin marketplace add Alextradus/izanagi, then /plugin install izanagi@izanagi' "$tmp/p/CLAUDE.md" || echoue "CLAUDE.md: install rule"
[[ $(kv_get "$config" team) == solo ]] || echoue "config.env: default team"
[[ -e $tmp/p/CONTRIBUTING.md ]] && echoue "CONTRIBUTING.md set up in solo"
printf '%s\n' team=group >"$tmp/tv"
cat "$tmp/v" >>"$tmp/tv"
mkdir "$tmp/tg"
sortie="$("$install" "$tmp/tg" "$tmp/tv")"
grep -qxF 'created    CONTRIBUTING.md' <<<"$sortie" || echoue "team=group: CONTRIBUTING.md not set up: $sortie"
[[ $(kv_get "$tmp/tg/.izanagi/config.env" team) == group ]] || echoue "config.env: team=group"
grep -qxF '## Preparing a machine' "$tmp/tg/CONTRIBUTING.md" || echoue "CONTRIBUTING.md: section"
for mot in '/plugin marketplace add Alextradus/izanagi' '/plugin install izanagi@izanagi' '/izanagi:doctor' 'core.hooksPath .githooks'; do
  grep -qF -- "$mot" "$tmp/tg/CONTRIBUTING.md" || echoue "CONTRIBUTING.md: $mot missing"
done
grep -q '{{' "$tmp/tg/CONTRIBUTING.md" && echoue "CONTRIBUTING.md keeps a {{"
printf '%s\n' team=duo >"$tmp/tv2"
cat "$tmp/v" >>"$tmp/tv2"
mkdir "$tmp/td"
code=0
sortie="$("$install" "$tmp/td" "$tmp/tv2" 2>&1)" || code=$?
[[ $code -eq 2 ]] || echoue "team=duo: code $code"
[[ $sortie == 'install.sh: team must be solo or group, not duo' ]] || echoue "team=duo: message: $sortie"
[[ -z $(ls -A "$tmp/td") ]] || echoue "team=duo: wrote files"

# 0.12, decision 183: the Security domains line of harness.md.
grep -qxF -- '- **Security domains**: supply-chain.' "$tmp/p/docs/agents/harness.md" ||
  echoue "harness.md: default Security domains line"
printf '%s\n' 'security_domains=supply-chain, llm-agents,supply-chain' >"$tmp/sd"
cat "$tmp/v" >>"$tmp/sd"
mkdir "$tmp/sdp"
"$install" "$tmp/sdp" "$tmp/sd" >/dev/null
grep -qxF -- '- **Security domains**: supply-chain, llm-agents.' "$tmp/sdp/docs/agents/harness.md" ||
  echoue "harness.md: given Security domains, once each"
printf '%s\n' 'security_domains=supply-chain, web' >"$tmp/sd2"
cat "$tmp/v" >>"$tmp/sd2"
mkdir "$tmp/sdq"
code=0
sortie="$("$install" "$tmp/sdq" "$tmp/sd2" 2>&1)" || code=$?
[[ $code -eq 2 ]] || echoue "security_domains=web: code $code"
[[ $sortie == 'install.sh: unknown security domain: web' ]] || echoue "security_domains=web: message: $sortie"
[[ -z $(ls -A "$tmp/sdq") ]] || echoue "security_domains=web: wrote files"

echo "règle du projet" >>"$tmp/p/docs/CODING_STANDARDS.md"
avant="$(cat "$tmp/p/docs/CODING_STANDARDS.md")"
sortie="$("$install" "$tmp/p" "$tmp/v")"
grep -q '^different  docs/CODING_STANDARDS.md' <<<"$sortie" || echoue "gap not reported: $sortie"
[[ $(grep -c '^identical' <<<"$sortie") -eq 23 ]] || echoue "rerun: $sortie"
[[ $(cat "$tmp/p/docs/CODING_STANDARDS.md") == "$avant" ]] || echoue "file overwritten"
rapport="$(sed -n 's/^report: //p' <<<"$sortie")"
grep -q '^-règle du projet' "$rapport/diff/docs/CODING_STANDARDS.md.diff" || echoue "diff without the project's addition"

echo "vault=C:/Vault/essai" >>"$tmp/v"
sortie="$("$install" "$tmp/p" "$tmp/v")"
grep -q '^created    docs/agents/vault.md' <<<"$sortie" || echoue "vault.md not set up: $sortie"
rapport="$(sed -n 's/^report: //p' <<<"$sortie")"
[[ $(kv_get "$rapport/rendered/.izanagi/config.env" vault) == C:/Vault/essai ]] || echoue "config.env: path of the vault"

# A version given in the values replaces the plugin's: the rerun compares with equal values.
mkdir "$tmp/iv"
printf 'pile=rust\nproject=Essai\nspec=s.md\ntest_location=ici\nizanagi_version=0.1.0\n' >"$tmp/ivv"
"$install" "$tmp/iv" "$tmp/ivv" >/dev/null
[[ $(kv_get "$tmp/iv/.izanagi/config.env" izanagi_version) == 0.1.0 ]] || echoue "izanagi_version of the values ignored"
# A mutation timeout chosen by the project goes into config.env: upgrade keeps it.
mkdir "$tmp/md"
printf 'pile=rust\nproject=Essai\nspec=s.md\ntest_location=ici\nmutation_timeout=30\n' >"$tmp/mdv"
"$install" "$tmp/md" "$tmp/mdv" >/dev/null
[[ $(kv_get "$tmp/md/.izanagi/config.env" mutation_timeout) == 30 ]] || echoue "mutation_timeout of the values ignored"
# `mutation=no` of the values (the user refused the mutation tool in `init`) wins over the `yes` of a stack with a template.
mkdir "$tmp/mn"
printf 'pile=rust
project=Essai
spec=s.md
test_location=ici
mutation=no
' >"$tmp/mnv"
"$install" "$tmp/mn" "$tmp/mnv" >/dev/null
[[ $(kv_get "$tmp/mn/.izanagi/config.env" mutation) == no ]] || echoue "mutation=no of the values ignored"

# Hook value refused before any write.
mkdir "$tmp/hk"
for cle in hook_push hook_verification hook_destructive; do
  printf 'pile=rust\nproject=Essai\nspec=s.md\ntest_location=ici\n%s=parfois\n' "$cle" >"$tmp/hkv"
  if sortie="$("$install" "$tmp/hk" "$tmp/hkv" 2>&1)"; then echoue "$cle=parfois accepted"; fi
  grep -q 'refused' <<<"$sortie" || echoue "$cle=parfois: message: $sortie"
  [[ -z $(ls -A "$tmp/hk") ]] || echoue "$cle=parfois: write before the refusal"
done
printf 'pile=rust\nproject=Essai\nspec=s.md\ntest_location=ici\nhook_push=warn\n' >"$tmp/hkv"
"$install" "$tmp/hk" "$tmp/hkv" >/dev/null
[[ $(kv_get "$tmp/hk/.izanagi/config.env" hook_push) == warn ]] || echoue "hook_push=warn not set up"

# CI: actions pinned by SHA, token not kept, gitleaks checked, dependency audit.
for f in .github/dependabot.yml .github/workflows/security.yml; do
  [[ -f $tmp/p/$f ]] || echoue "$f not set up"
done
non_epinglees="$(grep -hE '^[[:space:]]*-?[[:space:]]*uses:' "$tmp/p/.github/workflows/"*.yml | grep -vE '@[0-9a-f]{40} # ' || true)"
[[ -z $non_epinglees ]] || echoue "unpinned actions: $non_epinglees"
for mot in 'persist-credentials: false' 'fetch-depth: 0' 'gitleaks_8.30.1_' 'sha256' 'cargo audit' 'severity_threshold = "high"'; do
  grep -qF -- "$mot" "$tmp/p/.github/workflows/ci.yml" || echoue "ci.yml: \"$mot\" missing"
done
for mot in 'cron:' 'workflow_dispatch:' 'issues: write' 'gitleaks git --redact --no-banner .' 'cargo audit' 'security'; do
  grep -qF -- "$mot" "$tmp/p/.github/workflows/security.yml" || echoue "security.yml: \"$mot\" missing"
done
# Only the issue job can write, and it runs no third-party action.
[[ $(grep -c 'issues: write' "$tmp/p/.github/workflows/security.yml") -eq 1 ]] || echoue "security.yml: issues: write outside the issue job alone"
[[ -z $(sed -n '/^  issue:/,$p' "$tmp/p/.github/workflows/security.yml" | grep 'uses:') ]] || echoue "security.yml: the issue job runs an action"
grep -qF 'package-ecosystem: github-actions' "$tmp/p/.github/dependabot.yml" || echoue "dependabot.yml: ecosystem"
# The Python tools of the checks (#113): hashed, followed by Dependabot.
grep -qE '^semgrep==[0-9.]+ [\]$' "$tmp/p/tools/python/semgrep.txt" || echoue "tools/python/semgrep.txt: semgrep not pinned"
grep -qF -- '--hash=sha256:' "$tmp/p/tools/python/semgrep.txt" || echoue "tools/python/semgrep.txt: no hash"
[[ -f $tmp/p/tools/python/semgrep.in ]] || echoue "tools/python/semgrep.in not set up"
grep -A1 -xF '  - package-ecosystem: pip' "$tmp/p/.github/dependabot.yml" | grep -qxF '    directory: /tools/python' || echoue "dependabot.yml: tools/python not followed"
# Every package line of the requirements files carries a hash.
for f in "$racine"/templates/*/tools/python/*.txt; do
  n_paquets="$(grep -cE '^[A-Za-z0-9]' "$f")"
  n_hashes="$(awk '/^[A-Za-z0-9]/ { p = $1 } /--hash=sha256:/ && p { vus[p] = 1 } END { print length(vus) }' "$f")"
  [[ $n_paquets -eq $n_hashes ]] || echoue "${f#"$racine"/}: $n_paquets packages, $n_hashes with a hash"
done

# Semgrep analysis: an `analysis` job in ci.yml and security.yml, the first step without failure,
# the second one failing on an ERROR finding.
for wf in ci security; do
  w="$tmp/p/.github/workflows/$wf.yml"
  grep -qxF "  analysis:" "$w" || echoue "$wf.yml: analysis job missing"
  job="$(awk '/^  analysis:$/ {d=1; print; next} d && /^  [a-z]+:$/ {d=0} d' "$w")"
  grep -qxF "    runs-on: ubuntu-latest" <<<"$job" || echoue "$wf.yml: analysis outside ubuntu-latest"
  grep -qxF "    permissions:" <<<"$job" || echoue "$wf.yml: analysis without permissions"
  # Nothing resolved at run time (#113): Semgrep from hashed requirements, uv at a
  # fixed version, the rules at a fixed commit checked by SHA-256.
  grep -qF -- "--require-hashes -r tools/python/semgrep.txt" <<<"$job" || echoue "$wf.yml: semgrep not installed with hashes"
  grep -qF "pipx" <<<"$job" && echoue "$wf.yml: semgrep through pipx"
  grep -qF 'version: "0.13.13"' <<<"$job" || echoue "$wf.yml: setup-uv without a version"
  grep -qE "RULES_COMMIT: [0-9a-f]{40}$" <<<"$job" || echoue "$wf.yml: rules commit not fixed"
  grep -qE "RULES_SHA256: [0-9a-f]{64}$" <<<"$job" || echoue "$wf.yml: rules archive without a checksum"
  grep -qF 'sha256sum -c -' <<<"$job" || echoue "$wf.yml: rules archive not checked"
  grep -qF -- "--config p/" <<<"$job" && echoue "$wf.yml: a registry ruleset is still used"
  configs='--config "$RUNNER_TEMP/rules/generic" --config "$RUNNER_TEMP/rules/yaml" --config "$RUNNER_TEMP/rules/bash" --config "$RUNNER_TEMP/rules/dockerfile" --config "$RUNNER_TEMP/rules/rust"'
  grep -qxF "        run: semgrep scan --metrics=off $configs" <<<"$job" || echoue "$wf.yml: first Semgrep step: $(grep 'semgrep scan' <<<"$job")"
  grep -qxF "        run: semgrep scan --metrics=off $configs --severity ERROR --error" <<<"$job" || echoue "$wf.yml: second Semgrep step"
  [[ $(grep -c -- "--error" <<<"$job") -eq 1 ]] || echoue "$wf.yml: --error outside the second step"
  [[ $(grep -c -- "--metrics=off" <<<"$job") -eq 2 ]] || echoue "$wf.yml: --metrics=off missing"
  grep -qF "# nosemgrep: <rule>" "$w" || echoue "$wf.yml: false positives not explained"
  grep -qF "continue-on-error: true" <<<"$job" || echoue "$wf.yml: first step blocking"
done
grep -qF "needs: [secrets, audit, analysis]" "$tmp/p/.github/workflows/security.yml" || echoue "security.yml: issue does not wait for analysis"
grep -qxF '          AUDIT: ${{ needs.audit.result }}' "$tmp/p/.github/workflows/security.yml" || echoue "security.yml: AUDIT missing"
grep -qF '[[ $AUDIT == success ]] || failures+="dependency audit ($AUDIT) "' "$tmp/p/.github/workflows/security.yml" || echoue "security.yml: audit failure line missing"
grep -qF 'failures+="static analysis ($ANALYSIS) "' "$tmp/p/.github/workflows/security.yml" || echoue "security.yml: issue without analysis"

# A project with three stacks and a stack without a template: one audit per component.
mkdir "$tmp/au"
printf '%s\n' pile=aucune project=Audit spec=s.md test_location=ici manual_test=x version_file=y \
  'component=moteur|moteur|rust|' 'component=web|web|typescript|' 'component=ml|ml|python|' 'component=api|api|zig|' >"$tmp/auv"
"$install" "$tmp/au" "$tmp/auv" >/dev/null
for mot in 'cargo audit' 'npm audit --audit-level=high' 'pip-audit' 'TO WRITE: dependency audit of api (zig)' 'working-directory: moteur' 'working-directory: web' 'working-directory: ml'; do
  grep -qF -- "$mot" "$tmp/au/.github/workflows/ci.yml" || echoue "audit with three stacks: \"$mot\" missing from ci.yml"
  grep -qF -- "$mot" "$tmp/au/.github/workflows/security.yml" || echoue "audit with three stacks: \"$mot\" missing from security.yml"
done
# pip-audit (#113): from the hashed requirements, with the rules of each language.
grep -qF -- '--require-hashes -r "$GITHUB_WORKSPACE/tools/python/pip-audit.txt"' "$tmp/au/.github/workflows/ci.yml" || echoue "audit with three stacks: pip-audit without hashes"
grep -qF -- '--hash=sha256:' "$tmp/au/tools/python/pip-audit.txt" || echoue "audit with three stacks: pip-audit.txt not set up"
grep -qF 'uvx pip-audit' "$tmp/au/.github/workflows/ci.yml" && echoue "audit with three stacks: pip-audit through uvx"
for d in rust javascript typescript python; do
  grep -qF -- "--config \"\$RUNNER_TEMP/rules/$d\"" "$tmp/au/.github/workflows/ci.yml" || echoue "audit with three stacks: Semgrep rules of $d missing"
done
[[ $(grep -c 'version: "0.13.13"' "$tmp/au/.github/workflows/ci.yml") -eq $(grep -c 'astral-sh/setup-uv@' "$tmp/au/.github/workflows/ci.yml") ]] || echoue "audit with three stacks: setup-uv without a version"
non_epinglees="$(grep -hE '^[[:space:]]*-?[[:space:]]*uses:' "$tmp/au/.github/workflows/"*.yml | grep -vE '@[0-9a-f]{40} # ' || true)"
[[ -z $non_epinglees ]] || echoue "three stacks: unpinned actions: $non_epinglees"

# Rules per language: one file per component stack, which points to the plugin's
# rules when they exist.
for l in rust typescript python zig; do
  [[ -f $tmp/au/docs/standards/$l.md ]] || echoue "docs/standards/$l.md not set up"
  grep -qx "# $l rules" "$tmp/au/docs/standards/$l.md" || echoue "docs/standards/$l.md: title"
  grep -qx '## For the plugin' "$tmp/au/docs/standards/$l.md" || echoue "docs/standards/$l.md: For the plugin section"
  grep -qF 'Exclude: R<n>, because <reason>' "$tmp/au/docs/standards/$l.md" || echoue "docs/standards/$l.md: form of an exception"
done
for l in rust typescript python; do
  grep -qF "references/languages/$l.md" "$tmp/au/docs/standards/$l.md" || echoue "docs/standards/$l.md does not point to the plugin's rules"
done
grep -qF 'references/languages/' "$tmp/au/docs/standards/zig.md" && echoue "docs/standards/zig.md points to plugin rules that do not exist"
grep -qF 'docs/standards/' "$tmp/au/docs/CODING_STANDARDS.md" || echoue "CODING_STANDARDS.md does not point to docs/standards/"
for f in AGENTS.md CLAUDE.md; do
  grep -qF 'docs/standards/' "$tmp/au/$f" || echoue "$f does not name docs/standards/"
done
# Two components of the same stack: a single file.
mkdir "$tmp/deux"
printf '%s\n' pile=aucune project=Deux spec=s.md test_location=ici manual_test=x version_file=y \
  'component=a|a|rust|' 'component=b|b|rust|' >"$tmp/deuxv"
sortie="$("$install" "$tmp/deux" "$tmp/deuxv")"
[[ $(grep -c 'docs/standards/' <<<"$sortie") -eq 1 ]] || echoue "two rust components: $sortie"
# Without a component: no language file.
mkdir "$tmp/nu"
printf '%s\n' project=Nu spec=s.md test_location=ici manual_test=x version_file=y >"$tmp/nuv"
"$install" "$tmp/nu" "$tmp/nuv" >/dev/null
[[ ! -e $tmp/nu/docs/standards ]] || echoue "docs/standards set up without a component"
[[ $(kv_get "$tmp/nu/.izanagi/config.env" mutation) == no ]] || echoue "config.env: mutation without a component"
# Without a component, the PR template is set up and version_component stays empty.
[[ -f $tmp/nu/.github/pull_request_template.md ]] || echoue "PR template missing without a component"
grep -qxF 'version_component=' "$tmp/nu/.izanagi/config.env" || echoue "config.env: version_component without a component"
# language and version_component: the given value goes into config.env.
mkdir "$tmp/lp"
printf '%s\n' language=fr 'component=api|api|rust|' 'component=web|web|rust|' version_component=web project=Lp spec=s.md test_location=ici manual_test=x version_file=y >"$tmp/lpv"
"$install" "$tmp/lp" "$tmp/lpv" >/dev/null
[[ $(kv_get "$tmp/lp/.izanagi/config.env" language) == fr ]] || echoue "config.env: language=fr refused"
[[ $(kv_get "$tmp/lp/.izanagi/config.env" version_component) == web ]] || echoue "config.env: explicit version_component"
mkdir "$tmp/lp2"
printf '%s\n' 'component=api|api|rust|' 'component=web|web|rust|' project=Lp spec=s.md test_location=ici manual_test=x version_file=y >"$tmp/lpv2"
"$install" "$tmp/lp2" "$tmp/lpv2" >/dev/null
[[ $(kv_get "$tmp/lp2/.izanagi/config.env" version_component) == api ]] || echoue "config.env: default version_component with two components"

# Project name hostile to the shell: apostrophe, &, /, accented capital.
mkdir "$tmp/r"
printf "pile=rust\nproject=Élan d'été & Co/x\nspec=s.md\ntest_location=ici\n" >"$tmp/u"
LC_ALL=C "$install" "$tmp/r" "$tmp/u" >/dev/null
# Same result under a UTF-8 locale, where `${x,,}` would change "É".
mkdir "$tmp/r8"
LC_ALL=C.UTF-8 "$install" "$tmp/r8" "$tmp/u" >/dev/null
cmp -s "$tmp/r/scripts/check.sh" "$tmp/r8/scripts/check.sh" || echoue "project_folder depends on the locale"
bash -n "$tmp/r/scripts/check.sh" || echoue "check.sh is no longer valid shell"
grep -qF '.cache/lan-d-t-co-x-wsl' "$tmp/r/scripts/check.sh" || echoue "WSL cache of the hostile name"
grep -qF "# Élan d'été & Co/x" "$tmp/r/CLAUDE.md" || echoue "CLAUDE.md: the project's name must stay as it is"

# project_folder given by the values file (the name of Cargo.toml).
mkdir "$tmp/s"
printf 'pile=rust\nproject=Atelier\nproject_folder=atelier-editeur\nspec=s.md\ntest_location=ici\n' >"$tmp/x"
"$install" "$tmp/s" "$tmp/x" >/dev/null
grep -qF '.cache/atelier-editeur-wsl' "$tmp/s/scripts/check.sh" || echoue "WSL cache: explicit project_folder"

# --- several components, systems, skeleton of check.sh ---
base=(project=essai spec=s.md test_location=ici manual_test=x version_file=y)
mkdir "$tmp/m1"
printf '%s
' 'component=cli|.|rust|cargo run' systems=linux,windows "${base[@]}" >"$tmp/m1v"
sortie="$("$install" "$tmp/m1" "$tmp/m1v")"
grep -q '^components: cli(rust)$' <<<"$sortie" || echoue "components line: $sortie"
grep -q '^pile :' <<<"$sortie" && echoue "stack line: kept"
grep -q '^to write' <<<"$sortie" && echoue "to write for a known stack"
grep -qxF '# --- component cli (rust) ---' "$tmp/m1/scripts/check.sh" || echoue "component marker"
grep -qx '  verify_cli' "$tmp/m1/scripts/check.sh" || echoue "appel verify_cli"
bash -n "$tmp/m1/scripts/check.sh" || echoue "check.sh invalide"
grep -qxF '        os: [ubuntu-latest, windows-latest]' "$tmp/m1/.github/workflows/ci.yml" || echoue "ci.yml: os"
ci_m1="$tmp/m1/.github/workflows/ci.yml"
grep -qxF '        run: bash scripts/check.sh --host --full' "$ci_m1" || echoue "ci.yml: run --host --full"
grep -qxF '        run: bash scripts/check.sh --host' "$ci_m1" && echoue "ci.yml: run --host alone"
grep -q 'cargo test' "$ci_m1" && echoue "ci.yml garde cargo test"
# Coverage job: Ubuntu only, never blocking, Rust coverage tools.
job_couverture="$(sed -n '/^  coverage:/,/^  [a-z]*:$/p' "$ci_m1")"
for mot in 'runs-on: ubuntu-latest' 'continue-on-error: true' 'run: IZANAGI_COVERAGE=1 bash scripts/check.sh --host --full' \
  'rustup component add llvm-tools-preview' 'tool: cargo-llvm-cov@' 'taiki-e/install-action@' 'rust-toolchain' 'gitleaks_8.30.1_' 'fetch-depth: 0'; do
  grep -qF -- "$mot" <<<"$job_couverture" || echoue "coverage job: \"$mot\" missing"
done
sed -n '/^  check:/,/^  coverage:/p' "$ci_m1" | grep -qF 'cargo-llvm-cov' && echoue "check job: coverage tool installed"
# Without browser=yes: neither Playwright nor IZANAGI_BROWSER.
grep -qE 'playwright|IZANAGI_BROWSER' "$ci_m1" && echoue "ci.yml: Playwright without browser=yes"
non_epinglees="$(grep -hE '^[[:space:]]*-?[[:space:]]*uses:' "$ci_m1" | grep -vE '@[0-9a-f]{40} # ' || true)"
[[ -z $non_epinglees ]] || echoue "m1: unpinned actions: $non_epinglees"
grep -qF 'rust-toolchain' "$tmp/m1/.github/workflows/ci.yml" || echoue "ci.yml: Rust install"
[[ -e $tmp/m1/fragments || -e $tmp/m1/defaults.env ]] && echoue "fragments set up"

# 0.1: pile=rust without component= equals a `rust|.|rust|` component.
mkdir "$tmp/m2"
printf '%s\n' pile=rust "${base[@]}" >"$tmp/m2v"
sortie="$("$install" "$tmp/m2" "$tmp/m2v")"
grep -q '^components: rust(rust)$' <<<"$sortie" || echoue "pile compatibility: $sortie"
diff <(sed -e 's/\bcli\b/rust/g' -e 's/verify_cli/verify_rust/' "$tmp/m1/scripts/check.sh") "$tmp/m2/scripts/check.sh" >/dev/null || echoue "pile compatibility: check.sh differs"

# Verification in WSL by copy, and --clean.
grep -qF '.cache/essai-wsl' "$tmp/m1/scripts/check.sh" || echoue "WSL cache of the project"
grep -qF 'CARGO_TARGET_DIR' "$tmp/m1/scripts/check.sh" && echoue "CARGO_TARGET_DIR subsiste"
grep -qxF 'targets="linux,windows"' "$tmp/m1/scripts/check.sh" || echoue "cibles linux,windows"
grep -qF 'verify_wsl' "$tmp/m1/scripts/check.sh" || echoue "verify_wsl missing"
grep -qF 'wsl: missing, step skipped' "$tmp/m1/scripts/check.sh" || echoue "wsl message missing"
# In WSL, the Windows folders (/mnt/...) leave the PATH before the verification.
grep -qF '[[ $d == /mnt/* ]] || linux_only+=' "$tmp/m1/scripts/check.sh" || echoue "WSL PATH keeps the Windows folders"
grep -qF '. "$HOME/.nvm/nvm.sh"' "$tmp/m1/scripts/check.sh" || echoue "nvm not loaded in WSL"
grep -qF 'WSL cache cleaned' "$tmp/m1/scripts/check.sh" || echoue "message --clean"
mkdir "$tmp/w1"
printf '%s
' 'component=cli|.|rust|' systems=windows "${base[@]}" >"$tmp/w1v"
"$install" "$tmp/w1" "$tmp/w1v" >/dev/null
grep -qxF 'targets="windows"' "$tmp/w1/scripts/check.sh" || echoue "windows-only targets"
bash -n "$tmp/w1/scripts/check.sh" || echoue "windows-only check.sh invalid"
# List of the files to copy, without WSL: the deleted unstaged file disappears.
eval "$(sed -n '/^list_files() {/,/^}/p' "$tmp/m1/scripts/check.sh")"
mkdir "$tmp/l"
(
  cd "$tmp/l"
  git init -q
  mkdir "d e"
  echo 1 >"d e/f g.txt"; echo 2 >gone.txt; echo 3 >ign.txt; echo 4 >.gitignore
  echo ign.txt >.gitignore
  git add -A
  echo 5 >neuf.txt
  rm gone.txt
  [[ $(list_files | sort -z | tr '\0' '|') == ".gitignore|d e/f g.txt|neuf.txt|" ]] || exit 1
) || echoue "list_files: unexpected list"
# Test of the target selection: whole elements, not substrings.
grep -qF '",$targets," == *,linux,*' "$tmp/m1/scripts/check.sh" || echoue "targets: whole element"

# Current system outside the targets. Fake `uname` and `wsl.exe` simulate
# Windows without a real WSL: wsl.exe notes its arguments in `appels` and exits 0.
mkdir "$tmp/fx" "$tmp/hc"
printf '#!/bin/sh\necho MINGW64_NT-10.0\n' >"$tmp/fx/uname"
printf '#!/usr/bin/env bash\ncat >/dev/null\necho "$*" >>"%s/appels"\n' "$tmp/fx" >"$tmp/fx/wsl.exe"
# Fake gitleaks: the secret search passes, these cases test the choice of systems.
printf '#!/bin/sh\nexit 0\n' >"$tmp/fx/gitleaks"
chmod +x "$tmp/fx/uname" "$tmp/fx/wsl.exe" "$tmp/fx/gitleaks"
# A git repository with a zig component whose section writes `lance` when it
# runs. The cases then change only the `targets=` line.
git -C "$tmp/hc" init -q
printf '%s\n' 'component=outil|.|zig|' systems=linux "${base[@]}" >"$tmp/hcv"
"$install" "$tmp/hc" "$tmp/hcv" >/dev/null
sed -i "s|^.*# TO WRITE.*\$|    echo x >>\"$tmp/hc/lance\"|" "$tmp/hc/scripts/check.sh"
# lancer_fx <systems> [option]: runs check.sh under the fake Windows.
lancer_fx() {
  sed -i "s/^targets=.*/targets=\"$1\"/" "$tmp/hc/scripts/check.sh"
  rm -f "$tmp/fx/appels" "$tmp/hc/lance"
  (cd "$tmp/hc" && PATH="$tmp/fx:$PATH" bash scripts/check.sh ${2:-} 2>&1)
}
for option in "" --host; do
  sortie="$(lancer_fx linux "$option")" || echoue "linux only $option: failure: $sortie"
  [[ -e $tmp/hc/lance ]] && echoue "linux only $option: Windows checked outside the targets"
  grep -q -- '--exec' "$tmp/fx/appels" 2>/dev/null || echoue "linux only $option: WSL copy not checked"
  [[ -n $option ]] || grep -qxF 'windows: not a target, skipped' <<<"$sortie" || echoue "linux only: skip message: $sortie"
  sortie="$(lancer_fx macos "$option")" || echoue "macos only $option: failure: $sortie"
  grep -qxF 'windows: not a target, skipped' <<<"$sortie" || echoue "macos only $option: $sortie"
  [[ -e $tmp/hc/lance || -e $tmp/fx/appels ]] && echoue "macos only $option: something ran"
done
lancer_fx windows,linux --host >/dev/null || echoue "windows,linux --host: failure"
[[ -e $tmp/hc/lance ]] || echoue "windows,linux --host: Windows not checked"
[[ -e $tmp/fx/appels ]] && echoue "windows,linux --host: WSL started"
lancer_fx windows,linux >/dev/null || echoue "windows,linux: failure"
[[ -e $tmp/hc/lance && -e $tmp/fx/appels ]] || echoue "windows,linux: Windows and WSL expected"

# gitleaks missing: the message gives the install command of the current system.
# The PATH loses every folder that holds gitleaks.
chemin_sans=""
IFS=: read -r -a dossiers <<<"$PATH"
for d in "${dossiers[@]}"; do
  [[ -e $d/gitleaks || -e $d/gitleaks.exe ]] || chemin_sans+="$d:"
done
mkdir "$tmp/fxs"
cp "$tmp/fx/uname" "$tmp/fx/wsl.exe" "$tmp/fxs/"
sed -i "s/^targets=.*/targets=\"windows,linux\"/" "$tmp/hc/scripts/check.sh"
code=0
sortie="$(cd "$tmp/hc" && PATH="$tmp/fxs:$chemin_sans" bash scripts/check.sh --host 2>&1)" || code=$?
[[ $code -ne 0 ]] || echoue "gitleaks missing: check.sh passes"
grep -qxF -- '-- secrets: gitleaks missing, install it: winget install gitleaks.gitleaks' <<<"$sortie" || echoue "gitleaks missing on Windows: $sortie"
printf '#!/bin/sh\necho Darwin\n' >"$tmp/fxs/uname"
sed -i "s/^targets=.*/targets=\"macos\"/" "$tmp/hc/scripts/check.sh"
sortie="$(cd "$tmp/hc" && PATH="$tmp/fxs:$chemin_sans" bash scripts/check.sh --host 2>&1)" || true
grep -qxF -- '-- secrets: gitleaks missing, install it: brew install gitleaks' <<<"$sortie" || echoue "gitleaks missing on macOS: $sortie"
printf '#!/bin/sh\necho Linux\n' >"$tmp/fxs/uname"
sed -i "s/^targets=.*/targets=\"linux\"/" "$tmp/hc/scripts/check.sh"
sortie="$(cd "$tmp/hc" && PATH="$tmp/fxs:$chemin_sans" bash scripts/check.sh --host 2>&1)" || true
grep -qF -- '-- secrets: gitleaks missing, install it: ' <<<"$sortie" || echoue "gitleaks missing on Linux: $sortie"
grep -qF 'github.com/gitleaks/gitleaks/releases' <<<"$sortie" || echoue "gitleaks missing on Linux: no release link: $sortie"

# --- check.sh arguments: --host, --full, --clean ---
# Fake cargo and npm: they note their arguments in `journal` and succeed.
# `cargo metadata` prints the content of `meta`: a library, an integration test
# `integ` and a functional test `functional_cli`.
mkdir "$tmp/ar" "$tmp/ar/bin" "$tmp/ar/web"
git -C "$tmp/ar" init -q
for outil in cargo npm gitleaks; do
  printf '#!/bin/sh\necho "%s $*" >>"%s/journal"\n' "$outil" "$tmp/ar" >"$tmp/ar/bin/$outil"
  chmod +x "$tmp/ar/bin/$outil"
done
printf '[ "$1" = metadata ] && cat "%s/meta"\nexit 0\n' "$tmp/ar" >>"$tmp/ar/bin/cargo"
# The `avec_cli` test declares its own feature: the integration step skips it.
meta_complet='{"packages":[{"name":"cli","targets":[{"kind":["lib"],"crate_types":["lib"],"name":"cli","doctest":true},{"kind":["test"],"crate_types":["bin"],"name":"avec_cli","src_path":"tests/avec_cli.rs","required-features":["cli"],"doctest":false},{"kind":["test"],"crate_types":["bin"],"name":"functional_cli","required-features":["functional"],"doctest":false},{"kind":["test"],"crate_types":["bin"],"name":"integ","doctest":false}]}]}'
printf '%s\n' "$meta_complet" >"$tmp/ar/meta"
printf '%s\n' 'component=cli|.|rust||unit,integration,functional' 'component=web|web|typescript|' \
  'functional_project=tests/functional|npm run test:projet' systems=windows,linux,macos "${base[@]}" >"$tmp/arv"
"$install" "$tmp/ar" "$tmp/arv" >/dev/null
bash -n "$tmp/ar/scripts/check.sh" || echoue "check.sh with two components invalid"
# lancer_ar [arguments]: exit code in `code_ar`, output in `sortie_ar`.
lancer_ar() {
  rm -f "$tmp/ar/journal"
  set +e
  sortie_ar="$(cd "$tmp/ar" && PATH="$tmp/ar/bin:$PATH" bash scripts/check.sh "$@" 2>&1)"
  code_ar=$?
  set -e
}
for args in "--host" "--host --full" "--full --host"; do
  # shellcheck disable=SC2086
  lancer_ar $args
  [[ $code_ar -eq 0 ]] || echoue "check.sh $args: code $code_ar: $sortie_ar"
  attendu=$'cargo test --workspace --locked --lib --bins\ncargo test --workspace --locked --doc\ncargo test --workspace --locked --test integ\nnpm run test:unit'
  if [[ $args == *--full* ]]; then
    attendu+=$'\ncargo test --workspace --locked --features functional --test functional_*\nnpm run test:projet'
  fi
  [[ $(grep -vE '^(cargo (fmt|clippy|metadata)|npm (ci|run (format:check|lint))|gitleaks)' "$tmp/ar/journal") == "$attendu" ]] ||
    echoue "check.sh $args: test steps: $(cat "$tmp/ar/journal")"
  if [[ $args == *--full* ]]; then
    grep -qE ': all passed \(full\)$' <<<"$sortie_ar" || echoue "check.sh $args: end without (full): $sortie_ar"
  else
    grep -qE ': all passed$' <<<"$sortie_ar" || echoue "check.sh $args: end of the output: $sortie_ar"
  fi
done
# Project entry without Playwright or browser, with a lock file at the root: the
# root is installed too.
touch "$tmp/ar/package-lock.json"
lancer_ar --host --full
[[ $code_ar -eq 0 ]] || echoue "project entry with a lock file: code $code_ar: $sortie_ar"
[[ $(grep -A1 -xF -- '-- project: install' <<<"$sortie_ar" | tail -1) == '-- project: functional' ]] ||
  echoue "project entry without Playwright: no install: $sortie_ar"
rm "$tmp/ar/package-lock.json"
# Without a library: neither `--lib` nor `--doc`, which would fail.
cible_lib='{"kind":["lib"],"crate_types":["lib"],"name":"cli","doctest":true},'
printf '%s\n' "${meta_complet/"$cible_lib"/}" >"$tmp/ar/meta"
lancer_ar --host
[[ $code_ar -eq 0 ]] || echoue "without a library: code $code_ar: $sortie_ar"
grep -qxF 'cargo test --workspace --locked --bins' "$tmp/ar/journal" || echoue "without a library: --bins alone expected: $(cat "$tmp/ar/journal")"
grep -qE -- '--lib|--doc' "$tmp/ar/journal" && echoue "without a library: --lib or --doc run"
# cdylib library: `--lib` runs its tests, `--doc` does not run (no doctest).
cible_cdylib='{"kind":["cdylib"],"crate_types":["cdylib"],"name":"cli","doctest":false},'
printf '%s\n' "${meta_complet/"$cible_lib"/"$cible_cdylib"}" >"$tmp/ar/meta"
lancer_ar --host
[[ $code_ar -eq 0 ]] || echoue "cdylib: code $code_ar: $sortie_ar"
grep -qxF 'cargo test --workspace --locked --lib --bins' "$tmp/ar/journal" || echoue "cdylib: --lib expected: $(cat "$tmp/ar/journal")"
grep -qF -- '--doc' "$tmp/ar/journal" && echoue "cdylib: --doc run"
grep -qF -- '--test avec_cli' "$tmp/ar/journal" && echoue "test with its own feature named by --test"
# Without an integration test: the step fails, a layer does not tolerate an empty folder.
printf '%s\n' '{"packages":[{"name":"cli","targets":[{"kind":["bin"],"crate_types":["bin"],"name":"cli"},{"kind":["test"],"crate_types":["bin"],"name":"functional_cli"}]}]}' >"$tmp/ar/meta"
lancer_ar --host
[[ $code_ar -ne 0 ]] || echoue "without an integration test: the step succeeds"
grep -qF "no integration test in tests/" <<<"$sortie_ar" || echoue "without an integration test: message: $sortie_ar"
printf '%s\n' "$meta_complet" >"$tmp/ar/meta"
for args in "--clean --full" "--full --clean" "--inconnu" "--host --inconnu" "--clean --host"; do
  # shellcheck disable=SC2086
  lancer_ar $args
  [[ $code_ar -eq 2 ]] || echoue "check.sh $args: code $code_ar instead of 2"
  [[ -e $tmp/ar/journal ]] && echoue "check.sh $args: a tool ran"
  [[ $sortie_ar == 'usage: scripts/check.sh [--host] [--full] | --clean' ]] || echoue "check.sh $args: usage: $sortie_ar"
done
# Under the fake Windows, the WSL copy receives `--full` when it is requested.
sortie="$(lancer_fx linux "--host --full")" || echoue "wsl --full: failure: $sortie"
grep -qE -- 'essai-wsl --full$' "$tmp/fx/appels" || echoue "wsl --full: option not passed: $(cat "$tmp/fx/appels")"
sortie="$(lancer_fx linux --host)" || echoue "wsl without --full: failure: $sortie"
grep -qE -- 'essai-wsl --full$' "$tmp/fx/appels" && echoue "wsl without --full: option passed"

# --- couverture: IZANAGI_COVERAGE=1 ---
# Fake npx: it notes its arguments like cargo and npm.
printf '#!/bin/sh\necho "npx $*" >>"%s/journal"\n' "$tmp/ar" >"$tmp/ar/bin/npx"
chmod +x "$tmp/ar/bin/npx"
# Without the variable, no measurement, and the summary is not written.
export GITHUB_STEP_SUMMARY="$tmp/ar/resume.md"
lancer_ar --host --full
[[ $code_ar -eq 0 ]] || echoue "without coverage: code $code_ar: $sortie_ar"
grep -qE 'llvm-cov|--coverage|merge-reports' "$tmp/ar/journal" && echoue "without coverage: a measurement ran: $(cat "$tmp/ar/journal")"
[[ -e $tmp/ar/resume.md ]] && echoue "without coverage: summary written"
# With the variable: the measurement commands, then one summary per component.
export IZANAGI_COVERAGE=1
lancer_ar --host --full
unset IZANAGI_COVERAGE
[[ $code_ar -eq 0 ]] || echoue "coverage: code $code_ar: $sortie_ar"
attendu='cargo llvm-cov clean --workspace
cargo llvm-cov --no-report --workspace --locked --lib --bins
cargo test --workspace --locked --doc
cargo llvm-cov --no-report --workspace --locked --test integ
npm run test:unit -- --coverage --coverage.reportsDirectory=node_modules/.izanagi-coverage/unit --reporter=default --reporter=blob --outputFile.blob=node_modules/.izanagi-coverage/blob/unit.json
cargo llvm-cov --no-report --workspace --locked --features functional --test functional_*
npm run test:projet
cargo llvm-cov report
npx vitest run --merge-reports=node_modules/.izanagi-coverage/blob --coverage --coverage.reporter=text-summary --coverage.reportsDirectory=node_modules/.izanagi-coverage/report'
[[ $(grep -vE '^(cargo (fmt|clippy|metadata)|npm (ci|run (format:check|lint))|gitleaks)' "$tmp/ar/journal") == "$attendu" ]] ||
  echoue "coverage: commands: $(cat "$tmp/ar/journal")"
[[ -f $tmp/ar/resume.md ]] || echoue "coverage: summary not written in GITHUB_STEP_SUMMARY"
for mot in '## Test coverage' '### cli (rust)' '### web (typescript)'; do
  grep -qxF -- "$mot" "$tmp/ar/resume.md" || echoue "coverage: summary without \"$mot\": $(cat "$tmp/ar/resume.md")"
done
grep -qxF '### project' "$tmp/ar/resume.md" && echoue "coverage: the project entry has a summary"
unset GITHUB_STEP_SUMMARY
# Outside the targets: the summary says so instead of staying empty.
sed -i 's/^targets=.*/targets="macos"/' "$tmp/ar/scripts/check.sh"
GITHUB_STEP_SUMMARY="$tmp/ar/resume2.md" IZANAGI_COVERAGE=1 lancer_ar --host --full
[[ $code_ar -eq 0 ]] || echoue "coverage outside the targets: code $code_ar: $sortie_ar"
grep -qF 'not a target, nothing measured' "$tmp/ar/resume2.md" || echoue "coverage outside the targets: summary: $(cat "$tmp/ar/resume2.md" 2>/dev/null)"
sed -i 's/^targets=.*/targets="windows,linux,macos"/' "$tmp/ar/scripts/check.sh"

# --- browser=yes: Playwright on Ubuntu only ---
mkdir "$tmp/nv" "$tmp/nv/bin"
git -C "$tmp/nv" init -q
for outil in npm npx gitleaks; do
  printf '#!/bin/sh\necho "%s $*" >>"%s/journal"\n' "$outil" "$tmp/nv" >"$tmp/nv/bin/$outil"
  chmod +x "$tmp/nv/bin/$outil"
done
printf '%s\n' 'component=web|web|typescript||unit,functional' 'component=api|api|typescript||unit' \
  'functional_project=tests/functional|npx playwright test' browser=yes systems=linux,windows "${base[@]}" >"$tmp/nvv"
"$install" "$tmp/nv" "$tmp/nvv" >/dev/null || echoue "browser=yes: install.sh fails"
[[ $(kv_get "$tmp/nv/.izanagi/config.env" browser) == yes ]] || echoue "config.env: browser=yes not rendered"
mkdir "$tmp/nv/web" "$tmp/nv/api"
ci_nv="$tmp/nv/.github/workflows/ci.yml"
job_check="$(sed -n '/^  check:/,/^  coverage:/p' "$ci_nv")"
job_couverture="$(sed -n '/^  coverage:/,/^  audit:/p' "$ci_nv")"
for mot in 'npx playwright install --with-deps chromium' "if: matrix.os == 'ubuntu-latest'" 'working-directory: web' 'working-directory: .' \
  "IZANAGI_BROWSER: \${{ matrix.os == 'ubuntu-latest' && 'yes' || 'no' }}" 'run: bash scripts/check.sh --host --full'; do
  grep -qF -- "$mot" <<<"$job_check" || echoue "browser=yes: check job without \"$mot\""
done
grep -qF 'working-directory: api' <<<"$job_check" && echoue "browser=yes: Playwright for a component without a functional layer"
[[ $(grep -c '^ *npx playwright install' <<<"$job_check") -eq 2 ]] || echoue "browser=yes: two installs expected in the check job"
grep -qF 'npx playwright install --with-deps chromium' <<<"$job_couverture" || echoue "browser=yes: coverage job without browsers"
grep -qF 'matrix.os' <<<"$job_couverture" && echoue "browser=yes: coverage job conditioned on the matrix"
bash -n "$tmp/nv/scripts/check.sh" || echoue "browser=yes: check.sh invalid"
lancer_nv() {
  rm -f "$tmp/nv/journal"
  set +e
  sortie_nv="$(cd "$tmp/nv" && PATH="$tmp/nv/bin:$PATH" bash scripts/check.sh --host --full 2>&1)"
  code_nv=$?
  set -e
}
# Without IZANAGI_BROWSER: the Playwright steps run.
sed -i 's/^targets=.*/targets="windows,linux,macos"/' "$tmp/nv/scripts/check.sh"
lancer_nv
[[ $code_nv -eq 0 ]] || echoue "browser: code $code_nv: $sortie_nv"
grep -qxF 'npm run test:functional' "$tmp/nv/journal" || echoue "browser: web step not run: $(cat "$tmp/nv/journal")"
grep -qxF 'npx playwright test' "$tmp/nv/journal" || echoue "browser: project entry not run"
grep -qxF -- '-- project: install' <<<"$sortie_nv" && echoue "project entry: install without package-lock.json: $sortie_nv"
# With a lock file at the root, the project entry installs its dependencies before the command.
touch "$tmp/nv/package-lock.json"
lancer_nv
[[ $code_nv -eq 0 ]] || echoue "project entry with a lock file: code $code_nv: $sortie_nv"
[[ $(grep -A1 -xF -- '-- project: install' <<<"$sortie_nv" | tail -1) == '-- project: functional' ]] ||
  echoue "project entry: no install before the command: $sortie_nv"
[[ $(grep -cxF 'npm ci' "$tmp/nv/journal") -eq 3 ]] || echoue "project entry: npm ci of the root missing: $(cat "$tmp/nv/journal")"
# IZANAGI_BROWSER=no: both steps are skipped and return 0.
export IZANAGI_BROWSER=no
lancer_nv
unset IZANAGI_BROWSER
[[ $code_nv -eq 0 ]] || echoue "browser=no: code $code_nv: $sortie_nv"
grep -qxF -- '-- web: functional: no browser on this system, skipped' <<<"$sortie_nv" || echoue "browser=no: web skip: $sortie_nv"
grep -qxF -- '-- project: functional: no browser on this system, skipped' <<<"$sortie_nv" || echoue "browser=no: project skip: $sortie_nv"
grep -qxF -- '-- project: install' <<<"$sortie_nv" && echoue "browser=no: the root installs although the step is skipped: $sortie_nv"
grep -qE 'test:functional|playwright test' "$tmp/nv/journal" && echoue "browser=no: a Playwright step ran"
grep -qxF 'npm run test:unit' "$tmp/nv/journal" || echoue "browser=no: the unit step must run"
# Wrong value: refusal before any write.
mkdir "$tmp/nvx"
printf '%s\n' 'component=web|web|typescript|' browser=peut-etre "${base[@]}" >"$tmp/nvxv"
set +e; "$install" "$tmp/nvx" "$tmp/nvxv" >/dev/null 2>"$tmp/err"; code=$?; set -e
[[ $code -eq 2 ]] || echoue "browser=peut-etre: code $code instead of 2"
grep -qF 'browser "peut-etre" refused: yes or no' "$tmp/err" || echoue "wrong browser: message: $(cat "$tmp/err")"
[[ -z $(ls -A "$tmp/nvx") ]] || echoue "wrong browser: write before the refusal"

# --- TypeScript and Python stacks, dev.sh ---
mkdir "$tmp/t1"
printf '%s
' 'component=api|api|typescript|npm run dev' 'component=web|web|typescript|npm run dev' project=essai spec=s.md test_location=ici >"$tmp/t1v"
sortie="$("$install" "$tmp/t1" "$tmp/t1v")"
[[ $(sed -n '/^  check:/,/^  coverage:/p' "$tmp/t1/.github/workflows/ci.yml" | grep -c 'actions/setup-node') -eq 1 ]] || echoue "setup-node: a single one expected in the check job"
grep -qF 'node-version: lts/*' "$tmp/t1/.github/workflows/ci.yml" || echoue "ci.yml: node-version"
grep -qF 'cache: npm' "$tmp/t1/.github/workflows/ci.yml" && echoue "ci.yml: npm cache without cache-dependency-path"
[[ $(grep -c '^# --- component' "$tmp/t1/scripts/check.sh") -eq 2 ]] || echoue "check.sh: two sections"
grep -qF 'npm ci' "$tmp/t1/scripts/check.sh" || echoue "check.sh: npm ci"
grep -qF 'npm run format:check' "$tmp/t1/scripts/check.sh" || echoue "check.sh: format:check"
bash -n "$tmp/t1/scripts/check.sh" || echoue "check.sh typescript invalide"
[[ -x $tmp/t1/scripts/dev.sh ]] || echoue "dev.sh missing or not executable"
grep -qxF '(cd "api" && npm run dev) &' "$tmp/t1/scripts/dev.sh" || echoue "dev.sh: api launch"
grep -qxF '(cd "web" && npm run dev) &' "$tmp/t1/scripts/dev.sh" || echoue "dev.sh: web launch"
grep -qF 'trap stop_all EXIT' "$tmp/t1/scripts/dev.sh" || echoue "dev.sh: trap"
bash -n "$tmp/t1/scripts/dev.sh" || echoue "dev.sh invalide"
grep -qF 'kill 0' "$tmp/t1/scripts/dev.sh" && echoue "dev.sh: kill 0 left"
grep -qxF 'pids+=("$!")' "$tmp/t1/scripts/dev.sh" || echoue "dev.sh: PID not noted"
grep -qF 'taskkill' "$tmp/t1/scripts/dev.sh" || echoue "dev.sh: taskkill missing"
# No launch: dev.sh refuses to run empty.
mkdir "$tmp/t4"
printf '%s
' 'component=a|a|typescript|' 'component=b|b|typescript|' project=essai spec=s.md test_location=ici >"$tmp/t4v"
"$install" "$tmp/t4" "$tmp/t4v" >/dev/null
set +e; "$tmp/t4/scripts/dev.sh" 2>"$tmp/err"; code=$?; set -e
[[ $code -eq 1 ]] || echoue "dev.sh without a launch: code $code"
grep -qF 'no component to start' "$tmp/err" || echoue "dev.sh without a launch: message"
# review_excluded: union of the stacks, without duplicates.
mkdir "$tmp/t5"
printf '%s
' 'component=cli|cli|rust|' 'component=web|web|typescript|' project=essai spec=s.md test_location=ici >"$tmp/t5v"
"$install" "$tmp/t5" "$tmp/t5v" >/dev/null
grep -qF '`Cargo.lock`' "$tmp/t5/docs/CODING_STANDARDS.md" || echoue "review_excluded: Cargo.lock"
[[ $(kv_get "$tmp/t5/.izanagi/config.env" mutation) == yes ]] || echoue "config.env: mutation for rust and typescript"
grep -qF '`package-lock.json`' "$tmp/t5/docs/CODING_STANDARDS.md" || echoue "review_excluded: package-lock.json"
[[ $(grep -o 'docs/plans/' "$tmp/t5/docs/CODING_STANDARDS.md" | wc -l) -eq $(grep -o 'docs/plans/' "$tmp/t1/docs/CODING_STANDARDS.md" | wc -l) ]] || echoue "review_excluded: duplicate"
[[ $(kv_get "$tmp/t1/.izanagi/config.env" manual_test) == scripts/dev.sh ]] || echoue "config.env: dev.sh manual test"
grep -qF '`package-lock.json`' "$tmp/t1/docs/CODING_STANDARDS.md" || echoue "CODING_STANDARDS.md: package-lock.json"

# The values file wins over dev.sh's default manual test.
mkdir "$tmp/t2"
printf '%s
' 'component=api|api|typescript|npm run dev' 'component=web|web|typescript|' project=essai spec=s.md test_location=ici 'manual_test=npm start' >"$tmp/t2v"
"$install" "$tmp/t2" "$tmp/t2v" >/dev/null
[[ $(kv_get "$tmp/t2/.izanagi/config.env" manual_test) == 'npm start' ]] || echoue "manual_test of the values file ignored"
grep -qF '"web"' "$tmp/t2/scripts/dev.sh" && echoue "dev.sh starts a component without a launch"

mkdir "$tmp/t3"
printf '%s
' 'component=outil|.|python|' project=essai spec=s.md test_location=ici manual_test=x >"$tmp/t3v"
"$install" "$tmp/t3" "$tmp/t3v" >/dev/null
grep -qF 'uv sync --locked' "$tmp/t3/scripts/check.sh" || echoue "check.sh: uv sync"
grep -qF 'uv run ruff check' "$tmp/t3/scripts/check.sh" || echoue "check.sh: ruff check"
grep -qF 'astral-sh/setup-uv' "$tmp/t3/.github/workflows/ci.yml" || echoue "ci.yml: setup-uv"
bash -n "$tmp/t3/scripts/check.sh" || echoue "check.sh python invalide"
[[ -e $tmp/t3/scripts/dev.sh ]] && echoue "dev.sh set up with a single component"

# Stack without a template: section to write, and the script stays executable.
mkdir "$tmp/m3"
printf '%s\n' 'component=outil|.|zig|' "${base[@]}" >"$tmp/m3v"
sortie="$("$install" "$tmp/m3" "$tmp/m3v")"
grep -qxF 'to write   outil (zig)' <<<"$sortie" || echoue "to write: $sortie"
grep -qxF '    # TO WRITE: outil (zig), format, lint' "$tmp/m3/scripts/check.sh" || echoue "section to write"
grep -qxF '    # TO WRITE: outil (zig), unit layer' "$tmp/m3/scripts/check.sh" || echoue "unit layer to write"
[[ $(kv_get "$tmp/m3/.izanagi/config.env" mutation) == no ]] || echoue "config.env: mutation for a stack without a template"
mkdir "$tmp/mx"
printf '%s\n' 'component=cli|cli|rust|' 'component=outil|outil|zig|' "${base[@]}" >"$tmp/mxv"
"$install" "$tmp/mx" "$tmp/mxv" >/dev/null
[[ $(kv_get "$tmp/mx/.izanagi/config.env" mutation) == no ]] || echoue "config.env: mutation with a stack without a template among others"
sed -i 's/^.*# TO WRITE.*$/    true/' "$tmp/m3/scripts/check.sh"
(cd "$tmp/m3" && scripts/check.sh --host >/dev/null) || echoue "check.sh --host with true"
sed -i 's/^    true$/    false/' "$tmp/m3/scripts/check.sh"
if (cd "$tmp/m3" && scripts/check.sh --host >/dev/null 2>&1); then echoue "check.sh --host with false succeeds"; fi
set +e; (cd "$tmp/m3" && scripts/check.sh --inconnu >/dev/null 2>&1); code=$?; set -e
[[ $code -eq 2 ]] || echoue "unknown option: code $code"

# Path with a space.
mkdir -p "$tmp/m4/apps/mon front"
printf '%s\n' 'component=web|apps/mon front|zig|' "${base[@]}" >"$tmp/m4v"
"$install" "$tmp/m4" "$tmp/m4v" >/dev/null
sed -i "s|^.*# TO WRITE.*\$|    pwd > \"$tmp/m4/vu\"|" "$tmp/m4/scripts/check.sh"
(cd "$tmp/m4" && scripts/check.sh --host >/dev/null) || echoue "path with a space: failure"
[[ $(cat "$tmp/m4/vu") == */apps/mon\ front ]] || echoue "path with a space: $(cat "$tmp/m4/vu")"

# Refusal before writing: invalid component name, unknown system.
for ligne in 'component=Web|.|rust|' 'systems=linux,bsd' 'component=a|a"b|rust|' 'component=a|a$b|rust|' 'component=a|a`b|rust|' 'component=a|a\b|rust|'; do
  mkdir "$tmp/m5"
  printf '%s\n' "$ligne" "${base[@]}" >"$tmp/m5v"
  [[ $ligne == systems=* ]] && printf '%s\n' 'component=cli|.|rust|' "$ligne" "${base[@]}" >"$tmp/m5v"
  if "$install" "$tmp/m5" "$tmp/m5v" 2>"$tmp/err"; then echoue "$ligne accepted"; fi
  grep -q 'refused' "$tmp/err" || echoue "$ligne: message without a refusal"
  [[ -z $(ls -A "$tmp/m5") ]] || echoue "$ligne: write despite the refusal"
  rm -rf "$tmp/m5"
done

# Neither component nor stack: no check.sh and no CI.
mkdir "$tmp/m6"
printf '%s\n' "${base[@]}" >"$tmp/m6v"
sortie="$("$install" "$tmp/m6" "$tmp/m6v")"
grep -qxF 'components: none' <<<"$sortie" || echoue "without a component: $sortie"
[[ -e $tmp/m6/scripts/check.sh || -e $tmp/m6/.github/workflows/ci.yml ]] && echoue "check.sh or ci.yml set up without a component"

# Branch with `,` and `#`, allowed by git: the CI keeps it as a single entry.
mkdir "$tmp/b"
printf 'pile=rust\nproject=essai\nbranch=feat/x,y#z\nspec=s.md\ntest_location=ici\n' >"$tmp/y"
"$install" "$tmp/b" "$tmp/y" >/dev/null
grep -qxF '    branches: ["feat/x,y#z"]' "$tmp/b/.github/workflows/ci.yml" || echoue "ci.yml: branch not quoted"

# Branch with `"` or `\`: refused before any write.
for branche in 'a"b' 'a\b'; do
  mkdir "$tmp/c"
  printf 'pile=rust\nproject=essai\nbranch=%s\nspec=s.md\ntest_location=ici\n' "$branche" >"$tmp/z"
  if "$install" "$tmp/c" "$tmp/z" 2>"$tmp/err"; then echoue "branch $branche accepted"; fi
  grep -q 'refused' "$tmp/err" || echoue "branch $branche: message without a refusal"
  [[ -z $(ls -A "$tmp/c") ]] || echoue "branch $branche: write despite the refusal"
  rm -rf "$tmp/c"
done

mkdir "$tmp/q"
printf 'pile=rust\nproject=essai\n' >"$tmp/w"
if "$install" "$tmp/q" "$tmp/w" 2>"$tmp/err"; then echoue "missing value accepted"; fi
grep -q 'spec' "$tmp/err" || echoue "message without the missing key"
[[ -z $(ls -A "$tmp/q") ]] || echoue "write despite a missing value"

# --- harness.md ---
grep -qxF -- '- component: cli | . | rust | cargo run' "$tmp/m1/docs/agents/harness.md" || echoue "harness.md: component line"
grep -qxF -- '- **Target systems**: linux,windows.' "$tmp/m1/docs/agents/harness.md" || echoue "harness.md: systems"
grep -qF '| cli | `.` | rust | `cargo run` |' "$tmp/m1/docs/agents/harness.md" || echoue "harness.md: table"
grep -q '{{' "$tmp/m1/docs/agents/harness.md" && echoue "harness.md keeps a {{"
[[ -f $tmp/m6/docs/agents/harness.md ]] || echoue "harness.md missing without a component"
grep -q '^- component:' "$tmp/m6/docs/agents/harness.md" && echoue "harness.md: component line without a component"
grep -qF 'No component yet' "$tmp/m6/docs/agents/harness.md" || echoue "harness.md: note of the empty table"
grep -qxF -- '- component: a | a | typescript |' "$tmp/t4/docs/agents/harness.md" || echoue "harness.md: trailing space without a launch"

# --- test layers ---
# Without a fifth field, a component only has the unit layer.
grep -qF 'Couches de test** :' "$tmp/m1/docs/agents/harness.md" && echoue "harness.md keeps the Couches de test line"
grep -qxF -- '- layer: cli | unit | src | cargo test --workspace --locked --lib --bins, then --doc' "$tmp/m1/docs/agents/harness.md" ||
  echoue "harness.md: default unit layer"
grep -q -- '- layer: cli | integration' "$tmp/m1/docs/agents/harness.md" && echoue "harness.md: undeclared integration layer"
grep -qF 'echo "-- cli: unit"' "$tmp/m1/scripts/check.sh" || echoue "check.sh: default unit step"
grep -qE -- '-- [a-z]+ : tests"' "$tmp/m1/scripts/check.sh" && echoue "check.sh keeps the tests step"
grep -qE -- '-- cli: (integration|functional)' "$tmp/m1/scripts/check.sh" && echoue "check.sh: undeclared layer rendered"
grep -qF 'verify_cli_functional' "$tmp/m1/scripts/check.sh" && echoue "check.sh: functional function without the layer"
[[ $(sed -n '/^verify_all_full() {/,/^}/p' "$tmp/m1/scripts/check.sh") == $'verify_all_full() {\n  :\n}' ]] ||
  echoue "check.sh: verify_all_full not empty without a functional layer"
grep -q '^couches=' "$racine/templates/core/defaults.env" && echoue "defaults.env keeps the couches key"

# One component of each stack with the three layers, a unit-only component,
# and the project's functional entry.
mkdir "$tmp/co"
trois=unit,integration,functional
printf '%s\n' "component=cli|cli|rust||$trois" "component=web|web|typescript|npm run dev|$trois" \
  "component=ml|ml|python||$trois" "component=outil|outil|zig||$trois" 'component=noyau|noyau|rust||unit' \
  'functional_project=tests/functional|npx playwright test' "${base[@]}" >"$tmp/cov"
"$install" "$tmp/co" "$tmp/cov" >/dev/null || echoue "three layers: install.sh fails"
check_co="$tmp/co/scripts/check.sh"
bash -n "$check_co" || echoue "three layers: check.sh invalid"
# fonction <name>: the rendered body of a check.sh function.
fonction() { sed -n "/^$1() {/,/^}/p" "$check_co"; }
for ligne in \
  'verify_cli|echo "-- cli: unit"' \
  'verify_cli|unit_targets=(--lib --bins)' \
  'verify_cli|cargo test --workspace --locked "${unit_targets[@]}"' \
  'verify_cli|cargo test --workspace --locked --doc' \
  'verify_cli|echo "-- cli: integration"' \
  'verify_cli|cargo test --workspace --locked "${integration_tests[@]}"' \
  'verify_cli_functional|cd "cli"' \
  'verify_cli_functional|echo "-- cli: functional"' \
  "verify_cli_functional|cargo test --workspace --locked --features functional --test 'functional_*'" \
  'verify_web|npm run test:unit' \
  'verify_web|npm run test:integration' \
  'verify_web_functional|cd "web"' \
  'verify_web_functional|npm run test:functional' \
  'verify_ml|uv run pytest tests/unit' \
  'verify_ml|uv run pytest tests/integration' \
  'verify_ml_functional|uv run pytest tests/functional' \
  'verify_outil|# TO WRITE: outil (zig), unit layer' \
  'verify_outil|# TO WRITE: outil (zig), integration layer' \
  'verify_outil_functional|# TO WRITE: outil (zig), functional layer' \
  'verify_noyau|echo "-- noyau: unit"' \
  'verify_project_functional|echo "-- project: functional"' \
  'verify_project_functional|npx playwright test'; do
  fonction "${ligne%%|*}" | grep -qF -- "${ligne#*|}" || echoue "three layers: ${ligne%%|*} without \"${ligne#*|}\""
done
fonction verify_cli | grep -qF -- '--features functional' && echoue "three layers: verify_cli runs the functional layer"
fonction verify_noyau | grep -qF 'integration' && echoue "unit only: integration step rendered"
grep -qF 'verify_noyau_functional' "$check_co" && echoue "unit only: functional function rendered"
[[ $(fonction verify_all_full) == $'verify_all_full() {\n  verify_cli_functional\n  verify_web_functional\n  verify_ml_functional\n  verify_outil_functional\n  verify_project_functional\n}' ]] ||
  echoue "three layers: verify_all_full: $(fonction verify_all_full)"
[[ $(grep -c '# --- component ' "$check_co") -eq 5 ]] || echoue "three layers: one component marker per component"
# Coverage of the Python stack and of a stack without a template, and no browser guard without browser=yes.
for ligne in \
  'verify_ml|uv run --with pytest-cov==7.1.0 pytest tests/unit --cov --cov-append --cov-report=' \
  'verify_ml|uv run --with pytest-cov==7.1.0 pytest tests/integration --cov --cov-append --cov-report=' \
  'verify_ml_functional|uv run --with pytest-cov==7.1.0 pytest tests/functional --cov --cov-append --cov-report=' \
  'verify_web_functional|npm run test:functional' \
  'prepare_coverage|(cd "cli" && cargo llvm-cov clean --workspace)' \
  'prepare_coverage|rm -rf "web/node_modules/.izanagi-coverage"' \
  'prepare_coverage|rm -f "ml/.coverage"' \
  'summarize_coverage|component_coverage cli rust "cli" cargo llvm-cov report' \
  'summarize_coverage|component_coverage ml python "ml" uv run --with pytest-cov==7.1.0 coverage report' \
  'summarize_coverage|component_coverage outil zig "outil" echo "no coverage measurement for zig"'; do
  fonction "${ligne%%|*}" | grep -qF -- "${ligne#*|}" || echoue "coverage: ${ligne%%|*} without \"${ligne#*|}\""
done
fonction verify_web_functional | grep -qF -- '--coverage' && echoue "coverage: the TypeScript functional step measures (Playwright possible)"
grep -qF '${IZANAGI_BROWSER' "$check_co" && echoue "without browser=yes: browser guard rendered"
grep -qE -- '-- [a-z]+ : tests"' "$check_co" && echoue "three layers: tests step left"
harness_co="$tmp/co/docs/agents/harness.md"
grep -qxF '## Test layers' "$harness_co" || echoue "harness.md: Test layers section"
grep -qxF '| Component | Layer | Folder | Command |' "$harness_co" || echoue "harness.md: layers table"
grep -qxF '| noyau | integration | not applicable | not applicable |' "$harness_co" || echoue "harness.md: layer not applicable"
for ligne in \
  '- layer: cli | unit | cli/src | cargo test --workspace --locked --lib --bins, then --doc' \
  "- layer: cli | integration | cli/tests | cargo test --workspace --locked --test <name>, for each test outside functional_*" \
  "- layer: cli | functional | cli/tests/functional_*.rs | cargo test --workspace --locked --features functional --test 'functional_*'" \
  '- layer: web | unit | web/src | npm run test:unit' \
  '- layer: web | integration | web/tests/integration | npm run test:integration' \
  '- layer: web | functional | web/tests/functional | npm run test:functional' \
  '- layer: ml | unit | ml/tests/unit | uv run pytest tests/unit' \
  '- layer: ml | integration | ml/tests/integration | uv run pytest tests/integration' \
  '- layer: ml | functional | ml/tests/functional | uv run pytest tests/functional' \
  '- layer: outil | unit | to define | to define' \
  '- layer: noyau | unit | noyau/src | cargo test --workspace --locked --lib --bins, then --doc' \
  '- layer: project | functional | tests/functional | npx playwright test'; do
  grep -qxF -- "$ligne" "$harness_co" || echoue "harness.md: line \"$ligne\" missing"
done
[[ $(grep -c '^- layer: ' "$harness_co") -eq 14 ]] || echoue "harness.md: 14 layer lines expected"
grep -q '^- layer: noyau | integration' "$harness_co" && echoue "harness.md: undeclared layer listed"
# The contract keeps its component lines.
grep -qxF -- '- component: web | web | typescript | npm run dev' "$harness_co" || echoue "harness.md: component line with layers"

# Unknown layer: refusal before any write, code 1.
mkdir "$tmp/ci"
printf '%s\n' 'component=cli|.|rust||unit,e2e' "${base[@]}" >"$tmp/civ"
set +e; "$install" "$tmp/ci" "$tmp/civ" >/dev/null 2>"$tmp/err"; code=$?; set -e
[[ $code -eq 1 ]] || echoue "unknown layer: code $code instead of 1"
grep -qxF 'install.sh: layer "e2e" of component cli refused' "$tmp/err" || echoue "unknown layer: message: $(cat "$tmp/err")"
[[ -z $(ls -A "$tmp/ci") ]] || echoue "unknown layer: write despite the refusal"

# Reserved stack, even with a `component=` line: refusal before any write.
for p in core code vault multi ../rust; do
  rm -rf "$tmp/pr" && mkdir "$tmp/pr"
  printf '%s\n' "pile=$p" 'component=app|.|rust|' "${base[@]}" >"$tmp/prv"
  set +e; "$install" "$tmp/pr" "$tmp/prv" >/dev/null 2>"$tmp/err"; code=$?; set -e
  [[ $code -eq 2 ]] || echoue "stack $p: code $code instead of 2"
  grep -qxF "install.sh: stack \"$p\" refused" "$tmp/err" || echoue "stack $p: message: $(cat "$tmp/err")"
  [[ -z $(ls -A "$tmp/pr") ]] || echoue "stack $p: write despite the refusal"
done

# An empty value keeps its `key=` line: the next line does not stick to it.
mkdir "$tmp/cle-vide"
printf 'pile=rust\nproject=Essai\nspec=s.md\ntest_location=ici\n' >"$tmp/cle-vide-v"
"$install" "$tmp/cle-vide" "$tmp/cle-vide-v" >/dev/null
grep -qxF 'sensitive_paths=' "$tmp/cle-vide/.izanagi/config.env" || echoue "empty value: the sensitive_paths= line is missing or carries a value"
[[ $(grep -A1 '^sensitive_paths=' "$tmp/cle-vide/.izanagi/config.env" | tail -1) == version_file=* ]] || echoue "empty value: the next line is stuck or lost"
printf 'sensitive_paths=db/*, src/auth/*\n' >>"$tmp/cle-vide-v"
mkdir "$tmp/cle-pleine"
"$install" "$tmp/cle-pleine" "$tmp/cle-vide-v" >/dev/null
grep -qxF 'sensitive_paths=db/*, src/auth/*' "$tmp/cle-pleine/.izanagi/config.env" || echoue "given sensitive_paths is not rendered"

# Old `to define` command (the 0.7.0 migration writes it when check.sh had no
# `tests` step): ignored, check.sh does not run it as a command.
mkdir "$tmp/ap"
printf '%s\n' 'component=app|.|python||unit|to define' "${base[@]}" >"$tmp/apv"
"$install" "$tmp/ap" "$tmp/apv" >/dev/null
grep -qF 'to define' "$tmp/ap/scripts/check.sh" && echoue "old \"to define\" rendered in check.sh: $(grep -nF 'to define' "$tmp/ap/scripts/check.sh")"
grep -qF 'uv run pytest tests/unit' "$tmp/ap/scripts/check.sh" || echoue "old \"to define\": template command missing"

# --- release-notes.sh: the section of a version in CHANGELOG.md ---
mkdir "$tmp/nd"
"$install" "$tmp/nd" "$tmp/v" >/dev/null
[[ -x $tmp/nd/scripts/release-notes.sh ]] || echoue "release-notes.sh missing or not executable"
bash -n "$tmp/nd/scripts/release-notes.sh" || echoue "release-notes.sh invalide"
grep -qF '{{' "$tmp/nd/scripts/release-notes.sh" && echoue "release-notes.sh keeps a {{"
cat >"$tmp/nd/CHANGELOG.md" <<'FIN'
# Journal des modifications

## [Non publié]

### Ajouté

- Une chose à venir.

## [0.2.0] - 2026-11-20

### Ajouté

- Le deuxième ajout.

### Corrigé

- Une correction.

## [0.1.0] - 2026-11-01

### Ajouté

- Le premier ajout.
FIN
lancer_nd() {
  set +e
  sortie_nd="$(cd "$tmp/nd" && bash scripts/release-notes.sh "$@" 2>"$tmp/nd-err")"
  code_nd=$?
  set -e
}
lancer_nd 0.2.0
[[ $code_nd -eq 0 ]] || echoue "release-notes 0.2.0: code $code_nd"
attendu_nd=$'### Ajouté\n\n- Le deuxième ajout.\n\n### Corrigé\n\n- Une correction.'
[[ $sortie_nd == "$attendu_nd" ]] || echoue "release-notes 0.2.0: output: $sortie_nd"
lancer_nd 0.1.0
[[ $code_nd -eq 0 ]] || echoue "release-notes 0.1.0: code $code_nd"
[[ $sortie_nd == $'### Ajouté\n\n- Le premier ajout.' ]] || echoue "release-notes 0.1.0: output: $sortie_nd"
for arg_nd in "Non publié" 1.2 v0.2.0 0.2.0.1 ""; do
  lancer_nd "$arg_nd"
  [[ $code_nd -eq 2 ]] || echoue "release-notes \"$arg_nd\": code $code_nd instead of 2"
  [[ $(cat "$tmp/nd-err") == 'usage: scripts/release-notes.sh <X.Y.Z>' ]] || echoue "release-notes \"$arg_nd\": usage: $(cat "$tmp/nd-err")"
done
lancer_nd
[[ $code_nd -eq 2 ]] || echoue "release-notes without an argument: code $code_nd instead of 2"
lancer_nd 0.3.0
[[ $code_nd -eq 1 ]] || echoue "release-notes 0.3.0: code $code_nd instead of 1"
[[ $(cat "$tmp/nd-err") == "release-notes.sh: CHANGELOG.md has no section [0.3.0]" ]] || echoue "release-notes 0.3.0: message: $(cat "$tmp/nd-err")"
# An empty section counts as missing.
printf '## [0.4.0] - 2026-12-01\n\n## [0.3.0] - 2026-11-25\n\n- x\n' >"$tmp/nd/CHANGELOG.md"
lancer_nd 0.4.0
[[ $code_nd -eq 1 ]] || echoue "release-notes empty section: code $code_nd instead of 1"
# CRLF file: the output keeps no carriage return.
printf '## [0.2.0] - 2026-11-20\r\n\r\n- Un ajout.\r\n\r\n## [0.1.0] - 2026-11-01\r\n\r\n- Un autre.\r\n' >"$tmp/nd/CHANGELOG.md"
lancer_nd 0.2.0
[[ $code_nd -eq 0 && $sortie_nd == '- Un ajout.' ]] || echoue "release-notes CRLF: code $code_nd, output: $sortie_nd"
rm "$tmp/nd/CHANGELOG.md"
lancer_nd 0.2.0
[[ $code_nd -eq 1 ]] || echoue "release-notes without CHANGELOG.md: code $code_nd instead of 1"
[[ $(cat "$tmp/nd-err") == 'release-notes.sh: CHANGELOG.md missing' ]] || echoue "release-notes without CHANGELOG.md: message: $(cat "$tmp/nd-err")"

# --- release.yml: the deliverable of the application type ---
# controle_release <file>: `permissions: {}` at the top, one `permissions:` line per
# job, each action pinned by SHA, no `${{` in a `run:` (inline or in a block).
controle_release() {
  local f="$1" ecarts
  [[ -f $f ]] || echoue "$f missing"
  grep -qx 'permissions: {}' "$f" || echoue "$f: no \"permissions: {}\" at the top"
  ecarts="$(awk '
    /^jobs:$/ { dans = 1; next }
    dans && /^  [a-z][a-z0-9_-]*:$/ { if (job != "" && !perm) print "job " job " sans permissions"; job = $1; perm = 0 }
    dans && /^    permissions:/ { perm = 1 }
    END { if (job != "" && !perm) print "job " job " sans permissions" }' "$f")"
  [[ -z $ecarts ]] || echoue "$f: $ecarts"
  ecarts="$(grep -hE '^[[:space:]]*-?[[:space:]]*uses:' "$f" | grep -vE '@[0-9a-f]{40} # ' || true)"
  [[ -z $ecarts ]] || echoue "$f: unpinned actions: $ecarts"
  ecarts="$(awk '
    bloc && match($0, /^ */) && RLENGTH <= retrait && $0 !~ /^ *$/ { bloc = 0 }
    bloc && /\$\{\{/ { print }
    /^ *(- )?run: *\|/ { bloc = 1; match($0, /^ */); retrait = RLENGTH; next }
    /^ *(- )?run: / && /\$\{\{/ { print }' "$f")"
  [[ -z $ecarts ]] || echoue "$f: expression in a run:: $ecarts"
}
# job_release <file> <job>: the job's lines, up to the next job.
job_release() { sed -n "/^  $2:\$/,/^  [a-z][a-z0-9_-]*:\$/p" "$1"; }
# jobs_release <file>: the names of the jobs, one per line.
jobs_release() { sed -n '/^jobs:$/,$p' "$1" | sed -n 's/^  \([a-z][a-z0-9_-]*\):$/\1/p'; }

# Project set up at the start, without a type: verify and release only.
controle_release "$tmp/p/.github/workflows/release.yml"
[[ $(jobs_release "$tmp/p/.github/workflows/release.yml") == $'verify\nrelease' ]] ||
  echoue "release.yml without a type: jobs: $(jobs_release "$tmp/p/.github/workflows/release.yml")"
grep -qE '\{\{[a-z_]+\}\}' "$tmp/p/.github/workflows/release.yml" && echoue "release.yml keeps a {{key}}"

# Rust cli on linux and windows: one archive per system, nothing on a registry.
mkdir "$tmp/rl1"
printf '%s\n' 'component=cli|.|rust|' type=cli systems=linux,windows "${base[@]}" >"$tmp/rl1v"
"$install" "$tmp/rl1" "$tmp/rl1v" >/dev/null
rl="$tmp/rl1/.github/workflows/release.yml"
controle_release "$rl"
[[ $(jobs_release "$rl") == $'verify\nbinaries-cli\nrelease' ]] || echoue "rust cli: jobs: $(jobs_release "$rl")"
grep -qxF '    tags: ["v*"]' "$rl" || echoue "rust cli: release.yml does not start on the push of a v* tag"
for mot in 'cargo pkgid' 'TAG: ${{ github.ref_name }}' 'bash scripts/release-notes.sh "$VERSION" >notes.md' \
  "::error::release.yml: the tag \$TAG does not equal the version \$VERSION of the version file"; do
  job_release "$rl" verify | grep -qF -- "$mot" || echoue "rust cli: verify without \"$mot\""
done
job_binaires="$(job_release "$rl" binaries-cli)"
for mot in 'cargo build --release --locked' '- { system: linux, os: ubuntu-latest }' '- { system: windows, os: windows-latest }' \
  'needs: verify' 'contents: read' 'cli-$TAG-$SYSTEM.tar.gz' 'target/release'; do
  grep -qF -- "$mot" <<<"$job_binaires" || echoue "rust cli: binaries without \"$mot\""
done
[[ $(grep -c '{ system: ' <<<"$job_binaires") -eq 2 ]] || echoue "rust cli: two systems expected"
grep -qF 'id-token' "$rl" && echoue "rust cli: id-token without publishing"
job_rel="$(job_release "$rl" release)"
for mot in 'contents: write' 'needs: [verify, binaries-cli]' 'gh release create "$TAG" --verify-tag --notes-file delivery/notes.md' 'GH_TOKEN: ${{ github.token }}'; do
  grep -qF -- "$mot" <<<"$job_rel" || echoue "rust cli: release without \"$mot\""
done

# Python library: publishing on PyPI, without an archive.
mkdir "$tmp/rl2"
printf '%s\n' 'component=lib|.|python|' type=library "${base[@]}" >"$tmp/rl2v"
"$install" "$tmp/rl2" "$tmp/rl2v" >/dev/null
rl="$tmp/rl2/.github/workflows/release.yml"
controle_release "$rl"
[[ $(jobs_release "$rl") == $'verify\npublish-lib\nrelease' ]] || echoue "python library: jobs: $(jobs_release "$rl")"
job_pub="$(job_release "$rl" publish-lib)"
for mot in 'id-token: write' 'contents: read' 'needs: verify' 'uv build' 'uv publish' 'astral-sh/setup-uv@'; do
  grep -qF -- "$mot" <<<"$job_pub" || echoue "python library: publish without \"$mot\""
done
job_release "$rl" verify | grep -qF 'uv version --short' || echoue "python library: version by uv"
[[ $(grep -cxF '      id-token: write' "$rl") -eq 1 ]] || echoue "python library: id-token outside the publish job"

# Library with three stacks: one publishing job per component, on its registry.
mkdir "$tmp/rl3"
printf '%s\n' 'component=noyau|noyau|rust|' 'component=web|web|typescript|' 'component=py|py|python|' type=library \
  version_component=web "${base[@]}" >"$tmp/rl3v"
"$install" "$tmp/rl3" "$tmp/rl3v" >/dev/null
rl="$tmp/rl3/.github/workflows/release.yml"
controle_release "$rl"
[[ $(jobs_release "$rl") == $'verify\npublish-noyau\npublish-web\npublish-py\nrelease' ]] || echoue "library with three stacks: jobs: $(jobs_release "$rl")"
for ligne in \
  'publish-noyau|rust-lang/crates-io-auth-action@' 'publish-noyau|CARGO_REGISTRY_TOKEN: ${{ steps.auth.outputs.token }}' \
  'publish-noyau|cargo publish --locked' 'publish-noyau|working-directory: noyau' \
  'publish-web|actions/setup-node@' 'publish-web|registry-url: https://registry.npmjs.org' 'publish-web|npm install -g npm@11.21.3' \
  'publish-web|npm ci' 'publish-web|npm publish' 'publish-web|working-directory: web' \
  'publish-py|uv publish' 'publish-py|working-directory: py' \
  'verify|node -p "require('"'"'./package.json'"'"').version"' 'verify|working-directory: web'; do
  job_release "$rl" "${ligne%%|*}" | grep -qF -- "${ligne#*|}" || echoue "library with three stacks: ${ligne%%|*} without \"${ligne#*|}\""
done
[[ $(grep -cxF '      id-token: write' "$rl") -eq 3 ]] || echoue "library with three stacks: id-token per publishing job"
job_release "$rl" verify | grep -qE 'cargo pkgid|uv version' && echoue "library with three stacks: version read outside version_component"
job_release "$rl" release | grep -qF 'needs: [verify, publish-noyau, publish-web, publish-py]' || echoue "library with three stacks: needs of release"

# cli with two components, Rust and Python: an archive for one, PyPI for the other.
mkdir "$tmp/rl4"
printf '%s\n' 'component=moteur|moteur|rust|' 'component=outil|outil|python|' type=cli systems=linux,windows,macos \
  version_component=outil "${base[@]}" >"$tmp/rl4v"
"$install" "$tmp/rl4" "$tmp/rl4v" >/dev/null
rl="$tmp/rl4/.github/workflows/release.yml"
controle_release "$rl"
[[ $(jobs_release "$rl") == $'verify\nbinaries-moteur\npublish-outil\nrelease' ]] || echoue "cli with two stacks: jobs: $(jobs_release "$rl")"
[[ $(job_release "$rl" binaries-moteur | grep -c '{ system: ') -eq 3 ]] || echoue "cli with two stacks: three systems expected"
job_release "$rl" binaries-moteur | grep -qF 'working-directory: moteur' || echoue "cli with two stacks: binaries outside the component's folder"
job_release "$rl" verify | grep -qF 'uv version --short' || echoue "cli with two stacks: version of outil"
job_release "$rl" verify | grep -qF 'cargo pkgid' && echoue "cli with two stacks: version read in moteur"
# An empty line separates two deliverable jobs (the job's comment follows the empty line).
[[ $(sed -n '/^  binaries-moteur:$/,/^  publish-outil:$/p' "$rl" | grep -c '^$') -eq 1 ]] || echoue "cli with two stacks: jobs stuck together"
# A publication on a registry cannot be undone: it waits for the binaries.
job_release "$rl" publish-outil | grep -qxF '    needs: [verify, binaries-moteur]' ||
  echoue "cli with two stacks: publish does not wait for the binaries: $(job_release "$rl" publish-outil | grep needs)"
job_release "$rl" binaries-moteur | grep -qxF '    needs: verify' || echoue "cli with two stacks: needs of the binaries"

# Library of a stack without a publishing template: a job to write, which fails.
mkdir "$tmp/rl9"
printf '%s\n' 'component=lib|.|go|' type=library "${base[@]}" >"$tmp/rl9v"
"$install" "$tmp/rl9" "$tmp/rl9v" >/dev/null
rl="$tmp/rl9/.github/workflows/release.yml"
controle_release "$rl"
[[ $(jobs_release "$rl") == $'verify\npublish-lib\nrelease' ]] || echoue "go library: jobs: $(jobs_release "$rl")"
for mot in '# TO WRITE: publishing of lib (go)' 'echo "::error::release.yml: publishing of lib to write for go"' 'exit 1' 'needs: verify' 'contents: read'; do
  job_release "$rl" publish-lib | grep -qF -- "$mot" || echoue "go library: publish without \"$mot\""
done
job_release "$rl" release | grep -qF 'needs: [verify, publish-lib]' || echoue "go library: needs of release"

# TypeScript api: verify and release only.
mkdir "$tmp/rl5"
printf '%s\n' 'component=api|.|typescript|' type=api "${base[@]}" >"$tmp/rl5v"
"$install" "$tmp/rl5" "$tmp/rl5v" >/dev/null
rl="$tmp/rl5/.github/workflows/release.yml"
controle_release "$rl"
[[ $(jobs_release "$rl") == $'verify\nrelease' ]] || echoue "api: jobs: $(jobs_release "$rl")"
job_release "$rl" release | grep -qF 'needs: [verify]' || echoue "api: needs of release"
grep -qF 'id-token' "$rl" && echoue "api: id-token"

# game: a deliverable to write, which fails.
mkdir "$tmp/rl6"
printf '%s\n' 'component=jeu|.|rust|' type=game "${base[@]}" >"$tmp/rl6v"
"$install" "$tmp/rl6" "$tmp/rl6v" >/dev/null
rl="$tmp/rl6/.github/workflows/release.yml"
controle_release "$rl"
[[ $(jobs_release "$rl") == $'verify\ndeliverable\nrelease' ]] || echoue "game: jobs: $(jobs_release "$rl")"
for mot in '# TO WRITE: deliverable of game' 'echo "::error::release.yml: the deliverable of game is to write"' 'exit 1' 'contents: read'; do
  job_release "$rl" deliverable | grep -qF -- "$mot" || echoue "game: deliverable without \"$mot\""
done
# The GDD (decision 218): the `gdd` key, after `spec`, for a game only.
[[ $(kv_get "$tmp/rl6/.izanagi/config.env" gdd) == docs/gdd.md ]] || echoue "game: gdd key missing or wrong"
[[ $(grep -A1 '^spec=' "$tmp/rl6/.izanagi/config.env" | tail -1) == gdd=docs/gdd.md ]] || echoue "game: gdd key not after spec"
mkdir "$tmp/gd1"
printf '%s\n' 'component=jeu|.|rust|' type=game gdd=design/gdd.md "${base[@]}" >"$tmp/gd1v"
"$install" "$tmp/gd1" "$tmp/gd1v" >/dev/null
[[ $(kv_get "$tmp/gd1/.izanagi/config.env" gdd) == design/gdd.md ]] || echoue "game: gdd value from the values file"
sortie="$("$install" "$tmp/gd1" "$tmp/gd1v")"
grep -qxF 'identical  .izanagi/config.env' <<<"$sortie" || echoue "game: rerun changes config.env"
grep -q '^gdd=' "$tmp/rl5/.izanagi/config.env" && echoue "api: gdd key set up"
# The engine (decision 223): a line after `Type` in harness.md, game only.
[[ $(grep -A1 '^- \*\*Type\*\*' "$tmp/rl6/docs/agents/harness.md" | tail -1) == '- **Engine**: none.' ]] || echoue "game without engine: no Engine none line after Type"
grep -qxF -- '- **Engine**: none.' "$tmp/gd1/docs/agents/harness.md" || echoue "game: Engine line missing"
mkdir "$tmp/en1"
printf '%s\n' 'component=jeu|.|rust|' type=game engine=bevy "${base[@]}" >"$tmp/en1v"
"$install" "$tmp/en1" "$tmp/en1v" >/dev/null
grep -qxF -- '- **Engine**: bevy.' "$tmp/en1/docs/agents/harness.md" || echoue "game: engine=bevy not written"
sortie="$("$install" "$tmp/en1" "$tmp/en1v")"
grep -qxF 'identical  docs/agents/harness.md' <<<"$sortie" || echoue "game: rerun changes harness.md"
grep -qF -- '- **Engine**' "$tmp/rl5/docs/agents/harness.md" && echoue "api: Engine line written"
for cas in 'cli|bevy' 'game|cryengine'; do
  mkdir "$tmp/en2"
  printf '%s\n' 'component=jeu|.|rust|' "type=${cas%|*}" "engine=${cas#*|}" "${base[@]}" >"$tmp/en2v"
  code=0
  sortie="$("$install" "$tmp/en2" "$tmp/en2v" 2>&1)" || code=$?
  ((code == 2)) || echoue "engine ${cas#*|} with type ${cas%|*}: exit code $code"
  grep -qF "install.sh: engine \"${cas#*|}\" refused:" <<<"$sortie" || echoue "engine ${cas#*|} with type ${cas%|*}: message: $sortie"
  [[ -z $(ls -A "$tmp/en2") ]] || echoue "engine ${cas#*|} with type ${cas%|*}: files written"
  rm -rf "$tmp/en2"
done

# --- The Godot stack (decisions 224, 225) ---
# A fake `godot` prints 4.3.stable.official.abc for `--version` and logs its
# other calls in `journal`. On a call whose arguments hold FAKE_GODOT_ON (every
# call when it is empty), it prints FAKE_GODOT_OUT and exits with FAKE_GODOT_EXIT.
# Fake `uvx` and `gitleaks` succeed. The three systems make the current one a
# target, so `--host` checks it.
mkdir -p "$tmp/gt/bin"
git -C "$tmp/gt" init -q
printf '%s\n' 'component=jeu|.|godot|godot --path .|unit,integration,functional' type=game engine=godot \
  systems=windows,linux,macos "${base[@]}" >"$tmp/gtv"
"$install" "$tmp/gt" "$tmp/gtv" >"$tmp/gt.out"
# Export presets (#115): Linux and Windows, macOS left to the editor, the tests
# and GUT out of the export.
grep -qxF 'created    export_presets.cfg' "$tmp/gt.out" || echoue "godot: export_presets.cfg not created: $(cat "$tmp/gt.out")"
pr_gt="$tmp/gt/export_presets.cfg"
[[ $(grep -c '^\[preset\.[0-9]\]$' "$pr_gt") -eq 2 ]] || echoue "godot: presets: $(grep '^\[preset' "$pr_gt")"
grep -qxF 'platform="Linux"' "$pr_gt" && grep -qxF 'platform="Windows Desktop"' "$pr_gt" || echoue "godot: preset platforms: $(cat "$pr_gt")"
grep -qF 'macOS' "$pr_gt" && echoue "godot: a macOS preset without signing"
[[ $(grep -cxF 'exclude_filter="test/*, addons/gut/*"' "$pr_gt") -eq 2 ]] || echoue "godot: tests exported"
grep -qxF 'application/modify_resources=false' "$pr_gt" || echoue "godot: Windows preset needs rcedit"
# The release job reads the presets the template writes.
awk -F= '
  /^\[preset\.[0-9]+\]/ { if (n != "") print n "|" p; n = ""; p = ""; inside = 1; next }
  /^\[/ { if (n != "") print n "|" p; n = ""; p = ""; inside = 0; next }
  inside && $1 == "name" { n = substr($0, 6); gsub(/^"|"\r?$/, "", n) }
  inside && $1 == "platform" { p = substr($0, 10); gsub(/^"|"\r?$/, "", p) }
  END { if (n != "") print n "|" p }' "$pr_gt" >"$tmp/gt.presets"
[[ $(sort "$tmp/gt.presets") == $'Linux|Linux\nWindows|Windows Desktop' ]] || echoue "godot: presets as release.yml reads them: $(cat "$tmp/gt.presets")"
# The LFS step says what it wrote in the new .gitattributes (#117), and keeps
# the addons out of LFS, after every LFS line.
grep -qxF 'lfs: added      *.ttf' "$tmp/gt.out" || echoue "godot: LFS lines not reported: $(grep lfs "$tmp/gt.out")"
grep -qxF 'lfs: excluded   **/addons/**' "$tmp/gt.out" || echoue "godot: addons exclusion not reported"
grep -qxF 'lfs: up to date' "$tmp/gt.out" && echoue "godot: up to date on a new .gitattributes"
[[ $(tail -1 "$tmp/gt/.gitattributes") == '**/addons/** !filter !diff !merge' ]] || echoue "godot: addons exclusion not last: $(tail -2 "$tmp/gt/.gitattributes")"
if git lfs version >/dev/null 2>&1; then
  mkdir -p "$tmp/gt/addons/gut/fonts" "$tmp/gt/art"
  [[ $(git -C "$tmp/gt" check-attr filter -- addons/gut/fonts/a.ttf) == 'addons/gut/fonts/a.ttf: filter: unspecified' ]] || echoue "godot: a GUT font goes to LFS"
  [[ $(git -C "$tmp/gt" check-attr filter -- art/a.png) == 'art/a.png: filter: lfs' ]] || echoue "godot: an image of the game is not in LFS"
  rm -rf "$tmp/gt/addons" "$tmp/gt/art"
fi
# A rerun keeps everything identical and finds LFS up to date.
"$install" "$tmp/gt" "$tmp/gtv" >"$tmp/gt.out2"
grep -qxF 'identical  export_presets.cfg' "$tmp/gt.out2" || echoue "godot: rerun changes export_presets.cfg"
grep -qxF 'identical  .gitattributes' "$tmp/gt.out2" || echoue "godot: rerun changes .gitattributes"
grep -qxF 'lfs: up to date' "$tmp/gt.out2" || echoue "godot: rerun: $(grep lfs "$tmp/gt.out2")"
# No dependency audit job when no component has one (#116).
for wf in ci security; do
  grep -qxF '  audit:' "$tmp/gt/.github/workflows/$wf.yml" && echoue "godot: $wf.yml keeps an empty audit job"
  grep -qxF '  # No dependency audit job: no component has dependencies to audit.' "$tmp/gt/.github/workflows/$wf.yml" || echoue "godot: $wf.yml does not say why"
done
grep -qxF '    needs: [secrets, analysis]' "$tmp/gt/.github/workflows/security.yml" || echoue "godot: security.yml waits for an audit job"
grep -qF 'AUDIT' "$tmp/gt/.github/workflows/security.yml" && echoue "godot: security.yml reads an audit result"
# The generated comments cite no Godot or GUT version of their own (#114).
grep -rnE '4\.7\.2|9\.7\.1[^0-9]' "$tmp/gt/scripts/check.sh" "$tmp/gt/.github/workflows/" | grep -v 'GUT 9.4.0 to 9.7.1' && echoue "godot: a version of the template's author in a comment"
cat >"$tmp/gt/bin/godot" <<EOF
#!/usr/bin/env bash
if [[ \$1 == --version ]]; then echo 4.3.stable.official.abc; exit 0; fi
echo "\$*" >>"$tmp/gt/journal"
if [[ "\$*" == *"\${FAKE_GODOT_ON:-}"* ]]; then
  [[ -n \${FAKE_GODOT_OUT:-} ]] && printf '%s\n' "\$FAKE_GODOT_OUT"
  exit "\${FAKE_GODOT_EXIT:-0}"
fi
EOF
# Fake `uv` logs its arguments in `journal_uv` and creates the folder of `uv venv`.
for outil in gdformat gdlint gitleaks; do printf '#!/bin/sh\nexit 0\n' >"$tmp/gt/bin/$outil"; done
cat >"$tmp/gt/bin/uv" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$tmp/gt/journal_uv"
if [[ \$1 == venv ]]; then mkdir -p "\${@: -1}"; fi
EOF
chmod +x "$tmp/gt/bin/"*
# lancer_gt [variable=value]…: runs check.sh --host --full; `code_gt`, `sortie_gt`.
lancer_gt() {
  rm -f "$tmp/gt/journal"
  set +e
  sortie_gt="$(cd "$tmp/gt" && env PATH="$tmp/gt/bin:$PATH" XDG_CACHE_HOME="$tmp/gt/cache" "$@" bash scripts/check.sh --host --full 2>&1)"
  code_gt=$?
  set -e
}
bash -n "$tmp/gt/scripts/check.sh" || echoue "godot: check.sh invalid"
grep -qxF 'mutation=no' "$tmp/gt/.izanagi/config.env" || echoue "godot: mutation is not no"
grep -qF 'no coverage measurement for godot' "$tmp/gt/scripts/check.sh" || echoue "godot: coverage summary"
echo 4.3 >"$tmp/gt/.godot-version"
lancer_gt
[[ $code_gt -eq 0 ]] || echoue "godot: all green: code $code_gt: $sortie_gt"
for mot in '--headless --path . --import' '-gdir=res://test/unit ' '-gdir=res://test/integration ' '-gdir=res://test/functional '; do
  grep -qF -- "$mot" "$tmp/gt/journal" || echoue "godot: the journal does not hold \"$mot\": $(cat "$tmp/gt/journal")"
done
# gdtoolkit (#113): installed once from the hashed requirements, then reused.
grep -qF -- "pip install -q --python $tmp/gt/cache/izanagi/gdtoolkit-" "$tmp/gt/journal_uv" || echoue "godot: gdtoolkit not installed in the cache: $(cat "$tmp/gt/journal_uv")"
grep -qF -- "--require-hashes -r $tmp/gt/tools/python/gdtoolkit.txt" "$tmp/gt/journal_uv" || echoue "godot: gdtoolkit installed without hashes"
grep -qF 'uvx' "$tmp/gt/scripts/check.sh" && echoue "godot: check.sh still runs uvx"
rm -f "$tmp/gt/journal_uv"
lancer_gt
[[ ! -f $tmp/gt/journal_uv ]] || echoue "godot: gdtoolkit installed again: $(cat "$tmp/gt/journal_uv")"
mv "$tmp/gt/tools/python/gdtoolkit.txt" "$tmp/gt/gdtoolkit.txt"
lancer_gt
[[ $code_gt -ne 0 ]] || echoue "godot: a missing gdtoolkit.txt passes"
grep -qF 'tools/python/gdtoolkit.txt missing' <<<"$sortie_gt" || echoue "godot: missing gdtoolkit.txt message: $sortie_gt"
mv "$tmp/gt/gdtoolkit.txt" "$tmp/gt/tools/python/gdtoolkit.txt"
grep -qF -- '--hash=sha256:' "$tmp/gt/tools/python/gdtoolkit.txt" || echoue "godot: gdtoolkit.txt without hashes"
lancer_gt FAKE_GODOT_ON=res://test/unit FAKE_GODOT_EXIT=1
[[ $code_gt -ne 0 ]] || echoue "godot: a failing unit run passes"
lancer_gt FAKE_GODOT_ON=res://test/unit 'FAKE_GODOT_OUT=SCRIPT ERROR: Parse Error: unexpected token'
[[ $code_gt -ne 0 ]] || echoue "godot: a script error with exit code 0 passes"
grep -qF 'SCRIPT ERROR: Parse Error: unexpected token' <<<"$sortie_gt" || echoue "godot: the script error line is not printed: $sortie_gt"
lancer_gt FAKE_GODOT_ON=--import 'FAKE_GODOT_OUT=Parse Error: x'
[[ $code_gt -ne 0 ]] || echoue "godot: a parse error at import passes"
echo 4.2 >"$tmp/gt/.godot-version"
lancer_gt
[[ $code_gt -ne 0 ]] || echoue "godot: a version mismatch passes"
grep -qF 'godot 4.3.stable.official.abc does not match .godot-version 4.2' <<<"$sortie_gt" || echoue "godot: mismatch message: $sortie_gt"
rm "$tmp/gt/.godot-version"
lancer_gt
[[ $code_gt -ne 0 ]] || echoue "godot: a missing .godot-version passes"
grep -qF '.godot-version missing' <<<"$sortie_gt" || echoue "godot: missing version message: $sortie_gt"
echo 4.3 >"$tmp/gt/.godot-version"
# The Godot CI and release (decision 226): the official build checked against
# its checksums, no third-party action, the export of each preset.
ci_gt="$tmp/gt/.github/workflows/ci.yml"
for mot in SHA512-SUMS.txt sha512sum .godot-version godot-builds/releases/download; do
  grep -qF -- "$mot" "$ci_gt" || echoue "godot: ci.yml does not hold \"$mot\""
done
grep -qi 'setup-godot' "$ci_gt" && echoue "godot: ci.yml uses a setup-godot action"
rl_gt="$tmp/gt/.github/workflows/release.yml"
for mot in '--export-release' export_presets.cfg '::error::release.yml: export_presets.cfg missing' 'config/version' 'TARGETS: "windows,linux,macos"'; do
  grep -qF -- "$mot" "$rl_gt" || echoue "godot: release.yml does not hold \"$mot\""
done
grep -qF 'TO WRITE' "$rl_gt" && echoue "godot: release.yml holds TO WRITE"
grep -qE '^  deliverable:' "$rl_gt" || echoue "godot: no deliverable job"
grep -qE '^    needs: \[verify, deliverable\]' "$rl_gt" || echoue "godot: the release does not wait for the export: $(grep -n 'needs:' "$rl_gt")"
contrat="$(bash "$racine/scripts/check-contract.sh" "$tmp/gt" 2>&1)" || echoue "godot: check-contract: $contrat"
# A game without Godot keeps the deliverable to write.
grep -qF 'TO WRITE: deliverable of game' "$tmp/rl6/.github/workflows/release.yml" || echoue "game with rust: the deliverable is no longer to write"

# Stack without a template: reading the version is to write.
mkdir "$tmp/rl7"
printf '%s\n' 'component=srv|.|go|' type=api "${base[@]}" >"$tmp/rl7v"
"$install" "$tmp/rl7" "$tmp/rl7v" >/dev/null
rl="$tmp/rl7/.github/workflows/release.yml"
controle_release "$rl"
job_release "$rl" verify | grep -qF 'echo "::error::release.yml: reading of the version to write for go"' || echoue "go: version reading to write"

# Unknown version_component: refusal before any write, code 1.
mkdir "$tmp/rl8"
printf '%s\n' 'component=cli|.|rust|' version_component=absent "${base[@]}" >"$tmp/rl8v"
set +e; "$install" "$tmp/rl8" "$tmp/rl8v" >/dev/null 2>"$tmp/err"; code=$?; set -e
[[ $code -eq 1 ]] || echoue "unknown version_component: code $code instead of 1"
[[ $(cat "$tmp/err") == 'install.sh: version_component "absent" is not a component' ]] || echoue "unknown version_component: message: $(cat "$tmp/err")"
[[ -z $(ls -A "$tmp/rl8") ]] || echoue "unknown version_component: write despite the refusal"

# --- deploy.yml: the deployment command of a tag ---
# Command with quotes, `$` and `{{x}}`: set up as it is, under `run: |`.
mkdir "$tmp/dp1"
printf '%s\n' 'component=srv|.|typescript|' type=api "${base[@]}" 'deployment=./deploy.sh "prod" $HOME {{x}}' >"$tmp/dp1v"
"$install" "$tmp/dp1" "$tmp/dp1v" >"$tmp/dp1out"
grep -qxF 'created    .github/workflows/deploy.yml' "$tmp/dp1out" || echoue "deployment: file not set up"
dy="$tmp/dp1/.github/workflows/deploy.yml"
controle_release "$dy"
grep -qxF '          ./deploy.sh "prod" $HOME {{x}}' "$dy" || echoue "deployment: command not copied as it is"
grep -qxF 'on:' "$dy" && grep -qxF '  workflow_dispatch:' "$dy" || echoue "deployment: no workflow_dispatch"
grep -qxF '        type: string' "$dy" && grep -qxF '        required: true' "$dy" || echoue "deployment: tag input badly declared"
[[ $(jobs_release "$dy") == deploy ]] || echoue "deployment: jobs: $(jobs_release "$dy")"
job_release "$dy" deploy | grep -qxF '      contents: read' || echoue "deployment: contents: read missing"
grep -qxF '          TAG: ${{ inputs.tag }}' "$dy" || echoue "deployment: TAG does not go through env:"
grep -qF '[[ ! $TAG =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]' "$dy" || echoue "deployment: form check missing"
grep -qF 'echo "::error::deploy.yml: tag \"$TAG\" refused: vX.Y.Z expected"' "$dy" || echoue "deployment: refusal message missing"
[[ $(grep -n 'TAG =~' "$dy" | cut -d: -f1) -lt $(grep -n 'actions/checkout@' "$dy" | cut -d: -f1) ]] || echoue "deployment: tag check after the checkout"
grep -qx 'permissions: {}' "$dy" || echoue "deployment: no permissions: {} at the top"
# The `run:` lines and the body of the `run: |` blocks.
lignes_run() {
  awk '
    bloc && match($0, /^ */) && RLENGTH <= retrait && $0 !~ /^ *$/ { bloc = 0 }
    bloc { print }
    /^ *(- )?run:/ { print; if ($0 ~ /run: *\|/) { bloc = 1; match($0, /^ */); retrait = RLENGTH } }' "$1"
}
lignes_run "$dy" | grep -qF './deploy.sh "prod"' || echoue "deployment: lignes_run does not read the block's body"
grep -qF 'inputs.tag' <(lignes_run "$dy") && echoue "deployment: inputs.tag in a run:"
grep -qxF -- '- **Deployment**: `./deploy.sh "prod" $HOME {{x}}`.' "$tmp/dp1/docs/agents/harness.md" || echoue "deployment: harness.md line: $(grep Deployment "$tmp/dp1/docs/agents/harness.md")"
# The tag check, run as it is: vX.Y.Z passes, the rest exits with 1.
sed -n '/^        run: |$/,/^          fi$/{p;/^          fi$/q}' "$dy" | sed '1d; s/^          //' >"$tmp/dp1ctl"
TAG=v1.2.3 bash "$tmp/dp1ctl" || echoue "deployment: v1.2.3 refused"
set +e; sortie_tag="$(TAG='main; rm -rf /' bash "$tmp/dp1ctl")"; code_tag=$?; set -e
[[ $code_tag -eq 1 ]] || echoue "deployment: wrong tag: code $code_tag instead of 1"
[[ $sortie_tag == '::error::deploy.yml: tag "main; rm -rf /" refused: vX.Y.Z expected' ]] || echoue "deployment: wrong tag: message: $sortie_tag"
# A rerun changes nothing.
"$install" "$tmp/dp1" "$tmp/dp1v" >"$tmp/dp1bis"
grep -qxF 'identical  .github/workflows/deploy.yml' "$tmp/dp1bis" || echoue "deployment: rerun not identical"

# Simple command: indented under the `run: |` block.
mkdir "$tmp/dp3"
printf '%s\n' 'component=srv|.|typescript|' type=api "${base[@]}" 'deployment=echo a' >"$tmp/dp3v"
"$install" "$tmp/dp3" "$tmp/dp3v" >/dev/null
grep -qxF '          echo a' "$tmp/dp3/.github/workflows/deploy.yml" || echoue "deployment: simple command badly indented"

# Without a value: no file, "to define" line.
mkdir "$tmp/dp2"
printf '%s\n' 'component=srv|.|typescript|' type=api "${base[@]}" >"$tmp/dp2v"
"$install" "$tmp/dp2" "$tmp/dp2v" >/dev/null
[[ ! -e $tmp/dp2/.github/workflows/deploy.yml ]] || echoue "deployment: file set up without a command"
grep -qxF -- '- **Deployment**: to define.' "$tmp/dp2/docs/agents/harness.md" || echoue "deployment: \"to define\" line missing"

# Empty value: handled as "to define".
mkdir "$tmp/dp4"
printf '%s\n' 'component=srv|.|typescript|' type=api "${base[@]}" 'deployment=' >"$tmp/dp4v"
"$install" "$tmp/dp4" "$tmp/dp4v" >/dev/null
[[ ! -e $tmp/dp4/.github/workflows/deploy.yml ]] || echoue "empty deployment: file set up"
grep -qxF -- '- **Deployment**: to define.' "$tmp/dp4/docs/agents/harness.md" ||
  echoue "empty deployment: harness.md line: $(grep Deployment "$tmp/dp4/docs/agents/harness.md")"

# A secret read through a `${{ secrets.X }}` expression goes through as it is.
mkdir "$tmp/dp5"
printf '%s\n' 'component=srv|.|typescript|' type=api "${base[@]}" 'deployment=FLY_API_TOKEN=${{ secrets.FLY_API_TOKEN }} flyctl deploy' >"$tmp/dp5v"
"$install" "$tmp/dp5" "$tmp/dp5v" >/dev/null
grep -qxF '          FLY_API_TOKEN=${{ secrets.FLY_API_TOKEN }} flyctl deploy' "$tmp/dp5/.github/workflows/deploy.yml" ||
  echoue "deployment: secret expression changed"

# --- dependabot.yml: one ecosystem per component ---
# Rust at the root and Python in api/: four entries, github-actions and pip
# (tools/python, #113) included.
mkdir "$tmp/db1"
printf '%s\n' 'component=noyau|.|rust|' 'component=api|api|python|' type=cli "${base[@]}" >"$tmp/db1v"
"$install" "$tmp/db1" "$tmp/db1v" >/dev/null
db="$tmp/db1/.github/dependabot.yml"
grep -q '{{' "$db" && echoue "dependabot: {{ left"
grep -qxF '  - package-ecosystem: github-actions' "$db" || echoue "dependabot: github-actions missing"
[[ $(grep -c 'package-ecosystem:' "$db") -eq 4 ]] || echoue "dependabot: number of entries: $(grep -c 'package-ecosystem:' "$db")"
grep -qxF '  - package-ecosystem: "cargo"' "$db" || echoue "dependabot: cargo missing"
grep -qxF '  - package-ecosystem: "uv"' "$db" || echoue "dependabot: uv missing"
grep -qxF '    directory: "/"' "$db" || echoue "dependabot: directory of the root"
grep -qxF '    directory: "/api"' "$db" || echoue "dependabot: directory /api"
grep -qF 'directory: "/."' "$db" && echoue "dependabot: directory /."
grep -qxF '      noyau-minor:' "$db" && grep -qxF '      api-minor:' "$db" || echoue "dependabot: groups"
[[ $(grep -cxF '        update-types: ["minor", "patch"]' "$db") -eq 2 ]] || echoue "dependabot: update-types"
[[ $(grep -cxF '      interval: "weekly"' "$db") -eq 2 ]] || echoue "dependabot: interval of the components"
# The YAML is valid: each entry stays under "updates:".
[[ $(grep -c '^  - package-ecosystem' "$db") -eq 4 && $(grep -c '^[^ #]' "$db") -eq 2 ]] || echoue "dependabot: indentation"

# TypeScript in web/: npm.
mkdir "$tmp/db2"
printf '%s\n' 'component=web|web|typescript|' type=web-frontend "${base[@]}" >"$tmp/db2v"
"$install" "$tmp/db2" "$tmp/db2v" >/dev/null
grep -qxF '  - package-ecosystem: "npm"' "$tmp/db2/.github/dependabot.yml" || echoue "dependabot: npm missing"
grep -qxF '    directory: "/web"' "$tmp/db2/.github/dependabot.yml" || echoue "dependabot: directory /web"

# Stack without a template: no entry, a comment says so.
mkdir "$tmp/db3"
printf '%s\n' 'component=srv|.|go|' type=api "${base[@]}" >"$tmp/db3v"
"$install" "$tmp/db3" "$tmp/db3v" >/dev/null
db="$tmp/db3/.github/dependabot.yml"
[[ $(grep -c 'package-ecosystem:' "$db") -eq 2 ]] || echoue "dependabot: go stack: entries"
grep -qxF '  # srv (go): no Dependabot template, to add by hand.' "$db" || echoue "dependabot: comment of the stack without a template"
grep -qxF '  - package-ecosystem: github-actions' "$db" || echoue "dependabot: github-actions missing (go)"

# --- Git LFS and the tools of a game (decisions 229, 233) ---
# A game gets the LFS lines of its engine in .gitattributes and a `## Tools`
# section; another type gets neither. In a git repository with git-lfs, the
# setup writes the LFS filters in the repository's config and no hook: the
# game's pre-push hook calls `git lfs pre-push` itself.
for p in $(tr -d '\r' <"$racine/templates/game/lfs/bevy.txt"); do
  grep -qxF -- "$p filter=lfs diff=lfs merge=lfs -text" "$tmp/en1/.gitattributes" || echoue "game: $p missing from .gitattributes"
done
grep -qxF '## Tools' "$tmp/en1/docs/agents/harness.md" || echoue "game: no ## Tools section in harness.md"
grep -qxF 'No tool yet.' "$tmp/en1/docs/agents/harness.md" || echoue "game: the ## Tools section is not empty"
grep -qF 'filter=lfs' "$tmp/rl5/.gitattributes" && echoue "api: LFS lines in .gitattributes"
grep -qxF '*.sh text eol=lf' "$tmp/en1/.gitattributes" || echoue "game: the template lines of .gitattributes are missing"
grep -qF '## Tools' "$tmp/rl5/docs/agents/harness.md" && echoue "api: ## Tools section set up"
grep -qF 'git lfs' "$tmp/en1/.githooks/pre-push" || echoue "game: the pre-push hook does not call git lfs"
grep -qF 'lfs' "$tmp/rl5/.githooks/pre-push" && echoue "api: the pre-push hook names lfs"
sortie="$("$install" "$tmp/en1" "$tmp/en1v")"
grep -qxF 'identical  .githooks/pre-push' <<<"$sortie" || echoue "game: rerun changes the pre-push hook: $sortie"
grep -qxF 'lfs: up to date' <<<"$sortie" || echoue "game: rerun adds LFS lines: $sortie"
grep -qxF 'identical  .gitattributes' <<<"$sortie" || echoue "game: rerun finds .gitattributes different: $sortie"
# A tool line added later: its LFS lines, and a rerun still finds the file identical.
printf '%s\n' '- tool: blender | 4.2 | assets/src/*.blend -> assets/' >>"$tmp/en1/docs/agents/harness.md"
bash "$racine/scripts/game.sh" lfs "$tmp/en1" >/dev/null
sortie="$("$install" "$tmp/en1" "$tmp/en1v")"
grep -qxF 'identical  .gitattributes' <<<"$sortie" || echoue "game with a tool: rerun finds .gitattributes different: $sortie"
sed -i '/^- tool: /d' "$tmp/en1/docs/agents/harness.md"
# The CI of a game (decision 234): the LFS files from a cache keyed on
# `git lfs ls-files --long`, in the check and coverage jobs; the Godot export
# checks out the LFS files. Another type has none of it.
ci_en="$tmp/en1/.github/workflows/ci.yml"
[[ $(grep -c 'git lfs ls-files --long | sort' "$ci_en") -eq 2 ]] || echoue "game: ci.yml does not compute the LFS key in check and coverage"
for mot in 'path: .git/lfs' 'key: lfs-${{ runner.os }}-${{ steps.lfs.outputs.key }}' 'lfs pull' 'actions/cache@55cc8345863c7cc4c66a329aec7e433d2d1c52a9'; do
  grep -qF -- "$mot" "$ci_en" || echoue "game: ci.yml does not hold \"$mot\""
done
grep -qF 'lfs' "$tmp/rl5/.github/workflows/ci.yml" && echoue "api: ci.yml names lfs"
awk '/^  deliverable:/ { d = 1 } d && /lfs: true/ { t = 1 } END { exit !t }' "$tmp/gt/.github/workflows/release.yml" ||
  echoue "godot: the export does not check out the LFS files"
if git lfs version >/dev/null 2>&1; then
  git -C "$tmp/gt" config --local filter.lfs.clean >/dev/null || echoue "game in a git repository: git lfs not installed in the repository"
  [[ ! -e $tmp/gt/.git/hooks/pre-push ]] || echoue "game: git lfs installed its own pre-push hook"
fi

# --- Asset export and check (decision 231) ---
# A fake `aseprite` writes the `--save-as` file and logs its calls in
# `journal-aseprite`. `check` compares hashes, not dates.
[[ -f $tmp/gt/scripts/assets.sh ]] || echoue "game: scripts/assets.sh not set up"
[[ ! -e $tmp/rl5/scripts/assets.sh ]] || echoue "api: scripts/assets.sh set up"
grep -qF 'verify_assets' "$tmp/rl5/scripts/check.sh" && echoue "api: check.sh has an assets step"
cat >"$tmp/gt/bin/aseprite" <<EOF
#!/usr/bin/env bash
echo "\$*" >>"$tmp/gt/journal-aseprite"
[[ \$1 == --batch && \$3 == --save-as ]] || exit 3
mkdir -p "\$(dirname "\$4")"
echo "png of \$(cat "\$2")" >"\$4"
EOF
chmod +x "$tmp/gt/bin/aseprite"
printf '%s\n' '- tool: aseprite | 1.3 | assets/src/sprites/*.aseprite -> assets/sprites/' >>"$tmp/gt/docs/agents/harness.md"
mkdir -p "$tmp/gt/assets/src/sprites"
echo heros >"$tmp/gt/assets/src/sprites/heros.aseprite"
# assets <command>: runs scripts/assets.sh <command> in gt; `code_as`, `sortie_as`.
assets() {
  set +e
  sortie_as="$(cd "$tmp/gt" && PATH="$tmp/gt/bin:$PATH" bash scripts/assets.sh "$@" 2>&1)"
  code_as=$?
  set -e
}
assets check
[[ $code_as -eq 1 ]] || echoue "assets: a source never exported passes: $sortie_as"
grep -qxF 'assets.sh: assets/src/sprites/heros.aseprite never exported' <<<"$sortie_as" || echoue "assets: never exported message: $sortie_as"
assets export
[[ $code_as -eq 0 ]] || echoue "assets: export: code $code_as: $sortie_as"
grep -qxF -- "--batch assets/src/sprites/heros.aseprite --save-as assets/sprites/heros.png" "$tmp/gt/journal-aseprite" || echoue "assets: aseprite call: $(cat "$tmp/gt/journal-aseprite")"
[[ $(cat "$tmp/gt/assets/sprites/heros.png") == 'png of heros' ]] || echoue "assets: export not written"
grep -qE '^[0-9a-f]{64}  assets/src/sprites/heros\.aseprite$' "$tmp/gt/assets/.exports" || echoue "assets: .exports: $(cat "$tmp/gt/assets/.exports")"
assets check
[[ $code_as -eq 0 && $sortie_as == 'assets.sh: exports up to date' ]] || echoue "assets: check after export: $code_as: $sortie_as"
# A fresh clone: new dates, same content.
touch -d '2001-01-01' "$tmp/gt/assets/sprites/heros.png"
touch "$tmp/gt/assets/src/sprites/heros.aseprite"
assets check
[[ $code_as -eq 0 ]] || echoue "assets: a touched source fails: $sortie_as"
# check.sh: the assets step before the first component, without aseprite.
rm -f "$tmp/gt/journal-aseprite"
lancer_gt
[[ $code_gt -eq 0 ]] || echoue "assets: check.sh fails with up-to-date exports: $sortie_gt"
grep -qxF -- '-- assets' <<<"$sortie_gt" || echoue "assets: no -- assets step in check.sh: $sortie_gt"
[[ $(grep -nxF -- '-- assets' <<<"$sortie_gt" | head -1 | cut -d: -f1) -lt $(grep -nF -- '-- jeu' <<<"$sortie_gt" | head -1 | cut -d: -f1) ]] ||
  echoue "assets: the assets step comes after the component: $sortie_gt"
[[ ! -e $tmp/gt/journal-aseprite ]] || echoue "assets: check.sh called aseprite"
# A changed source, a new source, a missing export: check and check.sh fail.
echo heros2 >"$tmp/gt/assets/src/sprites/heros.aseprite"
echo ennemi >"$tmp/gt/assets/src/sprites/ennemi.aseprite"
assets check
[[ $code_as -eq 1 ]] || echoue "assets: a changed source passes: $sortie_as"
grep -qxF 'assets.sh: assets/src/sprites/heros.aseprite changed since its export' <<<"$sortie_as" || echoue "assets: changed message: $sortie_as"
grep -qxF 'assets.sh: assets/src/sprites/ennemi.aseprite never exported' <<<"$sortie_as" || echoue "assets: new source message: $sortie_as"
lancer_gt
[[ $code_gt -ne 0 ]] || echoue "assets: check.sh passes with a changed source"
assets export
assets check
[[ $code_as -eq 0 ]] || echoue "assets: check after the second export: $sortie_as"
rm "$tmp/gt/assets/sprites/ennemi.png"
assets check
[[ $code_as -eq 1 ]] || echoue "assets: a missing export passes: $sortie_as"
grep -qxF 'assets.sh: assets/sprites/ennemi.png missing, run scripts/assets.sh export' <<<"$sortie_as" || echoue "assets: missing export message: $sortie_as"
# A failed export: code 1, the source stays out of .exports.
assets export
echo casse >"$tmp/gt/assets/src/sprites/ennemi.aseprite"
printf '#!/bin/sh\nexit 4\n' >"$tmp/gt/bin/aseprite"
assets export
[[ $code_as -eq 1 ]] || echoue "assets: a failed export passes: $sortie_as"
grep -qF 'assets.sh: aseprite failed on assets/src/sprites/ennemi.aseprite' <<<"$sortie_as" || echoue "assets: failed export message: $sortie_as"
assets check
[[ $code_as -eq 1 ]] || echoue "assets: check passes after a failed export: $sortie_as"
rm -rf "$tmp/gt/assets" "$tmp/gt/bin/aseprite"
sed -i '/^- tool: /d' "$tmp/gt/docs/agents/harness.md"

# The upgrade of a project set up before 0.4 is tested in tests/tools.sh,
# with the migration.

# --- The pre-push hooks (#122): no check when no code is sent ---
# A clone of a bare remote, with the hook in .githooks and a check.sh that
# writes `verified` in a marker. A fake git-lfs logs its calls.
# essai_pre_push <hook>: runs the cases with this hook.
essai_pre_push() {
  local hook="$1" d="$tmp/pp" sortie_pp
  rm -rf "$d" "$d.git"
  git init -q --bare "$d.git"
  git clone -q "$d.git" "$d" 2>/dev/null
  git -C "$d" config user.email essai@example.invalid
  git -C "$d" config user.name Essai
  mkdir -p "$d/.githooks" "$d/scripts" "$d/bin"
  cp "$hook" "$d/.githooks/pre-push"
  printf '#!/usr/bin/env bash\necho verified >>"%s"\n' "$d/marker" >"$d/scripts/check.sh"
  printf '#!/usr/bin/env bash\necho "$*" >>"%s"\n' "$d/lfs" >"$d/bin/git-lfs"
  chmod +x "$d/.githooks/pre-push" "$d/scripts/check.sh" "$d/bin/git-lfs"
  git -C "$d" config core.hooksPath .githooks
  echo marker >"$d/.gitignore"; printf 'lfs\nbin/\n' >>"$d/.gitignore"
  git -C "$d" add -A && git -C "$d" commit -q -m one
  # pousser <expected: verified|skipped> <git push arguments>…
  pousser() {
    local attendu="$1"
    shift
    rm -f "$d/marker"
    sortie_pp="$(cd "$d" && PATH="$d/bin:$PATH" git push -q "$@" 2>&1)" || echoue "pre-push ${hook#"$racine"/}: git push $* failed: $sortie_pp"
    if [[ $attendu == verified ]]; then
      [[ -f $d/marker ]] || echoue "pre-push ${hook#"$racine"/}: git push $* skipped the checks: $sortie_pp"
    else
      [[ ! -f $d/marker ]] || echoue "pre-push ${hook#"$racine"/}: git push $* ran the checks"
      grep -qF 'checks skipped' <<<"$sortie_pp" || echoue "pre-push ${hook#"$racine"/}: git push $* does not say it skipped: $sortie_pp"
    fi
  }
  pousser verified origin HEAD:refs/heads/main
  git -C "$d" switch -q -c topic
  pousser verified origin topic
  # A tag of a commit the remote has, then the deletion of a branch: no code.
  git -C "$d" tag v1.0.0
  git -C "$d" tag -a v1.0.1 -m "annotated"
  pousser skipped origin v1.0.0
  pousser skipped origin v1.0.1
  pousser skipped origin --delete topic
  # A tag of a commit the remote does not have: code is sent.
  echo two >"$d/f" && git -C "$d" add f && git -C "$d" commit -q -m two
  git -C "$d" tag v1.1.0
  pousser verified origin v1.1.0
  # A deletion and a branch in the same push: code is sent.
  git -C "$d" push -q --no-verify origin topic 2>/dev/null
  git -C "$d" switch -q -c other
  echo three >"$d/f" && git -C "$d" commit -q -am three
  pousser verified origin other :topic
}
essai_pre_push "$racine/templates/core/.githooks/pre-push"
essai_pre_push "$racine/templates/game/fragments/pre-push"
# The game's hook still hands the references to Git LFS when it skips the checks.
grep -qF 'pre-push origin' "$tmp/pp/lfs" || echoue "game pre-push: git lfs pre-push not called: $(cat "$tmp/pp/lfs" 2>/dev/null)"

echo "install.sh: all cases pass"
