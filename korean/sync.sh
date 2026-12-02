#!/usr/bin/env bash
# Merge upstream KriZygisk master into the current branch and keep Korean.
# Upstream's files are taken exactly as upstream has them (this resolves every conflict),
# then korean/apply_korean.py adds Korean on top. So this branch must stay
# "upstream + Korean": other local edits to upstream files would be replaced.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
UPSTREAM_URL=${UPSTREAM_URL:-https://github.com/krilikd-factory/KriZygisk}
out=${GITHUB_OUTPUT:-/dev/null}

git fetch -q --no-tags "$UPSTREAM_URL" master
up=$(git rev-parse FETCH_HEAD)
if git merge-base --is-ancestor "$up" HEAD; then
  echo "Already up to date with upstream ($(git rev-parse --short "$up"))."
  echo "changed=false" >> "$out"
  exit 0
fi
echo "Upstream: $(git rev-list --count HEAD.."$up") new commit(s), up to $(git log -1 --format='%h %s' "$up")"

git merge --no-commit --no-ff "$up" >/dev/null 2>&1 || echo "Conflicts: resolving to upstream's files, then Korean again."
# A conflicted file that upstream deleted goes away.
git diff --name-only --diff-filter=U -z | while IFS= read -r -d '' f; do
  git cat-file -e "$up:$f" 2>/dev/null || git rm -q -f -- "$f"
done
git checkout "$up" -- .
python3 korean/apply_korean.py . --extras
git add -A
git commit -q -m "Merge upstream $(git rev-parse --short "$up"); keep Korean"
echo "changed=true" >> "$out"
git log -1 --oneline
