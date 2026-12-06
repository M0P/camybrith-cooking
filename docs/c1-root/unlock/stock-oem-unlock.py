#!/usr/bin/env python3
"""Send `oem unlock` to the stock Allwinner fastboot (1f3a:1010) of the C1.

The platform `fastboot` CLI does not talk to this gadget (see unlock-notes.md).
This reuses the transport from Glassworks' fastboot-usb.py, which does, and
relaxes its command filter for exactly one command: `oem unlock`.

    stock-oem-unlock.py status     # getvar: version, secure, unlocked
    stock-oem-unlock.py unlock     # send `oem unlock` once, read state back
    stock-oem-unlock.py reboot     # leave fastboot

`status` and the read-backs are informational only. This stock U-Boot answers
`getvar` with "FAIL :secure mode,fastboot limited used"; `unlock` therefore
does not depend on any read succeeding.

Prerequisite: "OEM unlocking" enabled in Android's developer options. Without
it the reply is "FAIL ability is 0. Permission denied for this command!".

The unlock wipes userdata on this unit. Run it only while the stock recovery's
"Reboot to bootloader" has put the device into 1f3a:1010.

Needs pyusb and a local copy of fastboot-usb.py from
https://github.com/GlassworksHQ/glassworks
(tree 8c556f13b09c7ca79f82c24c714866f266accae9, frames/aqara-s1-plus/tools/fel/):

    FASTBOOT_USB=/path/to/fastboot-usb.py python3 stock-oem-unlock.py unlock

Without FASTBOOT_USB, a fastboot-usb.py next to this script is used.
"""
import importlib.util
import os
import sys
import time

ALLOWED = ("oem unlock",)
READBACK = ("version", "secure", "unlocked")
USAGE = ("usage: stock-oem-unlock.py status|unlock|reboot\n"
         "  status  getvar: version, secure, unlocked (may be refused)\n"
         "  unlock  send `oem unlock` once, then read the state back\n"
         "  reboot  leave fastboot")


def find_src():
    src = os.environ.get("FASTBOOT_USB")
    if src:
        return src
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "fastboot-usb.py")


def load(path):
    if not os.path.isfile(path):
        sys.exit(f"fastboot-usb.py not found: {path}\n"
                 "Pass FASTBOOT_USB=/path/to/fastboot-usb.py (see the docstring).")
    spec = importlib.util.spec_from_file_location("fbu", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def print_var(m, fb, name):
    try:
        print(f"{name}: {m.show(name, fb.getvar(name))}")
    except Exception as e:  # the stock U-Boot refuses getvar; that is not an error here
        print(f"{name}: {e}")


def main(argv):
    if len(argv) != 2 or argv[1] not in ("status", "unlock", "reboot"):
        sys.stderr.write(USAGE + "\n")
        return 2
    m = load(find_src())

    def check(cmd):
        if cmd in ("boot", "reboot") or cmd in ALLOWED:
            return
        if cmd.startswith("getvar:") and 7 < len(cmd) <= 64 and all(
                c.isalnum() or c in "-_:." for c in cmd[7:]):
            return
        raise m.Refused(f"refused: {cmd.split(':')[0]!r}")

    m.check_command = check
    wait_s = int(os.environ.get("FASTBOOT_USB_WAIT", "180"))

    try:
        fb = m.Fastboot(m.PyUsb(wait_s))
    except m.FastbootError as e:
        sys.exit(str(e))

    if argv[1] == "status":
        for name in READBACK:
            print_var(m, fb, name)
        return 0

    if argv[1] == "reboot":
        m.reboot(fb)
        print("reboot: sent")
        return 0

    for name in READBACK:
        print_var(m, fb, name)
    print("--- sending oem unlock ---")
    try:
        fb.send("oem unlock")
        kind, value = fb.reply("oem unlock", 120_000)
    except m.Timeout:
        print("oem unlock: no reply in 120 s (the device may still be working)")
    except m.FastbootError as e:
        msg = str(e)
        print(msg if msg.startswith("oem unlock:") else f"oem unlock: {msg}")
        if "ability is 0" in msg:
            print("Enable \"OEM unlocking\" in Android's developer options, "
                  "then enter the bootloader again.")
        return 1
    else:
        print(f"oem unlock: {kind}{value}")
    time.sleep(3)
    for name in ("unlocked", "secure"):
        print_var(m, fb, name)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
