# ULDAQ Configuration Environment

[![Debian 12](https://github.com/jeonghanlee/uldaq-env/actions/workflows/debian12.yml/badge.svg)](https://github.com/jeonghanlee/uldaq-env/actions/workflows/debian12.yml)
[![Debian 13](https://github.com/jeonghanlee/uldaq-env/actions/workflows/debian13.yml/badge.svg)](https://github.com/jeonghanlee/uldaq-env/actions/workflows/debian13.yml)
[![Ubuntu 24.04](https://github.com/jeonghanlee/uldaq-env/actions/workflows/ubuntu24.yml/badge.svg)](https://github.com/jeonghanlee/uldaq-env/actions/workflows/ubuntu24.yml)
[![Ubuntu 26.04](https://github.com/jeonghanlee/uldaq-env/actions/workflows/ubuntu26.yml/badge.svg)](https://github.com/jeonghanlee/uldaq-env/actions/workflows/ubuntu26.yml)
[![Rocky8](https://github.com/jeonghanlee/uldaq-env/actions/workflows/rocky8.yml/badge.svg)](https://github.com/jeonghanlee/uldaq-env/actions/workflows/rocky8.yml)
[![Rocky9](https://github.com/jeonghanlee/uldaq-env/actions/workflows/rocky9.yml/badge.svg)](https://github.com/jeonghanlee/uldaq-env/actions/workflows/rocky9.yml)
[![Rocky10](https://github.com/jeonghanlee/uldaq-env/actions/workflows/rocky10.yml/badge.svg)](https://github.com/jeonghanlee/uldaq-env/actions/workflows/rocky10.yml)

MCC Universal Library for Linux (`uldaq`) Configuration Environment and its customized application.

* The source codes are located in <https://github.com/mccdaq/uldaq/>
* Required packages (Debian and its variants) as follows

```bash
apt install autoconf libtool libusb-1.0-0-dev patch
```

## About
This repository helps to build the `uldaq` package and its customized application consistently on Linux and macOS.

The default source is ULDAQ 1.2.2, upstream commit
`f87594f7db478adb736a7868859133c45b6ec6b7`. The required patch
`1.2.2-net-timeout.p0.patch` reports EOF and incomplete response headers as
errors, adds the network timeout configuration items described below, reports a
thermocouple configuration write that a TC-32 refuses, and corrects the
calibration table selection of the E-TC. Its
filename uses `SRC_VERSION`, independently of the slash in `SRC_TAG=tags/v1.2.2`,
and its paths are relative to the source root (`-p0`).

### Network timeouts

The patched library adds two configuration items for network devices, set with
`ulDevSetConfig()` and read with `ulDevGetConfig()`; the `index` argument is ignored.

| Item | Value | Default | Bounds |
| --- | --- | --- | --- |
| `DEV_CFG_NET_CONNECT_TIMEOUT` | milliseconds, 1 to 2147483647 | 3000 | The steps of `ulConnectDaqDevice()` that establish the connection (the MAC address query, the connection code query and the TCP connect) share one deadline taken from a monotonic clock, and, for the devices other than the TC-32 and the E-TC, the connection state query that follows a failed command |
| `DEV_CFG_NET_COMMAND_TIMEOUT` | milliseconds, 1 to 2147483647 | 3000 | The wait for each command, including the commands that `ulConnectDaqDevice()` sends after the connection is established |

A value outside the range returns `ERR_BAD_CONFIG_VAL` and leaves the stored value
unchanged; a USB device returns `ERR_BAD_DEV_TYPE`. Both items can be set after
`ulCreateDaqDevice()` and before `ulConnectDaqDevice()`. They belong to the device
object: they stay while the same handle is connected again and are lost when the
handle is released with `ulReleaseDaqDevice()`. A command of the TC-32 or the E-TC to
a device that stops answering ends after the command timeout with `ERR_DEV_NOT_CONNECTED`.
The other network devices follow the failed command with the connection state query,
so it takes up to the command timeout plus the connection timeout, and they return
`ERR_NET_TIMEOUT` when the device still answers the query. The kernel rounds a socket
timeout up by at most 12.5 percent, so a wait of several seconds can end later than its value.

```c
ulDevSetConfig(handle, DEV_CFG_NET_CONNECT_TIMEOUT, 0, 500);
ulDevSetConfig(handle, DEV_CFG_NET_COMMAND_TIMEOUT, 0, 500);
ulConnectDaqDevice(handle);
```

### Patch lifecycle

`conf`, `debugconf`, `conf.rocky8`, and `conf.rocky10` apply the patch before
configuration. `build` and `install` check that it is present in the source
and stop if it is missing, reverted, or incompatible. The explicit lifecycle
commands are:

```bash
make patch.apply
make patch.check
make patch.revert
```

`tools/apply_patch.bash` applies and checks the patch and `tools/revert_patch.bash`
reverts it; both are copies of the tools of the patch skill, and the origin, skill
commit, and digest of each are in the `.source` file beside it. Both classify the
patch first with `patch --dry-run` in both directions, so both can run again: a
second `make patch.apply` reports that the patch is already applied and changes
nothing, and a second `make patch.revert` reports that it is not applied and
changes nothing. A state that is neither stops with an error. The tools exit with
0 when done, already so, or skipped; 1 when `patch.check` finds the patch not
applied or `patch` fails while changing the source; 2 for a missing, empty, or
unreadable patch file; 3 when the state cannot be classified. A plain `patch`
call on a patched source would stop with "Reversed (or previously applied) patch
detected" and leave a `.rej` file; after such a stop, revert, remove the `.rej`
file, and apply again.

Reapply and rebuild after a revert. Do not install an earlier build after
changing the source. The patch covers the selected 1.2.2 source; another
`SRC_VERSION` requires its own compatible required patch. The inventory of the
carried patch is `patch/README.md`.

### Refused TC-32 type write

A network TC-32 answers a thermocouple type table write that it does not store with
a complete reply whose frame status is not 0. `ulAISetConfig()` with
`AI_CFG_CHAN_TC_TYPE` or `AI_CFG_CHAN_TYPE` then returns `ERR_DEV_NOT_READY` (86), for
every non-zero frame status, and the channel keeps the type it had. The connection
stays established, and the caller can send the write again. A real unit refused
writes sent a few milliseconds apart with frame status 3 and accepted the same
writes sent 0.2 s apart.

The frame status of every other command is not examined: the type table write
that `ulConnectDaqDevice()` sends for a disabled channel, the other configuration
writes of the TC-32, and the commands of the E-TC, the E-1608 and the E-DIO24.

### E-TC calibration table

`ulAISetConfig()` with `AI_CFG_CAL_TABLE_TYPE` and `AI_CTT_FACTORY` selects the factory
calibration table of an E-TC and leaves its open thermocouple detection mode as it
was. ULDAQ 1.2.2 clears the open detection bit of the measurement configuration
in place of the calibration bit for this value, so the field table stays selected
and the open thermocouple detection is enabled. The TC-32 is not affected.

## `uldaq` commands

By default, everything will be within `/usr/local` path. It can be customized via

```bash
echo "INSTALL_LOCATION=where...." > configure/CONFIG_SITE.local
```

* Build

```bash
make init
make conf
make build
make install
```

```bash
make init
make debugconf 
make build
make install
```

* Build on Rocky 8 or Red Hat Variant

Even if their compiler and linker is indeed very mordern, Red Hat made a choice to build their binutils packages to default to the order `RPATH` instead of `RUNPATH`. So we have to enable it by using the red hat specific configuration option.


```bash
make init
make conf.rocky8
make build
make install
```

* Build on Rocky 10

`conf.rocky10` calls the same configuration recipe as `conf.rocky8`. Both
targets retain the Red Hat linker settings and the configured installation
prefix. Existing calls to `conf.rocky8` remain supported.

```bash
make init
make conf.rocky10
make build
make install
```



* Others

After `make init`, `make all` runs configuration, build, and installation in
order, including with parallel Make. `make github` also initializes the
source, so it requires a fresh source directory. It keeps acquisition,
patching, and compilation under the caller's account and uses `SUDO` for
installation only when needed. On Linux, a writable installation prefix,
including a new nested prefix under a writable ancestor, does not use sudo.
Protected prefixes require an available sudo command and permission to use it.

```bash
make uninstall
make clean
make distclean
```

## Vendor record

On Linux, `make install` writes `<prefix>/cfg/uldaq/build-record` and its digest
file `<prefix>/cfg/uldaq/build-record.sha256` for the shared objects it
installed, in the `key=value` form that EPICS-env uses for its modules. Other
wrappers may install into the same prefix, so the list of files comes from a
staged installation of the configured source, never from a directory scan.
macOS installations write no record.

* `build-record`: the lines `format=1`, `name=uldaq`, `version` (the upstream
  version, `SRC_VERSION`), `tag` and `source` (the tag and the commit of this
  repository), `upstream` (`SRC_TAG` without the leading `tags/`), `patch` (one
  line naming the required patch file when the source clone carries it; no line
  when the patch is not applied, and `patch=unknown` when its state cannot be
  determined), and `arch` (`linux-` and the machine name), in this order. Then, for each
  installed shared object, `artifact=<path> <sha256>` directly followed by
  `buildid=<path> <hex>`, sorted by path, with the path relative to the prefix.
  The build-id is read by `readelf -n` from the installed file, or `none` when
  the file has none. Symbolic links and static archives are not listed.
* `tag` is the highest tag by version order on `HEAD`, `untagged`, or
  `unknown`; `source` is the full commit hash, followed by `+dirty` when a
  tracked file differs from `HEAD`, or `unknown` when it cannot be read from the
  repository root.
* `build-record.sha256`: one line, the sha256 of `build-record`.

A build-id identifies one binary built on one operating system; the source
identity is carried by `tag`, `source`, `upstream`, and `patch`. Both files are
written through a temporary file in the same directory and renamed, with the
mode the umask gives and no explicit `chmod`; `cfg` and `cfg/uldaq` are created
only when absent, and the digest file is written after the record. The files
are not tracked by Git and are rewritten completely on every install. `make
uninstall` runs the source uninstall, removes these two files, the directory
`cfg/uldaq`, and `cfg` when it is empty, and removes the directories that became
empty; it never removes the prefix itself or files of other wrappers.

## Requirements

Please take a look at the `uldaq` for the required packages. For macOS, I use `port` instead of `brew`.

## Verification

The [build verification](tests/README.md) runs the actual source acquisition,
patch targets, configure scripts, compilers, and installation commands. Linux
CI covers Debian 12 and 13, Ubuntu 24.04 and 26.04, and Rocky Linux 8, 9,
and 10, including ordinary-user and protected-prefix installations. Pushes
and pull requests that change only Markdown files or files under `docs/`
do not trigger these workflows.

The [timeout](tests/README.md#timeout-test), [refused write](tests/README.md#refused-write-test)
and [calibration table](tests/README.md#calibration-table-test) tests run the installed library
against a simulated device. They need a network namespace, so they run locally and not in CI.

Source commit, patch state, and the installed library hash identify this
build. The upstream `UL_VERSION` string remains 1.2.0 in ULDAQ 1.2.2 and is
not sufficient identity evidence. TC32 recovery additionally requires the
reconnect-capable consumer driver tracked in jeonghanlee/EPICS-env#120.

The observed results of the move to ULDAQ 1.2.2, taken on 2026-11-04, are recorded in
[ULDAQ 1.2.2 Verification](docs/verification-uldaq-1.2.2.md).
