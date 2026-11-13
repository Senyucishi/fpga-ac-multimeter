#!/bin/sh
set -eu

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

verify_only=false
case "$#" in
    0) ;;
    1) [ "$1" = --verify-only ] || fail "Usage: $0 [--verify-only]"
       verify_only=true ;;
    *) fail "Usage: $0 [--verify-only]" ;;
esac

branch=$(git symbolic-ref --quiet --short HEAD) ||
    fail "Switch to the local branch you want to upload."
local_sha=$(git rev-parse --verify "refs/heads/$branch") ||
    fail "Commit the files you want to upload first."
ref="refs/heads/$branch"

push_url=$(git remote get-url --push --all origin) ||
    fail "Configure origin with the GitHub repository's SSH URL."
case "$push_url" in
    *'
'*) fail "origin has multiple push URLs. Configure a single GitHub SSH URL." ;;
    git@github.com:*) repository=${push_url#git@github.com:} ;;
    ssh://git@github.com/*|ssh://git@github.com:22/*|ssh://git@ssh.github.com:443/*)
        host_and_path=${push_url#ssh://}
        repository=${host_and_path#*/} ;;
    *) fail "origin must use a GitHub SSH URL, such as git@github.com:OWNER/REPO.git." ;;
esac

if [ "$verify_only" = false ]; then
    git push --set-upstream origin "$ref:$ref"
fi

if remote_ref=$(git ls-remote --exit-code "$push_url" "$ref"); then
    remote_sha=$(printf '%s\n' "$remote_ref" | cut -f 1)
else
    fail "Could not read $ref from GitHub over SSH."
fi

if [ "$local_sha" != "$remote_sha" ]; then
    printf 'Verification failed for %s\nLocal:  %s\nGitHub: %s\n' \
        "$branch" "$local_sha" "$remote_sha" >&2
    exit 1
fi

printf 'Verified %s at %s over SSH\n' "$branch" "$local_sha"
printf 'https://github.com/%s/commit/%s\n' "${repository%.git}" "$local_sha"
