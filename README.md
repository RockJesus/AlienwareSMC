# AlienwareSMC

Dell / Alienware laptop SMM fan plugin for macOS, derived from
[`acidanthera/VirtualSMC`](https://github.com/acidanthera/VirtualSMC) `Sensors/SMCDellSensors`.

It talks to the Dell SMM BIOS interface (`out 0xb2` / `out 0x84`, command `0x??a3`) to expose
fan RPM and BIOS temperatures through VirtualSMC, so tools such as
HWMonitorSMC2 / iStat Menus / Stats can read fan speed on Alienware (and many Dell) machines.

## Why this fork

The upstream plugin gives up silently on machines where the documented prerequisites fail —
on macOS 26 (Tahoe) / x86_64 its `probe()` returns `nullptr` on an Alienware 17 R4, giving
`SMCDellSensors: !registered, !matched` and no fan readings at all. This fork keeps the same
SMM protocol but makes the plugin diagnosable and more tolerant:

| Area | Upstream | AlienwareSMC |
|---|---|---|
| CPU0 thread affinity (`ThreadBind` / `pmKextRegister`) | fatal if it fails | logs the failure, still issues SMM calls |
| DELL/DIAG signature check | fatal if it fails | logs it, does not abort (Linux `dell-smm-hwmon` has the same `force=1` escape hatch) |
| Fan enumeration | `GET_FAN` only | `GET_FAN`, then `GET_SPEED` fallback, nominal-RPM based unit detection (30 rpm vs 1 rpm) |
| Diagnostics | none | `SMMSignature`, `SMMProbeCPU`, `SMMBindResult`, `SMMFanCount`, `SMMFanNominalHigh`, `SMMFanSpeed0..3`, `SMMFanStatus0..3` published to the IORegistry |

The IORegistry properties are the point of the fork: when fans still do not appear you can tell
whether the SMM mailbox answered, which CPU the probe ran on, and how many fans the BIOS reported.

## Requirements

- Lilu + VirtualSMC loaded (VirtualSMC 1.3.x or newer)
- OpenCore or Clover; kext must be injected for the target machine
- x86_64 (this is an Intel-only plugin; it does nothing on Apple Silicon)

Tested on: Alienware 17 R4 (i7-7700HQ, BIOS 1.18.0), macOS 26.7.2.
Dell laptops exposing the standard SMM fan interface should work as well.

## Install

1. Drop `AlienwareSMC.kext` into `EFI/OC/Kexts/` (or `EFI/CLOVER/kexts/Other/`).
2. Add it to `Kernel -> Add` in `config.plist` (OpenCore), after VirtualSMC.
3. Remove or disable the upstream `SMCDellSensors.kext` — both plugins claim the same hardware.
4. Reboot.

The kext is **unsigned**. With SIP enabled you may need `csr-active-config` allowing unsigned
kexts, or sign it with your own Developer ID before use.

## Verify

```bash
ioreg -l | grep -E 'SMM(Signature|ProbeCPU|BindResult|FanCount|FanSpeed|FanStatus)'
```

Expected on a working machine: `SMMSignature` = `1179862087` (`0x44494147`, "DIAG"),
`SMMFanCount` >= 1 and `SMMFanSpeed0` moving with load. When speed stays at 0 while
`SMMFanCount` is 0, the SMM mailbox is not answering on that firmware.

Kernel log (`log show --predicate 'process == "kernel"' --last boot | grep -i alienware`) shows
which step failed.

## Build

```bash
./build.sh          # downloads VirtualSMC + Lilu + MacKernelSDK, patches, builds, packages
```

Output: `dist/AlienwareSMC.kext` and `dist/AlienwareSMC-1.0.0.zip`.
`build.sh` fetches upstream `master` each run; `payload/` holds the modified
`SMIMonitor.{hpp,cpp}` and `SMCDellSensors.cpp` that are copied over `Sensors/SMCDellSensors/`.

Note: `payload/` keeps the upstream file names and the internal C++ class name `SMCDellSensors`,
because the upstream Xcode target compiles those fixed paths. Only the product identity
(bundle id, kext name, executable name, `IOMatchCategory`) is renamed to `AlienwareSMC`,
while `IOClass` intentionally stays `SMCDellSensors`.

## Credits & license

SMM protocol and original plugin: `acidanthera/VirtualSMC`, `linux/dell-smm-hwmon`.
BSD 3-Clause, see `LICENSE.txt`.
