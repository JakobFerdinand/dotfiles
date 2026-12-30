#!/bin/sh
# mit sudo ausfuehren
set -e
u=${SUDO_USER:?bitte mit sudo ausfuehren}
d=$(dirname "$0")
install -o root -g root -m 755 "$d/gpu-pstate" /usr/local/bin/gpu-pstate
t=$(mktemp)
h=/usr/local/bin/gpu-pstate
echo "$u ALL=(root) NOPASSWD: $h status, $h 07, $h 0a, $h 0e, $h 0f" > "$t"
visudo -cf "$t"
install -o root -g root -m 440 "$t" /etc/sudoers.d/gpu-pstate
rm "$t"
echo OK
