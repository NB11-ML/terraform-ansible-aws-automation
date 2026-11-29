#!/usr/bin/env bash

set -e 

mkdir -p keys

if [ ! -f keys/lab_key ]; then
    ssh-keygen -t ed25519 -f keys/lab_key -N ""
fi
chmod 600 keys/lab_key
grep -qxF "keys/" .gitignore 2>/dev/null || echo "keys/" >> .gitignore
echo "key ready at keys/lab_key"

    