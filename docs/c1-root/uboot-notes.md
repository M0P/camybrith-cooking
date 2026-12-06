# U-Boot used on the C1

There are **no C1-specific U-Boot patches**. The unit booted the unmodified
**Glassworks Aqara Panel Hub S1 Plus** build, which targets the same Allwinner
A133. The S1's DDR4 setup matches this board closely enough that the SPL
returns to FEL and U-Boot fastboot comes up.

Source tree and commit we used:

- Repository: <https://github.com/GlassworksHQ/glassworks>
- Commit: `8c556f13b09c7ca79f82c24c714866f266accae9`
- FEL tooling: `frames/aqara-s1-plus/tools/fel/`

## Prebuilt binaries that booted on the C1

The exact release assets we loaded over FEL (not rebuilt locally):

| File | Size | SHA256 |
|---|---|---|
| [`u-boot-sunxi-with-spl.bin`](https://github.com/GlassworksHQ/glassworks/releases/download/installer-files-2/u-boot-sunxi-with-spl.bin) | 810,741 | `b2e6820a4b5d1a074b97d0b9135da06b3f378f893418a6b33dc99d81f4621ffa` |
| [`u-boot.bin`](https://github.com/GlassworksHQ/glassworks/releases/download/installer-files-2/u-boot.bin) | 714,184 | `ea0050fd92e46dffcd5a61e286b991bc19d62f383e8d9611c111585cd576b98e` |

They report themselves as `U-Boot 2027.01-rc1 (Nov 10 2026)` built for
`aqara,s1-plus`. If your files have these hashes, you have the known-working
pair; no rebuild and no patch work is needed.

## The two patches in that tree that matter here

Both are applied in the Glassworks build; we did not modify them. Pinned links
and their SHA256:

**`0001-sunxi-a133-ddr4-match-boot0-controller-setup.patch`**
`c79eba07a12a388d4abb66e1a4e69dc3f063e0149245709dce67790c98f449ab`

<https://github.com/GlassworksHQ/glassworks/blob/8c556f13b09c7ca79f82c24c714866f266accae9/frames/aqara-s1-plus/tools/fel/uboot/patches/0001-sunxi-a133-ddr4-match-boot0-controller-setup.patch>

Brings the mainline A133 DDR4 init in line with what the stock boot0 does on
the S1 (address map, no geardown, MR0, timing parameters). This is what makes
the SPL's DRAM init survive on this class of board. On our C1 the SPL came back
to FEL after `sunxi-fel spl`, which is the check that it worked.

**`0002-fastboot-add-upload-command.patch`**
`378175f047edcfda52fa631c54c997adfcd4e95b752000393dfa41a0b1df1509`

<https://github.com/GlassworksHQ/glassworks/blob/8c556f13b09c7ca79f82c24c714866f266accae9/frames/aqara-s1-plus/tools/fel/uboot/patches/0002-fastboot-add-upload-command.patch>

Adds a `upload` fastboot command and the `fastboot_upload_size` variable, so a
host can pull the staging buffer with `fastboot get_staged`. This is how the
partition backup was read over fastboot:

```
fastboot oem run:"mmc dev 1"
fastboot oem run:"part start mmc 1 boot s"
fastboot oem run:"part size mmc 1 boot n"
fastboot oem run:"mmc read 0x50000000 $s $n"
fastboot oem run:"setexpr fastboot_upload_size $n * 200"
fastboot get_staged boot.img
```

(`$s`/`$n` are U-Boot variables; `0x50000000` is `CONFIG_FASTBOOT_BUF_ADDR`.)
Without the patch, `get_staged` is not available and the same data has to be
read another way.

## How U-Boot was started (RAM only)

```
sunxi-fel ver                                   # AWUSBFEX soc=00001855
sunxi-fel spl u-boot-sunxi-with-spl.bin
# then u-boot.bin in 64 KiB chunks to 0x4a000000, and:
sunxi-fel reset64 0x4a000000
```

`sunxi-fel` came from sunxi-tools commit `0237931`. Nothing is written to eMMC
in this step; the board then enumerates as Allwinner fastboot `1f3a:1010`.

If the SPL does not return to FEL, DRAM init hung: power-cycle and try again.
Do not continue to any write step in that state.

## Notes and caveats

- The S1 device tree is used as-is. The C1's panel, backlight and serial port
  are handled by the stock Android/vendor stack, not by this U-Boot; it is only
  the FEL/fastboot vehicle for backup and flashing.
- The binaries are GPL-2.0+ (U-Boot) and carry a TF-A BL31 inside the SPL
  image; they remain under their upstream licenses. They are linked here, not
  redistributed.
- The stock bootloader's own fastboot is a different beast (see
  `unlock-notes.md`); this U-Boot is only used in RAM.
