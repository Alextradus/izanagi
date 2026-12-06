#!/usr/bin/env bash
# Tests the plugin's four hooks: JSON input on standard input, exit code,
# standard output and error output.
#
# Facts read on 2026-11-12 at https://code.claude.com/docs/en/hooks.md:
# - a plugin subagent has as `agent_type` its prefixed name, `izanagi:implementer`,
#   and the matcher is written `^izanagi:implementer$`;
# - the SubagentStop input carries `agent_id`, `agent_type`, `stop_hook_active`,
#   `agent_transcript_path` and `last_assistant_message`;
# - since Claude Code 2.1.271, a subagent can return its report through the
#   SubagentHandback tool: `last_assistant_message` then does not contain it. The hook
#   therefore also reads the end of the subagent's transcript;
# - code 2 blocks, and the error output becomes the subagent's next instruction;
# - the text a SessionStart hook writes on its standard output enters the context.
set -euo pipefail

racine="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export TMPDIR="$tmp/tmpdir"
mkdir -p "$TMPDIR"
# The hooks take the folder of the JSON input, otherwise the current folder.
unset CLAUDE_PROJECT_DIR

echoue() { echo "FAILED: $*" >&2; exit 1; }
sauts=0
saute() { echo "skip: $*"; sauts=$((sauts + 1)); }

# lancer <script> <folder> <JSON input>: fills $sortie, $erreur and $code.
lancer() {
  local script="$racine/hooks/$1" dossier=$2 entree=$3
  code=0
  sortie="$(cd "$dossier" && printf '%s' "$entree" | bash "$script" 2>"$tmp/err")" || code=$?
  erreur="$(cat "$tmp/err")"
}

# nouveau_projet <name>: git repository with a config.env, on the main branch.
nouveau_projet() {
  local p="$tmp/$1"
  mkdir -p "$p/.izanagi"
  git -C "$p" init -q -b main
  git -C "$p" config user.email essai@example.invalid
  git -C "$p" config user.name Essai
  printf 'izanagi_version=%s\nbranch=main\nhook_push=block\nhook_verification=block\n' "$version" >"$p/.izanagi/config.env"
  git -C "$p" add -A
  git -C "$p" commit -q -m cadre
  printf '%s' "$p"
}

regler() { # regler <project> <key> <value>
  sed -i "/^$2=/d" "$1/.izanagi/config.env"
  printf '%s=%s\n' "$2" "$3" >>"$1/.izanagi/config.env"
}

# shellcheck source=../scripts/lib.sh
. "$racine/scripts/lib.sh"
version="$(plugin_version)"

# --- hooks.json ---
json="$racine/hooks/hooks.json"
[[ -f $json ]] || echoue "hooks/hooks.json missing"
for mot in '"SessionStart"' '"PreToolUse"' '"SubagentStop"' 'session-start.sh' 'guard-push.sh' 'guard-destructive.sh' 'verify-implementer.sh' '^izanagi:implementer$' 'CLAUDE_PLUGIN_ROOT'; do
  grep -qF -- "$mot" "$json" || echoue "hooks.json does not contain $mot"
done

# --- json_string ---
[[ $(json_string '{"a":"x","command":"git push \"origin\" main","b":1}' command) == 'git push "origin" main' ]] || echoue "json_string: escaped quotes"
[[ $(json_string '{"cwd":"C:\\Users\\moi\\projet"}' cwd) == 'C:\Users\moi\projet' ]] || echoue "json_string: backslashes"
[[ $(json_string '{"command": "a\nb"}' command) == 'a b' ]] || echoue "json_string: newline"
[[ $(json_string '{"command": "a\nb"}' command '|') == 'a|b' ]] || echoue "json_string: newline replaced"
json_string '{"a":"x"}' absente >/dev/null && echoue "json_string: missing key"

# --- commandes_simples ---
# montrer: prints the words of a simple command separated by `|`, and aims at nothing.
montrer() { local IFS='|'; printf '%s\n' "$*"; return 1; }
vise_push() { [[ $1 == git && $2 == push ]]; }
decoupe() { commandes_simples "$1" montrer || true; }
[[ $(decoupe 'git commit -m "a; b" && git push') == $'git|commit|-m|a; b\ngit|push' ]] || echoue "commandes_simples: quotes and &&: \"$(decoupe 'git commit -m "a; b" && git push')\""
[[ $(decoupe $'git push origin \\\n  main') == 'git|push|origin|main' ]] || echoue "commandes_simples: continued line"
[[ $(decoupe '(cd x && git push)') == $'cd|x\ngit|push' ]] || echoue "commandes_simples: subshell"
[[ $(decoupe "echo \"l'a\" 'b \"c\"'") == "echo|l'a|b \"c\"" ]] || echoue "commandes_simples: nested quotes"
[[ $(decoupe 'a ""') == 'a|' ]] || echoue "commandes_simples: empty word between quotes"
# Inside double quotes, the backslash only escapes $, `, ", \ and the newline,
# as in bash: a Windows path keeps its backslashes.
[[ $(decoupe 'rm -rf "C:\Users\x"') == 'rm|-rf|C:\Users\x' ]] || echoue "commandes_simples: Windows path between quotes: \"$(decoupe 'rm -rf "C:\Users\x"')\""
[[ $(decoupe 'echo "a\"b\\c\$d"') == 'echo|a"b\c$d' ]] || echoue "commandes_simples: escapes inside double quotes"
[[ -z $(decoupe ' ; ') ]] || echoue "commandes_simples: empty command"
commandes_simples 'ls; git push' vise_push || echoue "commandes_simples: aim not returned"
commandes_simples 'git status' vise_push && echoue "commandes_simples: aim wrongly returned"

# --- session-start.sh ---
mkdir "$tmp/vide"
lancer session-start.sh "$tmp/vide" '{}'
[[ $code -eq 0 && -z $sortie ]] || echoue "start outside a git repository: code $code, output \"$sortie\""

mkdir "$tmp/sans" && git -C "$tmp/sans" init -q -b main
lancer session-start.sh "$tmp/sans" '{}'
[[ $code -eq 0 && -z $sortie ]] || echoue "start outside an Izanagi project: code $code, output \"$sortie\""

p="$(nouveau_projet demarrage)"
lancer session-start.sh "$p" '{}'
[[ $code -eq 0 && $sortie == 'Izanagi: no flow in progress on this branch.' ]] || echoue "start with no state: \"$sortie\""

printf 'flow=milestone\nname=essai\nphase=slices\nslice=2\n' >"$p/.izanagi/state.env"
lancer session-start.sh "$p" '{}'
[[ $sortie == 'Izanagi: flow milestone "essai", phase slices, slice 2. Resume with /izanagi:milestone.' ]] || echoue "start with a state: \"$sortie\""

printf 'flow=milestone\nname=essai\nphase=review\nslice=2\nround=3\n' >"$p/.izanagi/state.env"
lancer session-start.sh "$p" '{}'
[[ $sortie == 'Izanagi: flow milestone "essai", phase review, slice 2, review round 3. Resume with /izanagi:milestone.' ]] || echoue "start with a round: \"$sortie\""

printf 'flow=task\nname=petit\nphase=start\n' >"$p/.izanagi/state.env"
lancer session-start.sh "$p" '{}'
[[ $sortie == 'Izanagi: flow task "petit", phase start. Resume with /izanagi:task.' ]] || echoue "start of a task flow: \"$sortie\""

printf 'flow=fix\nname=bouton\nphase=review\nround=1\nrisk=high\n' >"$p/.izanagi/state.env"
lancer session-start.sh "$p" '{}'
[[ $sortie == 'Izanagi: flow fix "bouton", phase review, review round 1, risk high. Resume with /izanagi:fix.' ]] || echoue "start of a fix flow: \"$sortie\""
printf 'flow=milestone\nname=essai\nphase=test\nfix=bouton-mort\n' >"$p/.izanagi/state.env"
lancer session-start.sh "$p" '{}'
[[ $sortie == 'Izanagi: flow milestone "essai", phase test, fix "bouton-mort". Resume with /izanagi:fix.' ]] || echoue "start of a milestone fix: \"$sortie\""
printf 'flow=task\nname=petit\nphase=start\n' >"$p/.izanagi/state.env"

# The folder comes from the JSON input when it gives one.
lancer session-start.sh "$tmp/vide" "{\"cwd\":\"$p\"}"
[[ $sortie == 'Izanagi: flow task "petit", phase start. Resume with /izanagi:task.' ]] || echoue "start: cwd of the input ignored: \"$sortie\""

rm "$p/.izanagi/state.env"
regler "$p" izanagi_version 0.0.1
lancer session-start.sh "$p" '{}'
grep -qxF "Izanagi: this project's framework is at 0.0.1, the plugin at $version. Run /izanagi:upgrade." <<<"$sortie" || echoue "start: lagging version: \"$sortie\""

mkdir -p "$tmp/ancien/docs/agents" && git -C "$tmp/ancien" init -q -b main
echo "- **Spec** : \`s.md\`." >"$tmp/ancien/docs/agents/jalon.md"
lancer session-start.sh "$tmp/ancien" '{}'
[[ $sortie == "Izanagi: this project has a framework from before 0.4. Run /izanagi:upgrade." ]] || echoue "start: old framework: \"$sortie\""

# --- guard-push.sh ---
entree_push() { # entree_push <commande>
  local c="${1//\\/\\\\}"
  c="${c//$'\n'/\\n}"
  printf '{"tool_name":"Bash","tool_input":{"command":"%s","description":"x"}}' "${c//\"/\\\"}"
}
refuse() { # refuse <projet> <commande>
  lancer guard-push.sh "$1" "$(entree_push "$2")"
  [[ $code -eq 2 ]] || echoue "push not refused (code $code): $2"
  grep -qF 'refused' <<<"$erreur" || echoue "push refused without a message: $2"
}
passe() { # passe <projet> <commande>
  lancer guard-push.sh "$1" "$(entree_push "$2")"
  [[ $code -eq 0 && -z $sortie ]] || echoue "push wrongly refused (code $code, \"$sortie\"): $2"
}

p="$(nouveau_projet push)"
git -C "$p" switch -q -c task/x
for c in 'git push origin main' 'git push origin HEAD:main' 'git push -f origin task/x:main' \
  'git push origin refs/heads/main' 'cd sub && git push origin main' 'git push origin +main' \
  'git push "origin" "main"' 'git -C . push origin main' 'git add -A; git push origin main' \
  $'git status\ngit push origin main' $'git add .\ngit commit -m x\ngit push origin main' \
  'git -C "mon dossier" push origin main' "git -C 'mon dossier' push origin main" \
  'git push origin main --tags' 'git push --all' 'git push --mirror origin' \
  'git push -o ci.skip origin main' '(git push origin main)' 'git push --repo=origin main' 'git commit -m "é; à" && git push origin main' $'git push origin \\\n  main'; do
  refuse "$p" "$c"
done
grep -qF 'hook_push=warn' <<<"$erreur" || echoue "the refusal does not say how to allow it: $erreur"
for c in 'git push' 'git push -u origin task/x' 'git push origin maintenance' 'git push origin HEAD' \
  'git push origin main-backup' 'git status && echo push main' 'git log --oneline main' \
  'git commit -m "a; git push origin main"' "git commit -m 'x && git push origin main'" \
  $'git commit -m "titre\n\ngit push origin main"' 'git push -o ci.skip origin task/x' \
  'git push origin task/x --tags'; do
  passe "$p" "$c"
done

git -C "$p" switch -q main
for c in 'git push' 'git push origin' 'git push -u origin' 'git push origin HEAD' \
  'git push -o ci.skip origin' 'git push --follow-tags'; do
  refuse "$p" "$c"
done
for c in 'git push origin v1.2.0' 'git push --tags' 'git push origin --tags' 'git push origin refs/tags/v1.2.0' \
  'git push origin --delete milestone/essai' 'git push origin -d milestone/essai' 'git push --follow-tags origin v0.4.0'; do
  passe "$p" "$c"
done

# The first push of the main branch to a remote that does not have it (#119):
# let through with a message. A URL, --all and a remote that has it: refused.
git init -q --bare "$tmp/distant-push.git"
git -C "$p" remote add origin "$tmp/distant-push.git"
for c in 'git push -u origin main' 'git push origin main' 'git push -u origin' 'git push'; do
  lancer guard-push.sh "$p" "$(entree_push "$c")"
  [[ $code -eq 0 ]] || echoue "first push of main: refused (code $code): $c"
  [[ $sortie == '{"systemMessage": "Izanagi: first push of main to origin, which does not have it yet: let through."}' ]] || echoue "first push of main: output \"$sortie\": $c"
done
for c in "git push $tmp/distant-push.git main" 'git push --all origin' 'git push --mirror origin' 'git push upstream main'; do
  refuse "$p" "$c"
done
git -C "$p" update-ref refs/remotes/origin/main HEAD
for c in 'git push -u origin main' 'git push'; do
  refuse "$p" "$c"
done
git -C "$p" update-ref -d refs/remotes/origin/main
# A remote added without a fetch that already has main: refused, though there
# is no remote-tracking branch.
git -C "$tmp/distant-push.git" fetch -q "$p" main:main
git -C "$p" rev-parse -q --verify refs/remotes/origin/main >/dev/null && echoue "first push of main: remote-tracking branch present before the test"
for c in 'git push -u origin main' 'git push origin main' 'git push'; do
  refuse "$p" "$c"
done
git -C "$p" remote remove origin

# A command too long to be split goes through, with a warning.
longue="$(printf 'echo %020000d; ' 0)git push origin main"
lancer guard-push.sh "$p" "$(entree_push "$longue")"
[[ $code -eq 0 ]] || echoue "command too long: code $code"
[[ $sortie == '{"systemMessage": "Izanagi: command longer than 20000 characters, push not checked."}' ]] || echoue "command too long: output \"${sortie:0:200}\""

regler "$p" hook_push warn
lancer guard-push.sh "$p" "$(entree_push 'git push origin main')"
[[ $code -eq 0 ]] || echoue "hook_push=warn: code $code"
[[ $sortie == '{"systemMessage": "Izanagi: direct push to main."}' ]] || echoue "hook_push=warn: output \"$sortie\""
[[ $(tail -n 1 "$p/.izanagi/refusals.log") == *'|main|push|direct push to main' ]] || echoue "refusals.log: push warning not logged"

regler "$p" hook_push block
regler "$p" branch trunk
git -C "$p" switch -q task/x
refuse "$p" 'git push origin trunk'
[[ $(tail -n 1 "$p/.izanagi/refusals.log") == *'|task/x|push|direct push to trunk' ]] || echoue "refusals.log: push refusal not logged"
passe "$p" 'git push origin main'

passe "$tmp/sans" 'git push origin main'
passe "$tmp/vide" 'git push origin main'

# --- guard-destructive.sh ---
# Facts read on 2026-11-18 at https://code.claude.com/docs/en/hooks.md: a
# PreToolUse hook that exits with 0 and writes `permissionDecision: "ask"` in
# `hookSpecificOutput` has the user asked for confirmation, with the reason shown.
demande() { # demande <projet> <commande> [motif attendu]
  lancer guard-destructive.sh "$1" "$(entree_push "$2")"
  [[ $code -eq 0 ]] || echoue "destructive: code $code: $2"
  [[ $sortie == '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "ask", "permissionDecisionReason": "Izanagi: '* ]] || echoue "destructive: no request (\"$sortie\"): $2"
  if [[ -n ${3:-} ]]; then
    [[ $(tail -n 1 "$1/.izanagi/refusals.log") =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z\|[^|]+\|destructive\|(.*)$ ]] || echoue "destructive: unreadable refusals.log line: $2"
    [[ ${BASH_REMATCH[1]} == "$3" ]] || echoue "destructive: pattern \"${BASH_REMATCH[1]}\" instead of \"$3\": $2"
  fi
}
laisse() { # laisse <projet> <commande>
  lancer guard-destructive.sh "$1" "$(entree_push "$2")"
  [[ $code -eq 0 && -z $sortie ]] || echoue "destructive: wrong request (code $code, \"$sortie\"): $2"
}

p="$(nouveau_projet destructif)"
mkdir -p "$p/src" "$p/node_modules"
echo a >"$p/src/a.txt"
git -C "$p" add -A && git -C "$p" commit -q -m src
git -C "$p" switch -q -c task/x
# Clean tree: `checkout -- .` and `restore .` lose nothing.
laisse "$p" 'git checkout -- .'
laisse "$p" 'git restore .'
[[ ! -e $p/.izanagi/refusals.log ]] || echoue "destructive: refusals.log written without a request"

demande "$p" 'git reset --hard' 'git reset --hard'
demande "$p" 'git reset --hard HEAD~1'
demande "$p" 'cd src && git reset --hard'
demande "$p" 'FOO=1 git -C . reset --hard'
demande "$p" 'git clean -fd' 'git clean -f'
demande "$p" 'git clean -xfd'
demande "$p" 'git clean --force'
demande "$p" 'git push --force origin task/x' 'git push --force'
demande "$p" 'git push -f'
demande "$p" 'git push origin +task/x'
demande "$p" 'git branch -D vieille' 'git branch -D'
demande "$p" 'git branch --delete --force vieille'
echo b >"$p/src/a.txt"
demande "$p" 'git checkout -- .' 'git checkout . on a modified tree'
demande "$p" 'git restore .' 'git restore . on a modified tree'
git -C "$p" checkout -q -- .
demande "$p" 'rm -rf ..' 'rm -rf ..'
demande "$p" 'rm -rf ~/x'
demande "$p" 'rm -rf "$DOSSIER"' 'rm -rf $DOSSIER'
demande "$p" 'rm -rf `pwd`/src'
demande "$p" 'rm -fr /'
demande "$p" 'rm -r -f ../x'
demande "$p" 'rm --recursive --force ..'
demande "$p" 'rm -rf .' 'rm -rf .'
demande "$p" 'rm -rf *'
demande "$p" "rm -rf $p"
demande "$p" 'rm -Rf src/../..'
# A folder made by `mktemp` in the same command, or below the system temporary
# folder, is removable. The roots, `..`, other variables and a variable the command
# did not set from `mktemp` still ask.
laisse "$p" 'T=$(mktemp -d) && touch "$T/x" && rm -rf "$T"'
laisse "$p" 'T="$(mktemp -d)"; rm -rf "$T"'
laisse "$p" 'export S=`mktemp -d`; rm -rf $S'
laisse "$p" 'T=$(mktemp -d); rm -rf "${T}"'
laisse "$p" 'T=$(mktemp -d); rm -rf "$T/out" "$T"/build'
laisse "$p" 'cd src && T=$(mktemp -d) && rm -rf "$T"'
laisse "$p" 'rm -rf "$TMPDIR/essai"'
laisse "$p" 'rm -rf ${TMPDIR}/a/b/*'
laisse "$p" "rm -rf $TMPDIR/essai"
laisse "$p" "rm -rf $TMPDIR/a/b/*"
# The system's /tmp counts unless it holds the repository, as it does here.
case "$p" in
  /tmp/* | /var/tmp/* | /private/tmp/*) demande "$p" 'rm -rf /tmp/essai' ;;
  *) laisse "$p" 'rm -rf /tmp/essai' ;;
esac
demande "$p" 'T=$(mktemp -d); rm -rf "$T/../.."'
demande "$p" 'T=$(mktemp -d); rm -rf "$U"' 'rm -rf $U'
demande "$p" 'T=$(mktemp -d); rm -rf "$T/$X"'
demande "$p" 'U=$(pwd); rm -rf "$U"' 'rm -rf $U'
demande "$p" 'rm -rf "$T"' 'rm -rf $T'
demande "$p" 'T=$(mktemp -d); rm -rf "$T" ..' 'rm -rf ..'
demande "$p" 'rm -rf /tmp'
demande "$p" 'rm -rf /tmp/*'
demande "$p" 'rm -rf /tmp/../etc'
demande "$p" 'rm -rf /tmpx/essai'
demande "$p" 'rm -rf "$TMPDIR"'
demande "$p" "rm -rf $TMPDIR"
demande "$p" "rm -rf $TMPDIR/*"
demande "$p" "rm -rf $TMPDIR/../x"
demande "$p" 'echo $(mktemp -d); T=x; rm -rf "$T"' 'rm -rf $T'
demande "$p" 'cat .env' 'reading .env'
demande "$p" 'source .env.local' 'reading .env.local'
demande "$p" '. .env'
demande "$p" 'cp .env /tmp/x'
demande "$p" 'cat .envrc'
demande "$p" 'cat cle.pem'
demande "$p" 'less config/server.key' 'reading config/server.key'
demande "$p" 'cat ~/.ssh/id_rsa'
demande "$p" 'base64 credentials.json'
demande "$p" 'grep KEY .env | wc -l'
demande "$p" 'cat ~/.ssh/id_ed25519' 'reading ~/.ssh/id_ed25519'
demande "$p" 'cp ~/.ssh/id_ecdsa /tmp/k'
# A `cd` earlier in the command changes the folder where `rm` resolves its targets.
demande "$p" 'cd .. && rm -rf *' 'rm -rf *'
demande "$p" 'cd /tmp; rm -rf x'
demande "$p" 'cd "$AILLEURS" && rm -rf build'
demande "$p" 'cd && rm -rf x'
demande "$p" 'rm -rf "C:\Users\x"' 'rm -rf C:\Users\x'
# The usual prefixes do not hide the command.
demande "$p" 'env GIT_DIR=.git git reset --hard'
demande "$p" 'command rm -rf ..'
demande "$p" 'time git clean -fd'
demande "$p" 'nohup rm -rf ~/x'
demande "$p" 'exec git push --force'

for c in 'git commit -m "doc: git reset --hard"' "git commit -m 'rm -rf / et cat .env'" \
  'git push --force-with-lease' 'git push --force-with-lease origin task/x' 'git push -u origin task/x' \
  'git reset --soft HEAD~1' 'git reset HEAD a.txt' 'git clean -n' 'git clean -nd' 'git branch -d vieille' \
  'git restore src/a.txt' 'git checkout main' 'rm -rf node_modules' 'rm -rf src/*' 'rm -rf build/out' \
  "rm -rf $p/node_modules" 'rm -f ../x' 'rm -r ../x' 'cat .env.example' 'cat README.md' 'ls .env' \
  'git status' 'echo rm -rf ..'; do
  laisse "$p" "$c"
done
(cd "$p/src" && laisse "$p/src" 'rm -rf ../node_modules')
demande "$p/src" 'rm -rf ..'
laisse "$p" 'cd src && rm -rf build'
laisse "$p" 'cd src/.. && rm -rf node_modules'
# The options of `cd` are not folders; `pushd` changes folder like `cd`,
# and `popd` makes the folder unknown.
demande "$p" 'cd -P .. && rm -rf *'
demande "$p" 'cd -- .. && rm -rf *'
demande "$p" 'pushd .. && rm -rf *'
demande "$p" 'popd && rm -rf build'
laisse "$p" 'cd -P src && rm -rf build'
# The value of a prefix option is not the command.
demande "$p" 'sudo -u root rm -rf ~/x'
demande "$p" 'env -u GIT_DIR git reset --hard'
laisse "$p" 'sudo -E rm -rf node_modules'
demande "$p" 'sudo --user root rm -rf ~/x'
demande "$p" 'pushd +1 && rm -rf build'
demande "$p" 'pushd && rm -rf build'
# `checkout .` looks at the tree of the repository aimed at by `-C` or by a `cd`.
p2="$(nouveau_projet destructif-autre)"
echo a >"$p2/b.txt" && git -C "$p2" add b.txt && git -C "$p2" commit -q -m b && echo c >"$p2/b.txt"
demande "$p" "git -C $p2 checkout ."
demande "$p" "cd $p2 && git restore ."
laisse "$p2" "git -C $p checkout ."

regler "$p" hook_destructive block
lancer guard-destructive.sh "$p" "$(entree_push 'git reset --hard')"
[[ $code -eq 2 ]] || echoue "hook_destructive=block: code $code"
[[ $erreur == 'Izanagi: git reset --hard refused. To be asked instead, set hook_destructive=ask in .izanagi/config.env.' ]] || echoue "hook_destructive=block: \"$erreur\""
regler "$p" hook_destructive warn
lancer guard-destructive.sh "$p" "$(entree_push 'git reset --hard')"
[[ $code -eq 0 && $sortie == '{"systemMessage": "Izanagi: git reset --hard."}' ]] || echoue "hook_destructive=warn: code $code, \"$sortie\""
sed -i '/^hook_destructive=/d' "$p/.izanagi/config.env"
demande "$p" 'git reset --hard'
# A file name that carries a quote stays valid JSON.
lancer guard-destructive.sh "$p" "$(entree_push 'cat "a\"b.pem"')"
[[ $sortie == *'reading a\"b.pem'* ]] || echoue "destructive: unescaped quote: \"$sortie\""

lancer guard-destructive.sh "$p" "$(entree_push "$longue")"
[[ $code -eq 0 && $sortie == '{"systemMessage": "Izanagi: command longer than 20000 characters, destructive actions not checked."}' ]] || echoue "destructive: command too long: \"${sortie:0:200}\""

laisse "$tmp/sans" 'git reset --hard'
laisse "$tmp/vide" 'rm -rf ..'

# --- verify-implementer.sh ---
p="$(nouveau_projet verif)"
cat >"$p/verif.sh" <<'FIN'
echo "ligne de la vérification"
touch temoin
exit "$(cat code)"
FIN
regler "$p" verification 'bash verif.sh'
entree_arret() { # entree_arret <identifiant> [dernier message] [transcript]
  printf '{"hook_event_name":"SubagentStop","stop_hook_active":false,"agent_id":"%s","agent_type":"izanagi:implementer","agent_transcript_path":"%s","last_assistant_message":"%s"}' \
    "$1" "${3:-}" "${2:-fini}"
}

echo 0 >"$p/code"
lancer verify-implementer.sh "$p" "$(entree_arret a1)"
[[ $code -eq 0 && -z $sortie && -e $p/temoin ]] || echoue "green verification: code $code, output \"$sortie\""

echo 1 >"$p/code"
for essai in 1 2; do
  lancer verify-implementer.sh "$p" "$(entree_arret a1)"
  [[ $code -eq 2 ]] || echoue "red verification, attempt $essai: code $code"
  grep -qF 'ligne de la vérification' <<<"$erreur" || echoue "the refusal does not show the verification's output: $erreur"
  grep -qF 'blocked status' <<<"$erreur" || echoue "the refusal does not name the exit status: $erreur"
  grep -qE '(Status: (blocked|question)|Statut : (bloqu|question))' <<<"$erreur" && echoue "the refusal writes the pattern the hook looks for in the transcript"
  [[ $(tail -n 1 "$p/.izanagi/refusals.log") == *'|main|verification|red verification' ]] || echoue "refusals.log: red verification not logged, attempt $essai"
done
lancer verify-implementer.sh "$p" "$(entree_arret a1)"
[[ $code -eq 0 ]] || echoue "third failure: code $code"
grep -qF '"systemMessage"' <<<"$sortie" || echoue "third failure: no warning: \"$sortie\""
[[ $(tail -n 1 "$p/.izanagi/refusals.log") == *'|main|verification|red verification after two refusals' ]] || echoue "refusals.log: third failure not logged"
lancer verify-implementer.sh "$p" "$(entree_arret a1)"
[[ $code -eq 2 ]] || echoue "the counter is not reset after the warning: code $code"

# Another subagent has its own counter.
lancer verify-implementer.sh "$p" "$(entree_arret b2)"
[[ $code -eq 2 ]] || echoue "second subagent: code $code"
lancer verify-implementer.sh "$p" "$(entree_arret b2)"
[[ $code -eq 2 ]] || echoue "second subagent, second failure: code $code"

# A green verification resets the counter.
echo 0 >"$p/code"
lancer verify-implementer.sh "$p" "$(entree_arret b2)"
echo 1 >"$p/code"
lancer verify-implementer.sh "$p" "$(entree_arret b2)"
lancer verify-implementer.sh "$p" "$(entree_arret b2)"
[[ $code -eq 2 ]] || echoue "counter not reset by a green verification: code $code"

# Status blocked or question, in English or in the form from before 0.10: no verification.
for statut in 'Status: blocked' 'Status: question' 'Statut : bloqué' 'Statut : question'; do
  rm -f "$p/temoin"
  lancer verify-implementer.sh "$p" "$(entree_arret c3 "$statut\\nUn test casse.")"
  [[ $code -eq 0 && -z $sortie ]] || echoue "status $statut: code $code"
  [[ ! -e $p/temoin ]] || echoue "status $statut: the verification ran"
done
# The status can be only in the end of the subagent's transcript.
printf '%s\n' '{"type":"user","message":"Status: done"}' '{"type":"assistant","tool_input":{"message":"Status: blocked\nUn test casse."}}' >"$tmp/transcript.jsonl"
rm -f "$p/temoin"
lancer verify-implementer.sh "$p" "$(entree_arret d4 'Rapport rendu.' "$tmp/transcript.jsonl")"
[[ $code -eq 0 && ! -e $p/temoin ]] || echoue "status read in the transcript: code $code"
# A "done" status with a red verification stays refused.
lancer verify-implementer.sh "$p" "$(entree_arret e5 'Status: done')"
[[ $code -eq 2 ]] || echoue "done status with a red verification: code $code"

regler "$p" hook_verification warn
lancer verify-implementer.sh "$p" "$(entree_arret f6)"
[[ $code -eq 0 ]] || echoue "hook_verification=warn: code $code"
[[ $sortie == "{\"systemMessage\": \"Izanagi: the verification fails when the implementer stops.\"}" ]] || echoue "hook_verification=warn: \"$sortie\""

sed -i '/^verification=/d' "$p/.izanagi/config.env"
regler "$p" hook_verification block
rm -f "$p/temoin"
lancer verify-implementer.sh "$p" "$(entree_arret g7)"
[[ $code -eq 0 && -z $sortie && ! -e $p/temoin ]] || echoue "without a verification key: code $code"

cp "$p/verif.sh" "$tmp/sans/verif.sh" && echo 1 >"$tmp/sans/code"
lancer verify-implementer.sh "$tmp/sans" "$(entree_arret h8)"
[[ $code -eq 0 && ! -e $tmp/sans/temoin ]] || echoue "outside an Izanagi project: code $code"

# canon() of guard-destructive.sh: under Git Bash, a folder addressed by its 8.3 short
# name (or by /tmp) is the same folder as its long form. The repository's parent
# asks, and a child of the temporary folder that does not exist yet does not.
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then
  court="$(cygpath -u "$(cygpath -d "$tmp")")"
  [[ -d $court ]] || echoue "canon: the short form of the temporary folder does not exist: $court"
  demande "$court/destructif" 'rm -rf ..' 'rm -rf ..'
  laisse "$court/destructif" "rm -rf $court/tmpdir/pas-encore/enfant"
  laisse "$p" "rm -rf $court/tmpdir/pas-encore/enfant"
else
  saute "canon: short names exist only under Git Bash"
fi

echo "hooks.sh: all cases pass"
if ((sauts > 0)); then echo "hooks.sh: $sauts skipped"; fi
