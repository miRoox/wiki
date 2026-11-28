#!/usr/bin/env bash

## on Linux
# crontab -e
# 0 21 * * * /path/to/MyWiki/scripts/daily-update.sh

## on Windows
# Run bin/bash.exe from Git for Windows with scripts/daily-update.sh as its argument.

set -e

cd "$(dirname "$0")/.."
FOLDER=tiddlers

git pull --ff-only --no-recurse-submodules
git submodule sync --recursive
git submodule update --init --recursive

# A running TiddlyWiki serves an in-memory copy of the files on disk.
if [[ -n ${WIKI_PM2_APP:-} ]]; then
    loaded_revision=$(git rev-parse --git-path wiki-loaded-revision)
    revision=$(git rev-parse HEAD)
    if [[ ! -f $loaded_revision || $(cat "$loaded_revision") != "$revision" ]]; then
        pm2 restart "$WIKI_PM2_APP"
        echo "$revision" > "$loaded_revision"
    fi
fi

if ! git diff --cached --quiet -- . ':(exclude)tiddlers'; then
    echo 'Unrelated changes are staged. Leaving the index intact.' >&2
    exit 1
fi
git add "$FOLDER"
if git diff --quiet --staged -- "$FOLDER"; then
    echo "No updates today"
else
    uv run --locked python scripts/git-commit.py
fi
# A previous run may have committed successfully before its push failed.
if [[ $(git rev-list --count '@{upstream}..HEAD') != 0 ]]; then
    git push
fi
