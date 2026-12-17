#!/usr/bin/env bash
# CI: let the runner's user (and so the dev container) open /dev/kvm, for the
# Android emulator (docs/adr/1072-*.md). GitHub's Linux runners have KVM; the
# udev rule is the one GitHub's changelog of 2024-04-02 ("hardware-accelerated
# Android virtualization") gives. Fails when the runner has no /dev/kvm.
set -euo pipefail

echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' |
    sudo tee /etc/udev/rules.d/99-kvm4all.rules >/dev/null
sudo udevadm control --reload-rules
sudo udevadm trigger --name-match=kvm
[ -e /dev/kvm ] || { echo "ci-kvm: this runner has no /dev/kvm" >&2; exit 1; }
for _ in 1 2 3 4 5; do
    [ -r /dev/kvm ] && [ -w /dev/kvm ] && break
    sleep 1
done
ls -l /dev/kvm
[ -r /dev/kvm ] && [ -w /dev/kvm ] || { echo "ci-kvm: /dev/kvm is not usable" >&2; exit 1; }
