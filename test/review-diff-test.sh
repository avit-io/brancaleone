#!/usr/bin/env bash
# The way of the verb review, without claude: a repository of two commits, and a band that
# answers by itself.  bash test/review-diff-test.sh verbs/review-diff: the script itself, so
# that the band found on the path is this one.
set -euo pipefail
script=$(readlink -f "$1")
review() { bash "$script" "$@"; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"

# A band that says what it was given: the edict, and the diff it read, beside it.
mkdir bin
cat >bin/brancaleone <<'EOF'
#!/bin/sh
cat >"$BAND_READ"
echo '(:verdetto SOSPENDO_IL_GIUDIZIO :lignaggio NOBILE :sintesi "s" :conti (:critici 0 :gravi 1 :veniali 0) :doglianze nil)'
EOF
chmod +x bin/brancaleone
export PATH="$work/bin:$PATH" BAND_READ="$work/read"

git init --quiet -b main repo
git -C repo -c user.name=t -c user.email=t@t commit --quiet --allow-empty -m zero
echo '(defun uno () 1)' >repo/uno.el
git -C repo add uno.el
git -C repo -c user.name=t -c user.email=t@t commit --quiet -m uno
git -C repo branch base HEAD~1

fails() { # CODE COMMAND...: the command leaves with CODE
  local want=$1 code=0
  shift
  "$@" >/dev/null 2>&1 || code=$?
  [ "$code" = "$want" ] || { echo "FAIL: $* left with $code, not $want" >&2; exit 1; }
}

# A repository of this machine is not judged, unless whoever runs it says so.
fails 2 review "$work/repo" main base
fails 2 review "file://$work/repo" main base
fails 2 review "ext::sh -c touch% /tmp/x" main base
fails 2 review https://example.invalid/r --upload-pack=x base
fails 2 review https://example.invalid/r main
export BRANCALEONE_REVIEW_PROTOCOLS=file

# The diff from base to main is what the band reads, and its edict is the answer.
out=$(review "$work/repo" main base)
[ "$out" = '(:verdetto SOSPENDO_IL_GIUDIZIO :lignaggio NOBILE :sintesi "s" :conti (:critici 0 :gravi 1 :veniali 0) :doglianze nil)' ] ||
  { echo "FAIL: the edict is $out" >&2; exit 1; }
grep -q '^+(defun uno () 1)$' "$work/read" || { echo "FAIL: the band did not read the diff" >&2; exit 1; }

# Nothing between two names, or a name that is not there: 1.
fails 1 review "$work/repo" main main
fails 1 review "$work/repo" main nowhere
echo "review-diff: ok"
