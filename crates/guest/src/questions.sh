# The questions that `guest ask` puts to a machine. This only reads, needs no root, leaves nothing,
# and gets along with the small shells of small systems.
say() { printf '%s\t%s\n' "$1" "$2"; }

# A greeting may have left its last line open.
echo

say system "$(uname -s)"
say kernel "$(uname -r)"
say machine "$(uname -m)"
[ "$(uname -s)" = Linux ] || exit 0

say os "$(sed -n 's/^PRETTY_NAME=//p' /etc/os-release 2>/dev/null | tr -d '"')"
say page "$(getconf PAGESIZE 2>/dev/null)"
say memory "$(sed -n 's/^MemTotal: *\([0-9]*\) kB$/\1/p' /proc/meminfo)"
say disk "$(df -Pk /var/lib 2>/dev/null | sed 1d | awk '{ print $(NF - 4), $(NF - 3) }')"
say groups "$(cat /sys/fs/cgroup/cgroup.controllers 2>/dev/null)"
say accounts "$(cat /proc/sys/user/max_user_namespaces 2>/dev/null)"
[ ! -d /run/systemd/system ] ||
  say systemd "$(systemctl --version 2>/dev/null | sed -n '1s/^systemd \([0-9]*\).*/\1/p')"
{ [ "$(id -u)" != 0 ] && ! command -v sudo >/dev/null 2>&1; } || say root yes
[ ! -e /dev/kvm ] || say kvm yes

# A part of the kernel is loaded, or built in, or lies in the folder of its modules.
has() {
  [ ! -d "/sys/module/$1" ] || return 0
  ! grep -qs "[[:space:]]$1\$" /proc/filesystems || return 0
  for modules in /lib/modules /usr/lib/modules /run/booted-system/kernel-modules/lib/modules; do
    modules=$modules/$(uname -r)
    ! grep -qsE "(^|/)$1\\.ko" "$modules/modules.builtin" "$modules/modules.dep" || return 0
  done
  return 1
}
for part in loop erofs overlay; do ! has "$part" || say part "$part"; done
