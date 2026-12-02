# comptests-st-client-runs
Run Ethereum consensus-layer state transition compliance tests with Lighthouse,
Nimbus, Prysm, and Teku.

```sh
make prepare
make test-lighthouse
make test-nimbus
make test-prysm
make test-teku
```

`make test` runs all four suites. If a suite fails, rerun its individual
target. Make reuses the extracted fixtures, the client checkout, and the
Nimbus test binary. Cargo, Bazel, and Gradle manage their own build caches.

Fixture preparation extracts `reftests_mock.tar` followed by
`comptests_st_max.tar` into `comptests_st`. Make reuses an existing fixture
directory. To extract a new set or use a prepared set elsewhere, pass
`FIXTURE_DIR=path/to/fixtures`. Use `MOCK_ARCHIVE` and `COMPTESTS_ARCHIVE` to
select different inputs for a new fixture directory.

`make clean` removes fixtures extracted by Make, fixture links pointing to
that directory, and the Nimbus XML report. Fixture cleanup applies to
directories marked during extraction. Pass the same directory overrides to
`make clean` that you used to run the suites.

Make clones missing client checkouts at the revisions in the Makefile. It
uses existing checkouts as-is. Set `LIGHTHOUSE_DIR`, `NIMBUS_DIR`, `PRYSM_DIR`,
or `TEKU_DIR` to point to a different checkout. Lighthouse and Nimbus require
a fixture symlink inside their checkout. If that path is already occupied
by a different fixture set, use a checkout with the desired link.

Use `make build-nimbus` to build the Nimbus binary separately, or
`make rebuild-nimbus` after changing Nimbus sources. Nimbus writes its XML
report to `Build/reftests.xml` inside its checkout.
