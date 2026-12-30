# ULDAQ 1.2.2 Build And Installation

Release line: master
Milestone index: 988b152
Canonical path: `docs/milestone-988b152.md`
Canonical branch or ref: master
Git upstream: origin/master
Remote tracker: jeonghanlee/uldaq-env issues #1 to #8; no GitHub milestone

Next session entry point: `docs/milestone-988b152.md`: every row is complete and M8 is published as tag 1.2.2-4; no work is open. New work is added to this document as a row and its detail.

## Scope

Obtain ULDAQ 1.2.2, maintain the TCP receive correction in this repository, and distribute a verified source revision through the existing build and installation workflow. Preserve ordinary-user ownership when the installation prefix is writable and use elevated installation privileges only when required. Make the network timeouts configurable (M5) and bound the wait after a failed command (M7). Report to the caller a thermocouple type table write that a TC-32 refuses (M3) and correct the calibration table selection of the E-TC (M8); the writes whose refusal stays unreported are recorded in M4, which is retired.

Out of scope: EPICS-env vendor integration, measComp reconnect implementation, production IOC deployment, and hardware acceptance. The downstream recovery work is tracked in jeonghanlee/EPICS-env#120.

## Milestone

### Work

| ID | Work unit | Type | Status | Ready | Deps | Done when / Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| M1 | Distribute ULDAQ 1.2.2 with the TCP receive fix | Milestone | Complete | No | D1, G1 | Published in 0320f5e; required CI and fresh-checkout distribution verification passed; issue #2 body synchronized and closed on 2026-11-04; [detail](#m1---distribute-uldaq-122-with-the-tcp-receive-fix) |
| M2 | Respect installation prefix permissions | Milestone | Complete | No | D2, G1 | Published fix and required CI satisfy acceptance; issue #1 body synchronized and closed on 2026-11-04; [detail](#m2---respect-installation-prefix-permissions) |
| G1 | Authorize repository publication | External gate | Complete | No | | Commit and push authorized and completed on 2026-11-04; [detail](#g1---authorize-repository-publication) |
| M3 | Report a refused TC-32 type write | Milestone | Complete | No | D3, D4 | Published in d359f98 and tagged 1.2.2-3; the refused-write test, its mutations, the Linux CI and the check on a real TC-32 passed; issue #7 body synchronized and closed on 2026-12-28; [detail](#m3---report-a-refused-tc-32-type-write) |
| M5 | Make the network connection and command timeouts configurable | Milestone | Complete | No | M1 | Published in 0d9b592; the timeout checks, their mutations and the Linux CI passed; issue #3 closed on 2026-11-26; [detail](#m5---make-the-network-connection-and-command-timeouts-configurable) |
| M6 | Add TC32 and E-TC alarm configuration writes | Milestone | Complete | No | D5 | Retired on 2026-11-26 without a change, because no alarm configuration write command is known; issue #4 closed as not planned; [detail](#m6---add-tc32-and-e-tc-alarm-configuration-writes) |
| M7 | Bound the wait after a failed command | Milestone | Complete | No | M5 | Published in 5bf26d9 and tagged 1.2.2-2; the timeout checks, their mutations, the Linux CI and the check on a real E-TC passed; issue #5 closed on 2026-11-27; [detail](#m7---bound-the-wait-after-a-failed-command) |
| M8 | E-TC factory calibration table write clears the wrong bit | Milestone | Complete | No | D6 | Published in df3beb4 and tagged 1.2.2-4; the calibration table test, its mutations, the Linux CI and the check on a real E-TC passed; issue #6 body synchronized and closed on 2026-12-29; [detail](#m8---e-tc-factory-calibration-table-write-clears-the-wrong-bit) |

### Decisions

| ID | Decision | Decision Date |
| --- | --- | --- |
| D1 | Obtain ULDAQ 1.2.2, apply and maintain the TCP receive fix in uldaq-env, and distribute the corrected library. | 2026-11-03 |
| D2 | Resolve issues #1 and #2 through plan updates, implementation, and actual verification; keep GitHub milestone assignment empty. | 2026-11-04 |
| D3 | Report a refused TC-32 type table write at the two configuration setters of the TC-32 only, as `ERR_DEV_NOT_READY` for any non-zero frame status, carried in the one existing patch file under its name; take the fixture fault from its original in measComp. | 2026-12-28 |
| D4 | Tag the published change only after the check on a real TC-32 has passed; the lab installation for that check uses the commit. | 2026-12-28 |
| D5 | Retire the alarm configuration write of the TC32 and the E-TC until the vendor's protocol documentation or the vendor confirms the write command and its payload. | 2026-11-26 |
| D6 | Assign the E-TC calibration table correction to the milestone and implement it: one changed line carried in the existing patch file, a new test and client beside the existing ones, and the E-TC fixture copied from measComp as it is. | 2026-12-29 |
| D7 | Retire the frame status check of the other TC-32 and E-TC writes until a unit is seen to refuse one of them. | 2026-12-30 |

### Assignment History

| Work Identity | From Canonical | To Canonical | Target Commit | Authority Moved At |
| --- | --- | --- | --- | --- |
| 988b152 / M8 | master, `docs/milestone-988b152.md`, Backlog | master, `docs/milestone-988b152.md`, Milestone | this synchronization commit | this synchronization commit |

### Milestone Details

#### M1 - Distribute ULDAQ 1.2.2 with the TCP receive fix

Origin: 988b152 / M1
Identity History: none
GitHub Issue: #2, https://github.com/jeonghanlee/uldaq-env/issues/2
Status: Complete

##### Summary

`configure/RELEASE` selects ULDAQ 1.2.2, mccdaq/uldaq@f87594f7db478adb736a7868859133c45b6ec6b7. The unpatched source allows `NetDaqDevice::receiveFrame()` to return success after EOF or an incomplete TCP response header. A caller can accept an invalid sample before a later operation detects the disconnected device.

The correction returns `ERR_DEV_NOT_CONNECTED` for EOF and `ERR_DEAD_DEV` for an incomplete header, preserving the existing socket-error and complete-frame handling. The patch is required in addition to the measComp reconnection change tracked in jeonghanlee/EPICS-env#120.

`configure/RULES_FUNC` selects `patch/$(SRC_VERSION)-tcp-receive.p0.patch` with source-root-relative paths and `-p0`. Configuration applies the required patch; direct build and installation verify its presence. `all` and `github` execute their preparation, build, and installation steps in order under parallel Make.

##### Scope

- Update `SRC_TAG` and `SRC_VERSION` in `configure/RELEASE` to select ULDAQ 1.2.2.
- Carry the TCP receive patch in `patch/`, with its upstream basis and applicability documented.
- Make patch selection and apply/revert behavior explicit; a missing or incompatible required patch must fail before configuration and build continue.
- Ensure the direct `build` path and the `all` and `github` targets cannot compile unpatched source. Document and exercise these entry points and the complete source acquisition, patch, configuration, build, and installation sequence in the existing Linux CI jobs.
- Verify the installed library's identity and transport behavior with real consumer code.
- Publish a reproducible uldaq-env source revision and provide its immutable reference to the EPICS-env integration work.

Out of scope: changes to `tools/prep-vendors.bash` in EPICS-env, measComp reconnect code, new binary package formats, production deployment, and claims about hardware power cycling, sustained network loss, EXP-32, USB, or Windows. Additional platform claims require their own observed checks.

##### Completion Criteria

- A fresh source initialization obtains the intended ULDAQ 1.2.2 source; tag, commit, and configured version agree.
- The required patch is selected and applied before build; revert restores the original source exactly, and reapply reproduces the corrected source. Missing or incompatible patch input fails visibly.
- After the required initialization and configuration, `make build` followed by `make install`, `make all`, and `make github` produce the corrected installation. When entered with unpatched source, each build path must apply the required patch before compilation or fail before compilation; missing or incompatible required patch input must not reach build or installation.
- The documented build and installation sequence succeeds on the existing Debian 12, Rocky Linux 8, and Rocky Linux 9 CI targets, installing headers and the corrected shared library.
- An installed-library consumer runs the real TC32 transport regression with the reconnect-capable measComp driver and real EPICS/asyn/ULDAQ code. The unpatched library reproduces the EOF last-value failure; the patched library passes all required recovery and policy checks with normal IOC exit.
- Source identity and the library actually loaded at runtime are recorded using source references, configuration, library paths, and hashes. The API version string alone is not accepted as identity evidence.
- An immutable published uldaq-env revision contains the source selection, patch, build instructions, and verification evidence; a fresh checkout reproduces the corrected installation for downstream use.

##### Dependencies And Decisions

- D1 defines the assigned scope.
- G1 completed on 2026-11-04 after commit and push authorization; resumed as In progress. The implementation is published in 0320f5edecfaa16cf6ef75aaee122487f68aca12.
- EPICS-env consumes the published uldaq-env revision after this work. Its vendor integration and real-device acceptance are tracked in jeonghanlee/EPICS-env#120 and do not establish completion of this repository's checks.
- The functional regression requires the existing reconnect-capable measComp test fixture and real EPICS/asyn libraries. Record the exact fixture inputs and library identities with each run; simulate only the external TC32 UDP/TCP endpoint.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-11-04, reviewed issue #2 scope accepted for implementation.
Implementation Authorization: 2026-11-04, implement and verify both open issues.
Superseded Plan Artifacts: none

1. Select ULDAQ 1.2.2 in `configure/RELEASE` and verify the upstream source identity.
2. Add the TCP receive patch and align its filename, path format, selection rule, and strip level with the patch targets; reject missing or incompatible required input.
3. Verify apply, revert, reapply, and error handling on isolated copies of the actual upstream source.
4. Update the build and patch rules under `configure/` so direct `build`, `all`, and `github` enforce the required patch before compilation. Document the complete build/install sequence and exercise all three entry points in the existing Linux CI jobs while preserving the existing configuration targets.
5. Build and install into an isolated prefix, verify the library actually loaded by the consumer IOC, and run the real transport regression with both original and patched libraries.
6. After implementation and verification, prepare publication under the repository's Git workflow; record the published immutable reference and verify a fresh checkout before downstream consumption.

##### Test Plan

For T3, use isolated checkouts and installation prefixes. Exercise the documented `init`/configuration/`build`/`install` sequence and `init` followed by `all` with both unpatched and correctly patched source trees. Run each `github` case from a fresh checkout without an existing source directory so its own `init` supplies the source. Do not manually apply the patch before an unpatched-source check: the entry point must apply it before compilation or stop before compilation. For all three paths, also check missing or incompatible required patch input and a successful corrected installation. Do not replace the real Make targets or their configure, build, or install commands with substitutes.

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Source identity | Run the repository's real `make init`; inspect the upstream checkout and `configure/RELEASE`. | Fresh source directory | ULDAQ 1.2.2 resolves to the intended upstream commit; configured version agrees. |
| T2 | Patch lifecycle | Run real `make patch.apply`, `make patch.revert`, and reapply on upstream source; compare bytes and exercise missing/incompatible patch input. | Isolated actual upstream source trees | Exact correction, exact restoration, reproducible reapply, and nonzero failure for invalid required input. |
| T3 | Build entry points and installation | Execute the real direct `build`/`install`, `all`, and `github` paths with their required setup and the source/patch cases defined above; inspect installed headers and library. | Isolated CI jobs: Debian 12; Rocky Linux 8; Rocky Linux 9 | Each supported path installs the corrected library; no path compiles unpatched source, and invalid required patch input prevents build and installation. |
| T4 | Transport regression | Run the real consumer IOC, measComp driver, asyn, and installed ULDAQ against the existing TC32 network fixture; compare original and patched libraries and inspect loaded-library identity. | Isolated Linux network namespace; EPICS Base 7.0.10; recorded asyn and fixture revisions | Original library reproduces EOF last-value loss; patched library passes offline startup, EOF, short header, timeout, value retention, reconnection, settings restoration, port policy, and normal exit checks. |
| T5 | Distribution | Fetch the published immutable uldaq-env revision in a fresh checkout and execute its documented patch/build/install sequence. | Clean checkout and isolated install prefix | Published source reproduces the verified corrected installation; downstream has an immutable source reference. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-11-04 | Debian 12, Rocky 8.10, Rocky 9 local containers; Debian 13 host | Passed | Real `make init` resolved the expected upstream commit; [input identity](verification-uldaq-1.2.2.md#tested-input-identity). |
| T2 | 2026-11-04 | Isolated upstream source on all three local container platforms | Passed | Exact correction, repeated apply, byte-exact revert/reapply, and missing/empty/incompatible patch refusal; [results](verification-uldaq-1.2.2.md#local-container-results). |
| T3 | 2026-11-04 | Debian 12, Rocky 8.10, Rocky 9 local containers and GitHub Actions | Passed | 143 local build checks per platform; published revision 0320f5e passed all three remote build/install jobs; [published results](verification-uldaq-1.2.2.md#published-revision-and-github-actions). |
| T4 | 2026-11-04 18:10 UTC | Debian 13; real EPICS Base 7.0.10, asyn 4.45.0 and measComp; isolated TC32 network fixture | Passed | Original installed library reproduced EOF value loss; corrected installed library passed 29/29 with normal IOC exit; [library and fixture identities](verification-uldaq-1.2.2.md#transport-results). |
| T5 | 2026-11-04 21:46 UTC | Published revision 0320f5e; Debian 12 GitHub Actions | Passed | Fresh checkout fetched the exact published revision; all 17 build/test input hashes matched; direct, all, and github installations passed with recorded header/library hashes; [published checkout reproduction](verification-uldaq-1.2.2.md#published-checkout-reproduction). |

The installed-library comparison above was executed for this implementation. It is separate from the earlier candidate results in jeonghanlee/EPICS-env#120 and does not establish publication, hardware acceptance, or downstream integration.

##### Closure Evidence

- Local verification is recorded in [ULDAQ 1.2.2 Verification](verification-uldaq-1.2.2.md).
- 2026-11-04: implementation and maintainer-documentation review found no open corrective findings.
- Published implementation: 0320f5edecfaa16cf6ef75aaee122487f68aca12. Debian 12, Rocky 8.10, and Rocky 9 GitHub Actions passed; [run links](verification-uldaq-1.2.2.md#published-revision-and-github-actions).
- 2026-11-04: M1 / T5 passed using the existing Debian 12 CI execution. Its checkout log and verification artifact establish the published revision, exact build inputs, successful real build/install commands, and installed-library identity; [evidence](verification-uldaq-1.2.2.md#published-checkout-reproduction).
- 2026-11-04 21:57 UTC: issue #2 body synchronized with all eight acceptance items checked; [closure comment](https://github.com/jeonghanlee/uldaq-env/issues/2#issuecomment-6643143158) published. Remote state verified as closed with reason completed at 2026-11-04T21:57:24Z. All required verification and the linked-issue closure condition are satisfied.

##### GitHub Projection

Title: Distribute ULDAQ 1.2.2 with the TCP receive fix
Labels: bug
GitHub Milestone: none
Observed State: closed
Observed Labels: bug
Observed Milestone: none
Last Compared: 2026-11-04 21:57 UTC; remote updated at 2026-11-04T21:57:24Z. State is closed with reason completed, label is bug, assignee is jeonghanlee, and milestone is none. Remote body and closure comment match the prepared content. Recheck with `gh issue view 2 --repo jeonghanlee/uldaq-env`.

#### M2 - Respect installation prefix permissions

Origin: 988b152 / M2
Identity History: none
GitHub Issue: #1, https://github.com/jeonghanlee/uldaq-env/issues/1
Status: Complete

##### Summary

The former literal `sudo` invocation in `github` created root-owned paths even under a writable installation prefix. `github` now uses the existing `SUDO` selection, based on the nearest existing installation ancestor. Source acquisition, patching, configuration, and compilation retain the invoking user's ownership; only a protected installation requires elevation.

##### Scope

- Use the existing `SUDO` selection for the installation step of `github`.
- Determine writability from the nearest existing ancestor when the installation prefix or its parents do not exist.
- Keep source acquisition, patching, configuration, and compilation under the invoking user's account.
- Verify writable and protected installation prefixes through the real `github` target on the supported Linux CI platforms.

Out of scope: ownership repair of earlier installations, host sudo policy changes, and additional platform support claims.

##### Completion Criteria

- An ordinary user can install into an existing or nested new writable prefix without elevated privileges; all installed files and directories belong to that user.
- A protected prefix still uses the available `sudo` command for installation and receives the installed headers and shared library.
- The existing Debian 12, Rocky Linux 8, and Rocky Linux 9 CI environments pass the real build and installation checks.
- The fix and verification evidence are published in this repository before issue closure.

##### Dependencies And Decisions

- D2 assigns this work. M1 and M2 share the build entry points but neither is a separate external gate for the other.
- G1 completed on 2026-11-04 after commit and push authorization; resumed as In progress. The implementation is published in 0320f5edecfaa16cf6ef75aaee122487f68aca12.
- Test-only sudo policy and protected prefixes exist inside disposable containers, not on the host.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-11-04, issue #1 scope accepted for implementation.
Implementation Authorization: 2026-11-04, implement and verify both open issues.
Superseded Plan Artifacts: none

1. Replace literal `sudo` in `configure/RULES_SRC` with the existing privilege selection, retaining ordered source, configuration, build, and installation steps.
2. Update `configure/CONFIG_SRC` to inspect the nearest existing installation ancestor, including missing nested directories.
3. Exercise real unprivileged and privileged installations in isolated Linux containers; retain command output, native exit status, source identity, artifact hashes, and file ownership.
4. Record results and prepare the fix for publication before closing the linked issue.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Writable installation | Run real `make github` as an ordinary user into a new nested prefix and repeat installation into the existing prefix; inspect ownership recursively. | Disposable Debian 12, Rocky Linux 8, and Rocky Linux 9 containers | Installation succeeds without root-owned paths under the prefix. |
| T2 | Protected installation | Run real `make github` as an ordinary user into a protected prefix using container-local passwordless sudo; inspect headers and shared library. | Same Linux containers, protected `/opt` prefix | Only installation is elevated and the expected artifacts exist with root ownership. |
| T3 | Root CI compatibility | Run real direct, `all`, and `github` entry points as root, sharing M1 / T3 evidence. | Existing Linux CI container images | Patched builds and installations succeed. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-11-04 | Debian 12, Rocky 8.10, Rocky 9 local containers and GitHub Actions | Passed | 15 local checks per platform; the real ordinary-user installation step also passed in each published CI job; [local results](verification-uldaq-1.2.2.md#local-container-results) and [CI results](verification-uldaq-1.2.2.md#published-revision-and-github-actions). |
| T2 | 2026-11-04 | Same platforms; protected `/opt` prefix | Passed | 11 local checks per platform; the protected-prefix installation step also passed in each published CI job; [CI results](verification-uldaq-1.2.2.md#published-revision-and-github-actions). |
| T3 | 2026-11-04 | Same three Linux CI images, executed locally and on GitHub Actions | Passed | 143 local build checks per platform; published revision 0320f5e passed all three remote build/install jobs. The literal-sudo mutation failed the real ownership assertion; [regression controls](verification-uldaq-1.2.2.md#regression-controls). |

##### Closure Evidence

- Local verification is recorded in [ULDAQ 1.2.2 Verification](verification-uldaq-1.2.2.md).
- 2026-11-04: implementation and maintainer-documentation review found no open corrective findings.
- Published implementation: 0320f5edecfaa16cf6ef75aaee122487f68aca12. All required build and installation steps passed on Debian 12, Rocky 8.10, and Rocky 9 GitHub Actions; [run links](verification-uldaq-1.2.2.md#published-revision-and-github-actions).
- 2026-11-04 21:24 UTC: issue #1 body synchronized with all five acceptance items checked; [closure comment](https://github.com/jeonghanlee/uldaq-env/issues/1#issuecomment-6642478546) published. Remote state verified as closed with reason completed at 2026-11-04T21:24:31Z.

##### GitHub Projection

Title: github target hard-codes sudo
Labels: bug
GitHub Milestone: none
Observed State: closed
Observed Labels: bug
Observed Milestone: none
Last Compared: 2026-11-04 21:24 UTC; remote updated at 2026-11-04T21:24:31Z. State is closed with reason completed, label is bug, assignee is jeonghanlee, and milestone is none. Remote body and closure comment match the prepared content. Recheck with `gh issue view 1 --repo jeonghanlee/uldaq-env`.

#### G1 - Authorize repository publication

Origin: 988b152 / G1
GitHub Issue: none
Status: Complete

##### Summary

The repository owner supplied separate commit and push authority on 2026-11-04. Publication of the reviewed implementation and the subsequent CI expansion completed under that authority.

##### Completion Criteria

- Commit authority and push authority for the reviewed changes are recorded.

##### Verification Results

| Observed At | Result | Evidence |
| --- | --- | --- |
| 2026-11-04 | Complete | Separate commit and push authority recorded; 0320f5edecfaa16cf6ef75aaee122487f68aca12 and c54a7e7d453ebe795ef2e7aadd7e56e69146eeb3 are published on origin/master. |

##### Closure Evidence

- 2026-11-04: both authorized publications completed. The remote master reference was verified as c54a7e7d453ebe795ef2e7aadd7e56e69146eeb3 after the CI expansion push.

#### M3 - Report a refused TC-32 type write

Origin: 988b152 / M3
Identity History: none
GitHub Issue: #7, https://github.com/jeonghanlee/uldaq-env/issues/7
Status: Complete

##### Summary

A network TC-32 answers a thermocouple type table write (`CMD_TIN_CONFIG_W`) that it does not store with a complete reply whose frame status is not 0. ULDAQ 1.2.2 ignores the frame status of that reply, so `ulAISetConfig()` returned `ERR_NO_ERROR` and the channel kept its old type. A real unit refused 10 to 16 of 32 writes that a plain client sent a few milliseconds apart, with frame status 3, and accepted the same writes sent 0.2 s apart.

The carried patch examines the frame status of that write in `AiETc32::setCfg_ChanTcType()` and `AiETc32::setCfg_ChanType()` and throws `ERR_DEV_NOT_READY` (86) for any non-zero value. The change is in the one patch file `patch/1.2.2-net-timeout.p0.patch`, regenerated from the source at tag `v1.2.2`.

##### Scope

- Report a non-zero frame status of the type table write for `AI_CFG_CHAN_TC_TYPE` and `AI_CFG_CHAN_TYPE` of the TC-32 as `ERR_DEV_NOT_READY`.
- Keep one patch file that carries this change and the existing changes.
- Take the frame-status fault of the TC32 fixture from its original in jeonghanlee/measComp and copy the file again.
- Check the change against the real patched library with only the device endpoint simulated, and document it.

Out of scope: the type table write at connect (`AiETc32::enableAllChannels()`), the other configuration, digital and alarm writes of the TC-32, every write of the E-TC, the E-1608 and the E-DIO24, and what a client does after a refusal. The remaining writes of the TC-32 and the E-TC are recorded as M4.

##### Completion Criteria

- `ulAISetConfig()` with `AI_CFG_CHAN_TC_TYPE` and with `AI_CFG_CHAN_TYPE` returns `ERR_DEV_NOT_READY` when the TC-32 answers the write with a non-zero frame status, and `ERR_NO_ERROR` with the new value read back when the status is 0.
- The check fails on the library without the change, and each of its assertions fails for a mutation of the changed code.
- `patch/` holds one patch file, the patch cycle restores the source of tag `v1.2.2`, and the existing build and timeout checks pass.
- `README.md`, `patch/README.md`, `tests/README.md` and the comments of `uldaq.h` describe the behavior.
- A real TC-32 returns `ERR_DEV_NOT_READY` for the writes that it refuses.

##### Dependencies And Decisions

- D3 defines the scope, the error code and the patch form.
- D4 places the tag after the check on a real TC-32.
- The fixture `tests/fixtures/TC32.pm` is a copy of `tests/TC32.pm` of jeonghanlee/measComp, branch site, at jeonghanlee/measComp@ce962fdf41551aed9543a50d63d04445e5860087; `tests/fixtures/TC32.pm.source` records the commit and the SHA-256.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-28, scope, error code, patch form, fixture route and test size accepted for implementation.
Implementation Authorization: 2026-12-28, implement, verify and publish the change.
Superseded Plan Artifacts: none

1. Copy the fixture with the frame-status fault from jeonghanlee/measComp and record its origin.
2. Write the refused-write test and its client, and see the refused cases fail on the library without the change.
3. Change `AiETc32.cpp` and the comments of `uldaq.h`, and regenerate the one patch file from the source at tag `v1.2.2`.
4. Run the patch cycle, the new test, its mutations, the timeout test and the build test.
5. Document the behavior and the test, publish the change, and tag it after the check on a real TC-32.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Reproduction | Run `tests/test_refused_write.pl` against a library built from the source with the patch of 5bf26d9. | Debian 13; network namespace; simulated TC32 endpoint | The three refused writes return 0 and their checks fail; the three accepted-write checks pass. |
| T2 | Refused write | Run `tests/test_refused_write.pl` against a library built from the source with the patch of d359f98. | Same | All six checks pass, and each refused case records the reply frame that the fixture sent. |
| T3 | Mutation | Build the four rows of `tests/refused-write-mutations.json`, rebuild each copy, and run T2 against its library. | Same | Each row fails exactly its predicted checks, and the mutated source hash equals the recorded one. |
| T4 | Existing checks | Run `tests/test_timeout.pl` against the library of T2, and `tests/test_build.bash` in build mode. | Debian 13 | 22 timeout checks and 210 build checks pass, the patch cycle included. |
| T5 | Linux CI | The Linux workflows of the published commit. | Debian 12 and 13, Ubuntu 24.04 and 26.04, Rocky Linux 8, 9 and 10 on GitHub Actions | Every workflow ends with success. |
| T6 | Real device | A plain ULDAQ client writes the type of 32 channels back to back to a real TC-32. | Real TC-32; library built from d359f98 with the repository's `init`, `conf`, `build` and `install` targets | Every write that the unit refuses returns `ERR_DEV_NOT_READY`. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-28T09:47Z (2026-12-28 01:47 PST) | Debian 13; library SHA-256 63087c8f0d46dd58ab0017a9e9fb35696f34c1a5c057ddac668d647d3e2aa95d | Passed | The refused writes with frame status 3, 3 and 2 returned 0 and their three checks failed; the three accepted-write checks passed. |
| T2 | 2026-12-28T09:49Z (2026-12-28 01:49 PST) | Debian 13; library SHA-256 061212be76ccbb6afc9e60c7b01400a019b117599552d056b28ee2b8d53b5ddc, configured by hand in a copy of the source, with run path `/.` in place of `$ORIGIN/.` | Passed | Six of six checks passed; the three refused writes returned 86, and the fixture's reply frames carried status 3, 3 and 2. |
| T3 | 2026-12-28T09:49Z (2026-12-28 01:49 PST) | Same build method as T2, one rebuilt copy per row | Passed | The rows failed 2, 1, 4 and 2 checks, each set equal to its prediction, and each mutated source hash equalled the recorded one. |
| T4 | 2026-12-28T09:57Z (2026-12-28 01:57 PST) | Debian 13 | Passed | 22 of 22 timeout checks against the library of T2; 210 of 210 build checks through the real make targets, with the patch file of d359f98. |
| T5 | 2026-12-28T20:39Z (2026-12-28 12:39 PST) | GitHub Actions, commit d359f9834489e358f98a1a8e810077bd2324aa19 | Passed | All seven workflows ended with success. Recheck with `gh run list --repo jeonghanlee/uldaq-env --commit d359f9834489e358f98a1a8e810077bd2324aa19`. |
| T6 | 2026-12-29 | Real TC-32; library built from d359f98 | Passed | Run outside this repository and reported to it. Of 210 type table writes that a plain ULDAQ client sent back to back, 59 were refused with frame status 3, and each of them returned `ERR_DEV_NOT_READY`. |

T1 to T4 were run for this implementation. The libraries of T1 to T3, which the timeout test of T4 also used, were built in copies of the source outside the repository's make targets; the build test of T4 and the library of T6 used the make targets. Only frame status 3 was seen on the real device, so other non-zero values are covered by T2 alone.

##### Closure Evidence

- Published implementation: d359f9834489e358f98a1a8e810077bd2324aa19 on origin/master, tagged 1.2.2-3 on 2026-12-29.
- 2026-12-28: one document review of the changed text found one corrective finding in `tests/README.md`; it was applied and the repeated review found none.
- 2026-12-28T20:40Z (2026-12-28 12:40 PST): issue #7 body synchronized with all four acceptance items checked; [closure comment](https://github.com/jeonghanlee/uldaq-env/issues/7#issuecomment-8163638951) published. Remote state verified as closed with reason completed.
- 2026-12-29: T6 passed on a real TC-32, which D4 required before the tag.

##### GitHub Projection

Title: Report a refused TC-32 type write
Labels: bug
GitHub Milestone: none
Observed State: closed
Observed Labels: bug
Observed Milestone: none
Last Compared: 2026-12-29T08:49Z (2026-12-29 00:49 PST); remote updated at 2026-12-28T20:40:13Z. State is closed with reason completed, label is bug, assignee is jeonghanlee, and milestone is none. Remote body and closure comment match the prepared content. Recheck with `gh issue view 7 --repo jeonghanlee/uldaq-env`.

#### M5 - Make the network connection and command timeouts configurable

Origin: 988b152 / M5
Identity History: none
GitHub Issue: #3, https://github.com/jeonghanlee/uldaq-env/issues/3
Status: Complete

##### Summary

The network connection and command timeouts of ULDAQ 1.2.2 are fixed at 3000 ms. A device that stops answering makes every command and every connection attempt wait the full time, and an application that polls several devices through one process cannot bound how long its calls block.

The carried patch adds the device configuration items `DEV_CFG_NET_CONNECT_TIMEOUT` and `DEV_CFG_NET_COMMAND_TIMEOUT`, in milliseconds with a default of 3000, set with `ulDevSetConfig()` and read with `ulDevGetConfig()`. The steps of `ulConnectDaqDevice()` that establish the connection share one deadline taken from a monotonic clock. The change replaced the patch file `1.2.2-tcp-receive.p0.patch` by `1.2.2-net-timeout.p0.patch`, which carries both corrections.

##### Scope

- Add the two configuration items for network devices, keep 3000 ms as the default, and reject a value that is not positive with `ERR_BAD_CONFIG_VAL`.
- Bound the connection steps by one deadline and apply the command timeout from the next command.
- Check the items against the real patched library with only the device endpoint simulated, and document them.

Out of scope: the broadcast discovery wait, USB device timeouts, TCP keepalive tuning, protocol changes, the wait after a failed command (M7), the alarm configuration writes (M6), a run of the timeout checks in the continuous-integration workflows, and protection of the device registry `DaqDeviceManager::mCreatedDevicesMap`.

##### Completion Criteria

- A configured connection timeout bounds the connection steps against a silent address, and a configured command timeout bounds a command to a device that stops answering, within the window of the kernel timer.
- The values can be set before `ulConnectDaqDevice()`, are read back, stay when the same handle is connected again, and stay 3000 ms without configuration; values that are not positive or do not fit are rejected.
- The existing patch, build and installation checks pass with the combined patch on the supported Linux targets.
- The patch inventory and the configuration items are documented.

##### Dependencies And Decisions

- M1 supplies the patch that this change extends.
- The measured effect that led to the change is recorded in jeonghanlee/measComp#11.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: no acceptance record is kept in this repository; the change was implemented and published in 0d9b5923ec106de63ea9ecf1ef60791ca01b0cc8 on 2026-11-26.
Implementation Authorization: no authorization record is kept in this repository; the published commit is the evidence.
Superseded Plan Artifacts: none

1. Add the configuration items and their storage to the device and network device classes.
2. Take one deadline for the connection steps and apply the command timeout per command.
3. Add the timeout test, its client, the TC32 fixture copy and the mutation table.
4. Rename the patch file, update the build rules and documents, and publish.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Timeout items | Run `tests/test_timeout.pl` against the installed patched library, and its mutations of `NetDaqDevice.cpp`. | Linux network namespace; simulated TC32 endpoint | Defaults, set and read, rejected values and the connection and command bounds pass; each mutation fails its predicted checks. |
| T2 | Build and installation | Run the build, ordinary-user and protected-prefix checks of `tests/test_build.bash` through the Linux workflows. | Debian 12 and 13, Ubuntu 24.04 and 26.04, Rocky Linux 8, 9 and 10 on GitHub Actions | Every workflow ends with success. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-11-26 | Linux network namespace; simulated TC32 endpoint | Passed | Taken from the body of issue #3 and not run again for this record: 21 checks passed in eight runs, and five mutations of `NetDaqDevice.cpp` each failed the predicted checks. A 700 ms connection timeout ended at 706 to 735 ms, and the default connection steps at 3133 to 3256 ms, in six runs. |
| T2 | 2026-11-26T08:39Z (2026-11-26 00:39 PST) | GitHub Actions, commit 0d9b5923ec106de63ea9ecf1ef60791ca01b0cc8 | Passed | All seven workflows ended with success; the body of issue #3 records 210 build checks, 21 ordinary-user checks and 14 protected-prefix checks. Recheck with `gh run list --repo jeonghanlee/uldaq-env --commit 0d9b5923ec106de63ea9ecf1ef60791ca01b0cc8`. |

##### Closure Evidence

- Published implementation: 0d9b5923ec106de63ea9ecf1ef60791ca01b0cc8 on origin/master.
- 2026-11-26T09:10Z (2026-11-26 01:10 PST): issue #3 closed as completed with all seven acceptance items checked; [closure comment](https://github.com/jeonghanlee/uldaq-env/issues/3#issuecomment-7187525535).
- This detail was written on 2026-12-29 from the issue, the commit and the workflow results; none of its checks was run again.

##### GitHub Projection

Title: Make the network connection and command timeouts configurable
Labels: enhancement
GitHub Milestone: none
Observed State: closed
Observed Labels: enhancement
Observed Milestone: none
Last Compared: 2026-12-29T09:31Z (2026-12-29 01:31 PST); remote updated at 2026-11-27T00:06:39Z. State is closed with reason completed, label is enhancement, assignee is jeonghanlee, and milestone is none. Recheck with `gh issue view 3 --repo jeonghanlee/uldaq-env`.

#### M6 - Add TC32 and E-TC alarm configuration writes

Origin: 988b152 / M6
Identity History: none
GitHub Issue: #4, https://github.com/jeonghanlee/uldaq-env/issues/4
Status: Complete

##### Summary

ULDAQ 1.2.2 reads the alarm configuration of the network TC32 and E-TC and clears the alarm status, but it has no function that writes the alarm configuration. No alarm configuration write command is known: the library implements none, the user's guide of the TC-32 names the alarm modes without command codes, and the vendor's protocol documentation is not held. No known consumer of this library depends on the write. The work was retired without a change.

##### Scope

- Add an alarm configuration write and a matching read for the TC32 and the E-TC, based on the command that the vendor's protocol documentation defines.

Out of scope: alarm features of other devices and the alarm status clearing that already exists.

##### Completion Criteria

- An application sets an alarm configuration on a network TC32 and on an E-TC and reads the same configuration back.
- The protection of alarm bits against digital output writes follows the written configuration.
- The patched library builds and its checks pass on the supported Linux targets, and the patch is documented.

##### Dependencies And Decisions

- D5 retires the work until the write command and its payload are confirmed.

##### Implementation Plan

Plan Status: draft
Plan Acceptance: none
Implementation Authorization: none
Superseded Plan Artifacts: none

1. Obtain the alarm configuration write command and its payload from the vendor's protocol documentation or the vendor.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Alarm configuration | Write an alarm configuration through the real patched library and read it back. | Network TC32 and E-TC, or their simulated endpoints | The configuration read back equals the one written. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | Not run | Network TC32 and E-TC, or their simulated endpoints | Waived | Retired by D5 on 2026-11-26; no change was made. |

##### Closure Evidence

- 2026-11-26: retired by D5. The waived check is T1; the three completion criteria were not met and no change was made.
- 2026-11-26T21:45Z (2026-11-26 13:45 PST): issue #4 closed as not planned; [closure comment](https://github.com/jeonghanlee/uldaq-env/issues/4#issuecomment-7204033300). The issue is reopened when the vendor's protocol documentation or the vendor confirms the write command and its payload.

##### GitHub Projection

Title: Add TC32 and E-TC alarm configuration writes
Labels: enhancement
GitHub Milestone: none
Observed State: closed
Observed Labels: enhancement
Observed Milestone: none
Last Compared: 2026-12-29T09:31Z (2026-12-29 01:31 PST); remote updated at 2026-11-26T21:45:49Z. State is closed with reason not planned, label is enhancement, assignee is jeonghanlee, and milestone is none. Recheck with `gh issue view 4 --repo jeonghanlee/uldaq-env`.

#### M7 - Bound the wait after a failed command

Origin: 988b152 / M7
Identity History: none
GitHub Issue: #5, https://github.com/jeonghanlee/uldaq-env/issues/5
Status: Complete

##### Summary

When the receive of a command fails, `NetDaqDevice::receiveFrame()` calls `isDevSocketConnected()`, which sends the connection code query and waits up to the connection timeout. A command to a device that no longer answers therefore waits for the command timeout and then for the whole connection timeout.

The carried patch skips that query for the TC32 and the E-TC through the virtual function `NetDaqDevice::queriesStateAfterFailedCommand()`, which `ETc32` and `ETc` override to return false. A failed command of these devices ends after the command timeout with `ERR_DEV_NOT_CONNECTED` and no longer returns `ERR_NET_TIMEOUT`. The other network devices keep the query.

##### Scope

- Skip the connection state query after a failed command for the TC32 and the E-TC.
- Check the wait against the real patched library with only the device endpoint simulated, and document the behavior and the devices it applies to.

Out of scope: the configurable timeouts (M5), the connection state query of the other network devices, protection of the device registry, USB devices, and the broadcast discovery wait.

##### Completion Criteria

- A command of the TC32 to a device that stops answering ends after the command timeout with `ERR_DEV_NOT_CONNECTED`, within the window of the timeout checks.
- The existing timeout and build checks pass on the supported Linux targets.
- The behavior and the devices it applies to are documented.
- An E-TC command ends the same way.

##### Dependencies And Decisions

- M5 supplies the configuration items that make the wait measurable.
- The measured effect that led to the change is recorded in jeonghanlee/measComp#11.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: no acceptance record is kept in this repository; the change was implemented and published in 5bf26d9a87095b2beb8ac6d981fe9db24dcf2a13 on 2026-11-26.
Implementation Authorization: no authorization record is kept in this repository; the published commit is the evidence.
Superseded Plan Artifacts: none

1. Add the virtual function to `NetDaqDevice` and override it in `ETc32` and `ETc`.
2. Extend the timeout test and its mutation table, regenerate the patch, and update the documents.
3. Publish, and tag the result.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Failed command | Run `tests/test_timeout.pl` against the installed patched library, and the mutations of `tests/timeout-mutations.json`. | Linux network namespace; simulated TC32 endpoint | A silent command ends after the command timeout alone with `ERR_DEV_NOT_CONNECTED`; each mutation fails its predicted checks. |
| T2 | Build and installation | Run the build, ordinary-user and protected-prefix checks of `tests/test_build.bash` through the Linux workflows. | Debian 12 and 13, Ubuntu 24.04 and 26.04, Rocky Linux 8, 9 and 10 on GitHub Actions | Every workflow ends with success. |
| T3 | Real E-TC | Read one channel of a real E-TC in a loop and switch its power off. | Real E-TC; library built from 5bf26d9 | The first failed call returns `ERR_DEV_NOT_CONNECTED` after the command timeout alone. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-11-26 | Linux network namespace; simulated TC32 endpoint | Passed | Taken from the body of issue #5 and not run again for this record: 22 checks passed in six runs, and six mutations each failed the predicted checks. With a 400 ms command timeout and a 600 ms connection timeout the silent command ended at 426 to 431 ms; before the change it ended at 1033 to 1039 ms. |
| T2 | 2026-11-26T23:22Z (2026-11-26 15:22 PST) | GitHub Actions, commit 5bf26d9a87095b2beb8ac6d981fe9db24dcf2a13 | Passed | All seven workflows ended with success; the body of issue #5 records 210 build checks, 21 ordinary-user checks and 14 protected-prefix checks. Recheck with `gh run list --repo jeonghanlee/uldaq-env --commit 5bf26d9a87095b2beb8ac6d981fe9db24dcf2a13`. |
| T3 | 2026-12-07 | Real E-TC; library built from 5bf26d9 | Passed | Taken from the [comment of 2026-12-08](https://github.com/jeonghanlee/uldaq-env/issues/5#issuecomment-7512104150) on issue #5 and not run for this record: the first failed call returned `ERR_DEV_NOT_CONNECTED` after 3.16 s with the default 3000 ms command timeout, with no second wait. |

##### Closure Evidence

- Published implementation: 5bf26d9a87095b2beb8ac6d981fe9db24dcf2a13 on origin/master, tagged 1.2.2-2 on 2026-11-27.
- 2026-11-27T00:04Z (2026-11-26 16:04 PST): issue #5 closed as completed with all three acceptance items checked; [closure comment](https://github.com/jeonghanlee/uldaq-env/issues/5#issuecomment-7206152150).
- 2026-12-07: T3 passed on a real E-TC; the issue stayed closed.
- This detail was written on 2026-12-29 from the issue, the commit and the workflow results; none of its checks was run again.

##### GitHub Projection

Title: Bound the wait after a failed command
Labels: bug
GitHub Milestone: none
Observed State: closed
Observed Labels: bug
Observed Milestone: none
Last Compared: 2026-12-29T09:31Z (2026-12-29 01:31 PST); remote updated at 2026-12-08T09:16:53Z. State is closed with reason completed, label is bug, assignee is jeonghanlee, and milestone is none. Recheck with `gh issue view 5 --repo jeonghanlee/uldaq-env`.

#### M8 - E-TC factory calibration table write clears the wrong bit

Origin: 988b152 / M8
Identity History: none
GitHub Issue: #6, https://github.com/jeonghanlee/uldaq-env/issues/6
Status: Complete

##### Summary

`AiETc::setCfg_CalTableType()` in ULDAQ 1.2.2 does not select the factory calibration table of the E-TC. For `AI_CTT_FACTORY` it clears the `otd` bit of the measurement configuration in place of the `cal` bit, so the field table stays selected and the `otd` bit is cleared. `TMEASURE_CFG` has `otd` as bit 0 and `cal` as bit 1: from the byte `03` the library writes `02`, and the correct result is `01`. The TC-32 function `AiETc32::setCfg_CalTableType()` is separate and correct. The defect was found by reading the source; it has not been observed on a real E-TC.

The carried patch assigns `config.cal = 0` in the `else` branch of that function. The change is in the one patch file `patch/1.2.2-net-timeout.p0.patch`, regenerated from the source at tag `v1.2.2`.

##### Scope

- Carry a patch that assigns `config.cal = 0` in the `else` branch of `AiETc::setCfg_CalTableType()` in `src/net/ai/AiETc.cpp`.
- Copy the E-TC fixture `tests/ETC.pm` of jeonghanlee/measComp as it is and record its origin.
- Check the change against the real patched library with only the device endpoint simulated, and document it.

Out of scope: the TC-32 calibration table function and a reset of the `otd` bit.

##### Completion Criteria

- After `ulAISetConfig()` with `AI_CFG_CAL_TABLE_TYPE` and `AI_CTT_FACTORY` on an E-TC, `ulAIGetConfig()` returns `AI_CTT_FACTORY`, and the `otd` bit keeps the value it had before the call.
- A check against the real patched library with a simulated E-TC fails without the change and passes with it.
- The patch inventory documents the change, and the patch, build and installation checks pass on the supported Linux targets.

##### Dependencies And Decisions

- D6 assigns the work and defines its form.
- The fixture `tests/fixtures/ETC.pm` is a copy of `tests/ETC.pm` of jeonghanlee/measComp, branch site, at jeonghanlee/measComp@4f9b4111eb2916fa7ac45e7392acfebf2e6dd3ea; `tests/fixtures/ETC.pm.source` records the commit and the SHA-256. It inherits `tests/fixtures/TC32.pm`.
- The check "known ULDAQ defect" in `exercise_etc_calibration()` of `tests/test_reconnect.pl` in jeonghanlee/measComp required the defective byte `02` after the factory table write (read at jeonghanlee/measComp@767d0969c6fdad2fb224610b4801d5b2cfe71c83). jeonghanlee/measComp@7464cc8822dc0e5c24a1b91950e88caef10bad91 changed it to require `01`, so that revision needs a library built from df3beb4 or later, and an earlier revision fails that check with such a library.

##### Implementation Plan

Plan Status: accepted
Plan Acceptance: 2026-12-29, plan, test size and the place of the new test accepted for implementation.
Implementation Authorization: 2026-12-29, implement and verify the change.
Superseded Plan Artifacts: none

1. Copy the E-TC fixture from jeonghanlee/measComp and record its origin.
2. Write the calibration table test and its client, and see the factory table checks fail on the library without the change.
3. Change `AiETc.cpp` and regenerate the one patch file from the source at tag `v1.2.2`.
4. Run the patch cycle, the new test, its mutations, and the timeout, refused-write and build tests.
5. Document the behavior and the test, and publish the change.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Reproduction | Run `tests/test_cal_table.pl` against a library built from the source with the patch of d359f98 through the repository's `init`, `conf`, `build` and `install` targets. | Debian 13; network namespace; simulated E-TC endpoint | The field table check passes; the three checks of the factory table write fail, with byte `02` in the device. |
| T2 | Calibration table | Run `tests/test_cal_table.pl` against a library built the same way from the source with the changed patch. | Same | All four checks pass, with byte `01` in the device. |
| T3 | Mutation | Build the two rows of `tests/cal-table-mutations.json`, rebuild each copy, and run T2 against its library. | Same | Each row fails exactly its predicted checks, and the mutated source hash equals the recorded one. |
| T4 | Existing checks | Run `tests/test_timeout.pl` and `tests/test_refused_write.pl` against the library of T2, and `tests/test_build.bash` in build mode. | Debian 13 | 22 timeout checks, 6 refused-write checks and 210 build checks pass, the patch cycle included. |
| T5 | Linux CI | The Linux workflows of the published commit. | Debian 12 and 13, Ubuntu 24.04 and 26.04, Rocky Linux 8, 9 and 10 on GitHub Actions | Every workflow ends with success. |
| T6 | Real device | Select the field table and then the factory table on a real E-TC. | Real E-TC; library built from df3beb4 | The factory table write changes the measurement configuration byte from `03` to `01`. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | 2026-12-29T09:57Z (2026-12-29 01:57 PST) | Debian 13; library built through the repository targets, run path `$ORIGIN/.` | Passed | The field table check passed. The factory table write returned no error, the field table and the enabled open detection were read back, and the device held byte `02`; its three checks failed. |
| T2 | 2026-12-29T09:58Z (2026-12-29 01:58 PST) | Debian 13; library built through the repository targets, run path `$ORIGIN/.` | Passed | Four of four checks passed; after the factory table write the factory table and the disabled open detection were read back, and the device held byte `01`. |
| T3 | 2026-12-29T09:59Z (2026-12-29 01:59 PST) | Copies of the built source of T2, one rebuilt copy per row | Passed | The rows failed 1 and 2 checks, each set equal to its prediction, and each mutated source hash equalled the recorded one. |
| T4 | 2026-12-29T10:06Z (2026-12-29 02:06 PST) | Debian 13 | Passed | 22 of 22 timeout checks and 6 of 6 refused-write checks against the library of T2; 210 of 210 build checks through the real make targets with the changed patch file. |
| T5 | 2026-12-29T10:45Z (2026-12-29 02:45 PST) | GitHub Actions, commit df3beb4d1911bed5511ec6c8e51aef5323e45628 | Passed | All seven workflows ended with success. Recheck with `gh run list --repo jeonghanlee/uldaq-env --commit df3beb4d1911bed5511ec6c8e51aef5323e45628`. |
| T6 | 2026-12-29 | Real E-TC; library built from df3beb4 | Passed | Run on a real E-TC outside this repository and reported to it, with the library built from df3beb4. The field table and then the factory table were selected; the factory table write changed the measurement configuration byte from `03` to `01`. |

T1 to T4 were run for this implementation. The sources that the mutation tables of the timeout and refused-write tests change (`NetDaqDevice.cpp`, `ETc32.h`, `AiETc32.cpp`) are unchanged, so those series were not run again.

##### Closure Evidence

- Published implementation: df3beb4d1911bed5511ec6c8e51aef5323e45628. 2026-12-29T10:27Z (2026-12-29 02:27 PST): origin/master was fetched and stood at that commit. Tagged 1.2.2-4 on 2026-12-29.
- 2026-12-29: two document reviews of the changed text found no corrective finding.
- 2026-12-29T11:15Z (2026-12-29 03:15 PST): issue #6 body synchronized with all three acceptance items checked and its byte value corrected to `01`; [closure comment](https://github.com/jeonghanlee/uldaq-env/issues/6#issuecomment-8183638769) published. Remote state verified as closed with reason completed.
- 2026-12-29: T6 passed on a real E-TC.

##### GitHub Projection

Title: E-TC factory calibration table write clears the wrong bit
Labels: bug
GitHub Milestone: none
Observed State: closed
Observed Labels: bug
Observed Milestone: none
Last Compared: 2026-12-29T11:15Z (2026-12-29 03:15 PST); remote updated at 2026-12-29T11:15:32Z. State is closed with reason completed, label is bug, assignee is jeonghanlee, and milestone is none. Remote body and closure comment match the prepared content. Recheck with `gh issue view 6 --repo jeonghanlee/uldaq-env`.

## Backlog

### Work

| ID | Work unit | Type | Status | Ready | Deps | Done when / Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| M4 | Check frame status of other TC-32 and E-TC writes | Milestone | Complete | No | D7 | Retired on 2026-12-30 without a change, because no refusal of these writes has been observed; issue #8 closed as not planned; [detail](#m4---check-frame-status-of-other-tc-32-and-e-tc-writes) |

### Backlog Details

#### M4 - Check frame status of other TC-32 and E-TC writes

Origin: 988b152 / M4
Identity History: none
GitHub Issue: #8, https://github.com/jeonghanlee/uldaq-env/issues/8
Status: Complete

##### Summary

After M3 the library reports a refused type table write of the TC-32 for `AI_CFG_CHAN_TC_TYPE` and `AI_CFG_CHAN_TYPE` only. Every other write of the TC-32 and every write of the E-TC calls `NetDaqDevice::queryCmd()` without a status pointer, so a unit that refuses one of them leaves the caller with `ERR_NO_ERROR` and a setting that the unit does not hold. No refusal of these writes has been observed.

##### Scope

- TC-32 at connect: the type table write of `AiETc32::enableAllChannels()` and `CMD_MEASURE_MODE_W` of `AiETc32::setMeasureMode()`, both inside the `try` block of `AiETc32::initialize()`.
- TC-32 on request: `CMD_MEASURE_CONFIG_W` of `AiETc32::setCfg_OpenTcDetectionMode()`, `AiETc32::setCfg_CalTableType()` and `AiETc32::setCfg_RejectFreqType()`; `CMD_DOUT_W` of `DioETc32::dOut()` and `DioETc32::dBitOut()`; `CMD_ALARM_STATUS_W` of `DioETc32::dClearAlarm()`.
- E-TC: the same functions of `AiETc`, the type table write included, and `DioETc::dClearAlarm()`.

Out of scope: the E-1608 and the E-DIO24, for which no device or fixture is available, and what a client does after a refusal.

##### Completion Criteria

- For each write in scope it is recorded whether a non-zero frame status is reported to the caller or deliberately left unexamined, with the reason.
- A write that is reported returns `ERR_DEV_NOT_READY`, and a check against the real patched library with only the device endpoint simulated shows it.
- A refusal at connect does not skip the reading of the calibration dates.

##### Dependencies And Decisions

- D7 retires the work until a unit is seen to refuse one of these writes.
- M3 supplies the error code and the test method.

##### Implementation Plan

Plan Status: draft
Plan Acceptance: none
Implementation Authorization: none
Superseded Plan Artifacts: none

1. Decide for each write in scope whether its frame status is reported.

##### Test Plan

| Label | Layer | Method | Environment | Expected Result |
| --- | --- | --- | --- | --- |
| T1 | Refused write | Refuse each reported write with the frame-status fault of the fixture and run the real client call against the installed patched library. | Linux network namespace; simulated device endpoint | The call returns `ERR_DEV_NOT_READY`, and an accepted write returns `ERR_NO_ERROR`. |

##### Verification Results

| Label | Observed At | Environment | Result | Evidence |
| --- | --- | --- | --- | --- |
| T1 | Not run | Linux network namespace; simulated device endpoint | Waived | Retired by D7 on 2026-12-30; no change was made. |

##### Closure Evidence

- 2026-12-30 (2026-12-29 PST): retired by D7. The waived check is T1; the three completion criteria were not met and no change was made.
- 2026-12-30T01:12Z (2026-12-29 17:12 PST): issue #8 closed as not planned; [closure comment](https://github.com/jeonghanlee/uldaq-env/issues/8#issuecomment-8205775684). The issue is reopened when a unit is seen to refuse one of these writes.

##### GitHub Projection

Title: Check frame status of other TC-32/E-TC writes
Labels: enhancement
GitHub Milestone: none
Observed State: closed
Observed Labels: enhancement
Observed Milestone: none
Last Compared: 2026-12-30T01:12Z (2026-12-29 17:12 PST); remote updated at 2026-12-30T01:12:38Z. State is closed with reason not planned, label is enhancement, assignee is jeonghanlee, and milestone is none. Recheck with `gh issue view 8 --repo jeonghanlee/uldaq-env`.
