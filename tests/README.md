# Build And Installation Verification

`test_build.bash` copies the real build files into fresh isolated directories
and invokes their actual Make targets. The first source initialization uses
the configured upstream repository. Later cases clone that real Git checkout
as a local source cache; each clone must resolve to the expected 1.2.2 commit.
No configure, compiler, patch, installation, or internal library operation is
replaced with a substitute.

## Execution

Install the repository's build dependencies, Bash, Git, `patch`, and the binutils
package that provides `readelf`. Choose a new workspace path for each run; the
suite retains it on both success and failure.

```bash
bash tests/test_build.bash --workspace /tmp/uldaq-build-check
```

Use `--config-target conf.rocky8` for the direct Rocky 8 configuration path.
The `all` and `github` cases exercise their own default configuration step.
The existing Linux workflows run the suite as root and then run `--mode user`
and `--mode protected --protected-prefix /opt/uldaq-ci` as an ordinary user.
Those permission cases require disposable containers with a container-local
passwordless sudo policy; they do not modify host policy or host prefixes.

The suite requires Bash 4.4 or newer. Exit status 0 is Passed, 1 is Failed, and
2 is Incomplete.

## Required Cases

| Case | Real Path | Required Result |
| --- | --- | --- |
| Source identity | `init` and upstream Git checkout | Expected 1.2.2 commit |
| Patch lifecycle | Apply, apply again, revert, reapply | The receive correction block, the connection deadline and both timeout configuration items present after apply; idempotence, byte-exact restoration and reapplication |
| Unpatched source | Direct `build` and `install` | Nonzero exit with the required-patch diagnostic |
| Invalid required patch | Missing, empty, and incompatible patch through `build`, `all`, `github`, and `install` | Nonzero exit and the required-patch diagnostic before configuration, compilation, or installation |
| Direct workflow | `init`, configuration, `build`, `install`; original and prepatched source | Corrected installed headers and shared library |
| Combined workflow | `init`, then parallel `all`; original and prepatched source | Ordered configuration, build, and corrected installation |
| Complete workflow | Parallel `github` from a fresh source directory | Source initialization and corrected installation |
| Writable prefix | Ordinary-user `github` into a new nested prefix, then installation into that existing prefix | Every installed path belongs to the invoking user |
| Protected prefix | Ordinary-user `github` with container-local sudo | Installed artifacts belong to root; source and build files remain user-owned |
| Vendor record, no Git checkout | Every installation above | `cfg` holds only the directory `uldaq` with `build-record` and `build-record.sha256`; `build-record` equals the expected lines, with the `readelf` build-id and the SHA-256 of the installed shared object, `tag=unknown` and `source=unknown`, the upstream version and tag, the patch file name, and the architecture; the digest file equals the SHA-256 of `build-record` |
| Vendor record, Git checkout | Installation from a Git checkout: untagged commit, several tags on `HEAD`, modified tracked file | `tag=untagged`, then the highest tag by version order, then `source=<hash>+dirty` |
| Vendor record, patch states | The record writer called directly after `patch.revert`, and again with a patch file that names another source file | No patch line when the patch is not applied, and `patch=unknown` when its state cannot be classified |
| Uninstall | `uninstall` twice with another wrapper's files in the same prefix | Only this wrapper's files and emptied directories are removed; the second run exits 0 and removes nothing |

## Evidence And Verdicts

Each run records hashes of the complete declared build/test input set in
`source.tsv`, native command arguments, UTC start times, elapsed time and
exit codes in `commands.tsv`, and full command output under `logs/`. Every
assertion is persisted in `checks.tsv`; installed header and library hashes
and ownership are retained in the `*-installation.txt` records. `result.txt`
records the final outcome and whether all required cases completed. A confirmed
failed assertion remains Failed; a run that stops without a failed assertion is
Incomplete. Only a completed run with no failures is Passed.

The suite has no sustained-rate or long-duration acceptance claim. A command
has a 900-second execution bound; it is an execution limit, not a performance
requirement. The case matrix above defines coverage. File removal and invalid
patch contents are faults at the actual filesystem input boundary. Installation
checks consume the files produced by the real installer, not a success marker.

The baseline patch cycle is the bounded rehearsal before compilation. Required
input faults are checked before longer builds. Keep the first failed evidence
unchanged when correcting a tool, and run corrected bytes in a new workspace.
Output capture is sequential and file-backed; it does not collect a continuous
event stream or require rate, rotation, clock-boundary, or replay services.

## Regression Controls

`mutations.tsv` lists each mutation with its expected failing assertion;
`build-mutants.bash` builds one scratch copy per row, requires the old text to
occur exactly once, and records the file hashes before and after the change. Run
the suite on each copy and compare the failing assertion with the table. The
rows are: use a literal `sudo` on the library install of `src_install` (ownership assertion), remove
`build`'s patch prerequisite (unpatched-source assertion), drop a line of the
`build-record` (record assertion), and remove the whole `cfg` directory on
uninstall (uninstall assertion). Further rows break the tag order of the record
(`sort -V` replaced by a plain sort), drop the `+dirty` marker, set the
privilege variable to always use `sudo` (ownership assertion), write a patch
line for a patch that is not applied, and drop the `patch=unknown` line for an
unclassifiable patch. A failure at an unrelated setup step does not
establish a regression.

## Timeout Test

`test_timeout.pl` checks the network timeout configuration items against an installed
patched library. The library and the client calls are real; only the external TC32
endpoint is simulated, by `fixtures/TC32.pm` (a copy of the measComp fixture; the origin
commit and SHA-256 are in `fixtures/TC32.pm.source`). The test is not part of the
continuous-integration workflows, because it needs a network namespace.

```bash
perl tests/test_timeout.pl --prefix /opt/uldaq --workspace /tmp/uldaq-timeout-check
```

The prefix holds `include/uldaq.h` and `lib/libuldaq.so`. The script re-executes itself
under `unshare -Urn`, creates the dummy interface `sim0` and the fixture address on `lo`,
compiles `timeout_client.cpp` against the library, and drives the client through a line
protocol while it serves the fixture. Requirements: Perl with core modules only (the
fixture states Perl 5.26 or newer), `g++`, `ip`, and `unshare`. Exit status 0 is Passed,
1 is Failed, 2 is Incomplete.

| Claim | Fault | Required result |
| --- | --- | --- |
| Defaults | none | Both items read 3000 |
| Set and read | none | The set values are read back |
| Invalid values | `0`, `-1`, `2147483648` | `ERR_BAD_CONFIG_VAL`, stored values unchanged |
| Connect bound | device does not answer UDP queries | `ulConnectDaqDevice()` fails within the window of the connection timeout: 700 ms with the command timeout set to 300 ms (a step that still used the command timeout would end early), and the default 3000 ms |
| Command bound | device accepts a command and stops answering | The command fails with `ERR_DEV_NOT_CONNECTED` within the window of the command timeout alone (400 ms, with the connection timeout set to 600 ms: a state query that waited for it would end later) |
| Reconnect | none | The values stay when the same handle is connected again |
| Exposure | the `timeout` fault | The fixture records the fault, and records no unsupported request |

A wait of expected length T must end no earlier than T minus 5 ms and no later than
1.125 T plus 100 ms: the kernel timer wheel rounds a socket timeout up by at most 12.5
percent. A run keeps `checks.tsv`, `client.txt`, `commands.txt`, `library.txt` (resolved
library path and SHA-256), and `result.txt` in the workspace.

`timeout-mutations.json` lists six mutations of the patched `NetDaqDevice.cpp` and `ETc32.h` with the
expected failing checks. Build the scratch copies with `build-mutants.py` of the
test-framework skill on a built source tree, rebuild each copy, and run the test against
its library; a mutation counts only when the failing checks match the table and the
source hash read by the build equals `mutated_sha256`.

Not covered: the TCP connect step (the fixture cannot drop the SYN packet separately from
the UDP queries), the connection code query as the step that ends the wait, USB devices,
and real hardware.

## Refused Write Test

`test_refused_write.pl` checks the thermocouple configuration writes of a TC32 against an
installed patched library. The library and the client calls are real; only the external
TC32 endpoint is simulated, by `fixtures/TC32.pm`. A refusal is the status fault of the
fixture: a complete checksummed reply with a non-zero frame status and no payload, the
frame a real unit sent for a write that it did not store. Run the test when
`src/net/ai/AiETc32.cpp` of the patch, the fixture, the client or the test changes. It
needs a network namespace and is not part of the continuous-integration workflows.

```bash
perl tests/test_refused_write.pl --prefix /opt/uldaq --workspace /tmp/uldaq-refused-check
```

The prefix, the namespace, the requirements and the exit status are those of the timeout
test; the client is `refused_write_client.cpp`.

| Claim | Fault | Required result |
| --- | --- | --- |
| Accepted thermocouple type write | none | `AI_CFG_CHAN_TC_TYPE` returns `ERR_NO_ERROR` and the new type is read back |
| Refused thermocouple type write | frame status 3 | `ERR_DEV_NOT_READY` |
| Write after a refusal | none | `ERR_NO_ERROR` and the new type is read back |
| Accepted channel type write | none | `AI_CFG_CHAN_TYPE` returns `ERR_NO_ERROR` and `AI_DISABLED` is read back |
| Refused channel type write | frame status 3 | `ERR_DEV_NOT_READY` |
| Second status value | frame status 2 | `ERR_DEV_NOT_READY` |

Every refused case first records, in `exposure.tsv`, the reply frame that the fixture sent
for the write. A case whose refusal did not reach the client, and a run in which the fixture
records an unsupported request, is Incomplete. A run keeps `checks.tsv`, `client.txt`,
`commands.txt`, `exposure.tsv`, `library.txt` (resolved library path and SHA-256), and
`result.txt` in the workspace.

`refused-write-mutations.json` lists four mutations of the patched `AiETc32.cpp` with the
expected failing checks: the refusal not reported, and an accepted write reported as
refused, each for the thermocouple type write and for the channel type write. Build the
scratch copies with `build-mutants.py` of the test-framework skill on a built source tree
and rebuild each copy. Install each copy into a prefix of its own with
`make -C <copy> install-exec prefix=<prefix>` and
`make -C <copy>/src install-includeHEADERS prefix=<prefix>`, and run the test with that
prefix. A mutation counts only when the failing checks match the table and the source hash
read by the build equals `mutated_sha256`. The series runs when the test, the client or the
fixture changes.

Not covered: the type table write at connect, the other configuration writes, the E-TC,
and real hardware.

## Calibration Table Test

`test_cal_table.pl` checks the calibration table selection of an E-TC against an installed
patched library. The library and the client calls are real; only the external E-TC endpoint
is simulated, by `fixtures/ETC.pm` (a copy of the measComp fixture, which inherits
`fixtures/TC32.pm`; the origin commit and SHA-256 are in `fixtures/ETC.pm.source`). The
fixture keeps the measurement configuration byte that the library writes: bit 0 disables the
open thermocouple detection and bit 1 selects the field table. Run the test when
`src/net/ai/AiETc.cpp` of the patch, the fixture, the client or the test changes. It needs a
network namespace and is not part of the continuous-integration workflows.

```bash
perl tests/test_cal_table.pl --prefix /opt/uldaq --workspace /tmp/uldaq-cal-table-check
```

The prefix, the namespace, the requirements and the exit status are those of the timeout
test; the client is `cal_table_client.cpp`.

| Claim | Starting byte | Required result |
| --- | --- | --- |
| Field table write | `00` | `AI_CFG_CAL_TABLE_TYPE` returns `ERR_NO_ERROR` and `AI_CTT_FIELD` is read back |
| Factory table write | `03`, placed in the fixture | `ERR_NO_ERROR` and `AI_CTT_FACTORY` is read back |
| Open detection mode kept | same write | `AI_CFG_OTD_MODE` reads `OTD_DISABLED` after the write, as before it |
| Byte in the device | same write | The fixture holds `01` |

The byte `03` is placed in the fixture and both settings are read back before the factory
table write; a run in which they do not read as set, and a run in which the fixture records
an unsupported request, is Incomplete. A run keeps `checks.tsv`, `client.txt`,
`commands.txt`, `library.txt` (resolved library path and SHA-256), and `result.txt` in the
workspace.

`cal-table-mutations.json` lists two mutations of the patched `AiETc.cpp` with the expected
failing checks: the field table write that clears the field bit, and the factory table write
that clears both bits. The three checks of the factory table write fail on ULDAQ 1.2.2
without this change. Build, install and count the mutations as described for the refused
write test; the series runs when the test, the client or the fixture changes.

Not covered: the TC-32 calibration table function, and real hardware.

## Transport Verification Boundary

The build suite does not establish TC32 recovery. That check uses the existing
measComp `tests/build_reconnect.py`, `tests/test_reconnect.py`, TC32 endpoint
fixture, and temperature record template with real EPICS Base 7.0.10 and asyn.
Build the consumer against the installed ULDAQ headers and shared library,
record its input hashes and loaded-library identity, and run original and
corrected libraries separately in isolated network namespaces. The original
library must reproduce EOF last-value loss; the corrected library must pass
all transport, policy, and normal-exit checks. Only the external device endpoint
is simulated. This does not establish hardware or endurance acceptance.
