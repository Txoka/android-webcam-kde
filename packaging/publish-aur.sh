#!/usr/bin/env bash
set -euo pipefail
: "${AUR_SSH_PRIVATE_KEY:?Configure the AUR publishing key in GitHub Actions}"
umask 077
private=$(mktemp -d)
trap 'rm -rf -- "$private"' EXIT
printf '%s\n' "$AUR_SSH_PRIVATE_KEY" > "$private/key"
unset AUR_SSH_PRIVATE_KEY
export GIT_SSH_COMMAND="ssh -F /dev/null -i $private/key -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=15 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$PWD/packaging/known_hosts"
git -c init.defaultBranch=master clone ssh://aur@aur.archlinux.org/android-webcam-kde.git "$private/repo"
repo="$private/repo"
version=$(awk '$1 == "pkgver" {print $3}' build/aur/.SRCINFO)
if [[ -f $repo/.SRCINFO ]]; then
    old=$(awk '$1 == "pkgver" {print $3}' "$repo/.SRCINFO")
    if [[ $old == "$version" ]]; then
        cmp "$repo/.SRCINFO" build/aur/.SRCINFO
        cmp "$repo/PKGBUILD" build/aur/PKGBUILD
        echo "AUR already has $version"
        exit 0
    fi
    [[ $(printf '%s\n' "$old" "$version" | sort -V | tail -1) == "$version" ]] ||
        { echo "Refusing to downgrade $old to $version"; exit 1; }
fi
install -m644 build/aur/{PKGBUILD,.SRCINFO} "$repo/"
git -C "$repo" add PKGBUILD .SRCINFO
git -C "$repo" -c user.name=Txoka -c user.email=asiertxoka.2@gmail.com commit -m "Update android-webcam-kde to $version"
git -C "$repo" push origin HEAD:master
