# Consensus-layer comptest failures

Results collected on 2 December 2026.

| Client | Outcome |
| --- | --- |
| Lighthouse | 97 Rust tests passed, 0 failed, and 8 BLS tests were filtered out in the rerun. |
| Nimbus | 12,900 cases passed, with 0 failures or skips. |
| Prysm | All 3 Bazel targets failed. The Gloas target reported 769 failing fixture subtests and 13 runfile lookup failures. |
| Teku | 11,670 cases passed and 748 failed. All failures were SSZ list-length exceptions. |

Runner totals use different units. A Lighthouse test function can cover
multiple fixtures, and a Prysm Bazel target can include multiple Go suites.

## Lighthouse

The compiled-suite rerun reported no failures. Its Gloas parent execution
payload, sanity blocks, and payload timeliness committee (PTC) window test
functions all passed. The original run saved a fixture-access trace. The
pass and failure totals come from the rerun.
[Rerun log](lighthouse/rerun.log) · [Original fixture-access trace](lighthouse/fixture-access.log)

## Nimbus

Nimbus runs its tests with Nim's `unittest2`, which writes JUnit-compatible
XML. The report recorded no failures. It includes passing results for all
768 Gloas parent execution payload cases, all 34 Gloas sanity block cases,
and all 24 Gloas PTC window cases.
[Nimbus XML report](nimbus/reftests.xml)

## Prysm

### Gloas fixture failures

| Test area | Failing cases | Reported error |
| --- | ---: | --- |
| `operations/parent_execution_payload` | 720 | SSZ decoding rejected oversized lists in `ParentExecutionRequests`. The rejected lists were withdrawals (384), consolidations (192), builder deposits (96), and builder exits (48). |
| `sanity/blocks` | 27 | Block SSZ decoding rejected oversized lists of proposer slashings, attester slashings, attestations, voluntary exits, BLS-to-execution changes, or payload attestations. |
| `epoch_processing/ptc_window` | 22 | In 21 cases, committee sampling hit an out-of-bounds validator index. In `case_0020`, the post-state differed from the expected state. |

The SSZ failures occurred while loading fixtures marked as expected-invalid
in the Nimbus report. All 22 failing PTC window fixtures supplied an expected
post-state. [Gloas test log](prysm/minimal/gloas/test.log) · [Nimbus XML report](nimbus/reftests.xml)

### Bazel runfile lookups

| Bazel target | Failed lookups | Fixture scope |
| --- | ---: | --- |
| `//testing/spectest/minimal:go_default_test` | 237 | Phase 0 through Fulu |
| `//testing/spectest/minimal/gloas:go_default_test` | 13 | Gloas suites including fork choice, finality, and SSZ static |
| `//testing/spectest/minimal/heze:go_default_test` | 1 | Heze SSZ static |

All 251 paths reported missing by Bazel exist as directories in the local
fixture tree and contain zero regular files. These suites failed while
looking up fixtures.
[Minimal test log](prysm/minimal/test.log) · [Gloas test log](prysm/minimal/gloas/test.log) · [Heze test log](prysm/minimal/heze/test.log)

## Teku

| Gloas test area | Failed / run | Reported error |
| --- | ---: | --- |
| `operations/parent_execution_payload` | 720 / 768 | `SszMaxLengthExceededException` while decoding lists capped at 2, 16, or 64 elements. |
| `sanity/blocks` | 28 / 34 | `SszMaxLengthExceededException` while decoding signed beacon blocks. |

The 720 parent execution payload failures match Prysm's failing case IDs
exactly. The sanity block failures include all 27 Prysm case IDs plus
`case_0021`, where Teku reported a list of length 1 with a maximum of 0.
Nimbus marked all of these cases as expected-invalid. Teku passed all
24 Gloas PTC window cases.
[Teku report archive](teku/referenceTest.zip) · [Nimbus XML report](nimbus/reftests.xml)
