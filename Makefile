.DEFAULT_GOAL := help
.DELETE_ON_ERROR:

FIXTURE_DIR ?= comptests_st
MOCK_ARCHIVE ?= reftests_mock.tar
COMPTESTS_ARCHIVE ?= comptests_st_max.tar

LIGHTHOUSE_DIR ?= lighthouse
NIMBUS_DIR ?= nimbus-eth2
PRYSM_DIR ?= prysm
TEKU_DIR ?= teku

LIGHTHOUSE_REV ?= 57c2abc13078bf949e4d19df6178a644b064c32c
NIMBUS_REV ?= f64d64dc24a66f875bb97bc76167c584ee1f0403
PRYSM_REV ?= ea2b12991ac058e3ec4f5055696af669e06356a5
TEKU_REV ?= bc927b57fa26602328701d953938f020088d2fac

CARGO ?= cargo
BAZEL ?= bazel

NIMBUS_BINARY := $(NIMBUS_DIR)/build/consensus_spec_tests_minimal
NIMBUS_REPORT := Build/reftests.xml
LIGHTHOUSE_FIXTURE_LINK := $(LIGHTHOUSE_DIR)/testing/ef_tests/consensus-spec-tests/tests
NIMBUS_FIXTURE_LINK := $(NIMBUS_DIR)/vendor/nim-eth2-scenarios/tests-v1.7.0-beta.4
FIXTURE_MARKER := .comptests-fixtures
LIGHTHOUSE_BLS_TESTS := bls_aggregate bls_sign bls_verify bls_batch_verify \
	bls_aggregate_verify bls_fast_aggregate_verify \
	bls_eth_aggregate_pubkeys bls_eth_fast_aggregate_verify

.PHONY: help prepare checkout build-nimbus rebuild-nimbus test clean \
	test-lighthouse test-nimbus test-prysm test-teku

help:
	@printf '%s\n' \
		'make prepare                     Prepare the shared fixtures' \
		'make checkout                    Set up all four client checkouts' \
		'make build-nimbus                Build the Nimbus test binary if missing' \
		'make rebuild-nimbus              Refresh the Nimbus test binary after source changes' \
		'make test-<client>                Run lighthouse, nimbus, prysm, or teku' \
		'make test                        Run all four client suites' \
		'make clean                       Remove prepared fixtures and the Nimbus XML report'

# Publish the new directory only once all its setup commands have succeeded.
# Move into the parent so a concurrent invocation cannot nest the new directory.
define create-directory
	set -eu; \
	destination="$(@:%/=%)"; \
	parent=$$(dirname "$$destination"); \
	name=$$(basename "$$destination"); \
	if [ -e "$$destination" ] || [ -L "$$destination" ]; then \
		printf 'Expected a directory at %s\n' "$$destination" >&2; exit 1; \
	fi; \
	mkdir -p "$$parent"; \
	staging=$$(mktemp -d "$$parent/.comptests.XXXXXX"); \
	trap 'rm -rf "$$staging"' EXIT; \
	trap 'exit 1' HUP INT TERM; \
	result="$$staging/$$name"; \
	$(1); \
	mv "$$result" "$$parent/"
endef

define clone-client
	$(call create-directory,git clone --no-checkout "$(1)" "$$result"; \
		git -C "$$result" checkout --detach "$(2)"$(3))
endef

$(FIXTURE_DIR):
	$(call create-directory,mkdir "$$result"; \
		tar xf "$(MOCK_ARCHIVE)" -C "$$result"; \
		tar xf "$(COMPTESTS_ARCHIVE)" -C "$$result"; \
		test -d "$$result/minimal/gloas"; \
		touch "$$result/$(FIXTURE_MARKER)")

prepare: $(FIXTURE_DIR)
	@test -d "$(FIXTURE_DIR)/minimal/gloas" || { \
		printf 'Missing minimal/gloas under %s\n' "$(FIXTURE_DIR)" >&2; exit 1; \
	}

clean:
	@set -eu; \
	fixture_dir="$(FIXTURE_DIR:%/=%)"; \
	if [ ! -L "$$fixture_dir" ] && [ -f "$$fixture_dir/$(FIXTURE_MARKER)" ]; then \
		fixtures=$$(cd "$$fixture_dir" && pwd -P); \
		for link in "$(LIGHTHOUSE_FIXTURE_LINK)" "$(NIMBUS_FIXTURE_LINK)"; do \
			if [ -L "$$link" ] && [ "$$(cd "$$link" 2>/dev/null && pwd -P)" = "$$fixtures" ]; then \
				rm -f -- "$$link"; \
			fi; \
		done; \
		rm -rf -- "$$fixture_dir"; \
	fi; \
	rm -f -- "$(NIMBUS_DIR)/$(NIMBUS_REPORT)"

$(LIGHTHOUSE_DIR):
	$(call clone-client,https://github.com/sigp/lighthouse.git,$(LIGHTHOUSE_REV))

$(NIMBUS_DIR):
	$(call clone-client,https://github.com/status-im/nimbus-eth2.git,$(NIMBUS_REV),; \
		git -C "$$result" submodule update --init --recursive)

$(PRYSM_DIR):
	$(call clone-client,https://github.com/OffchainLabs/prysm.git,$(PRYSM_REV))

$(TEKU_DIR):
	$(call clone-client,https://github.com/Consensys/teku.git,$(TEKU_REV))

checkout: $(LIGHTHOUSE_DIR) $(NIMBUS_DIR) $(PRYSM_DIR) $(TEKU_DIR)

# Both clients look in fixed locations. Reuse a link to the same fixture root.
define link-fixtures
	fixtures=$$(cd "$(FIXTURE_DIR)" && pwd -P); \
	link="$(1)"; \
	if [ -L "$$link" ] && [ "$$(cd "$$link" 2>/dev/null && pwd -P)" = "$$fixtures" ]; then \
		:; \
	elif [ -e "$$link" ] || [ -L "$$link" ]; then \
		printf '%s already exists and does not link to %s\n' "$$link" "$$fixtures" >&2; exit 1; \
	else \
		mkdir -p "$$(dirname "$$link")"; \
		ln -sn "$$fixtures" "$$link"; \
	fi
endef

test: test-lighthouse test-nimbus test-prysm test-teku

test-lighthouse: prepare $(LIGHTHOUSE_DIR)
	@set -eu; test -f "$(LIGHTHOUSE_DIR)/Cargo.toml"; \
		$(call link-fixtures,$(LIGHTHOUSE_FIXTURE_LINK))
	cd "$(LIGHTHOUSE_DIR)" && "$(CARGO)" test --locked --release -p ef_tests \
		--features ef_tests,spec-minimal --test tests -- --exact \
		$(foreach name,$(LIGHTHOUSE_BLS_TESTS),--skip $(name))

$(NIMBUS_BINARY): | $(NIMBUS_DIR)
	$(MAKE) -C "$(NIMBUS_DIR)" consensus_spec_tests_minimal
	test -x "$@"

build-nimbus: $(NIMBUS_BINARY)

rebuild-nimbus: | $(NIMBUS_DIR)
	$(MAKE) -C "$(NIMBUS_DIR)" consensus_spec_tests_minimal
	test -x "$(NIMBUS_BINARY)"

test-nimbus: prepare $(NIMBUS_BINARY)
	@set -eu; $(call link-fixtures,$(NIMBUS_FIXTURE_LINK))
	cd "$(NIMBUS_DIR)" && mkdir -p Build && \
		build/consensus_spec_tests_minimal --console --xml:$(NIMBUS_REPORT)

test-prysm: prepare $(PRYSM_DIR)
	fixtures=$$(cd "$(FIXTURE_DIR)" && pwd -P) && cd "$(PRYSM_DIR)" && \
		"$(BAZEL)" test //testing/spectest/minimal/... \
		--repo_env="CONSENSUS_SPEC_TESTS_DIR=$$fixtures" --test_output=errors

test-teku: prepare $(TEKU_DIR)
	fixtures=$$(cd "$(FIXTURE_DIR)" && pwd -P) && cd "$(TEKU_DIR)" && \
		./gradlew --no-daemon :eth-reference-tests:referenceTest \
		--tests 'tech.pegasys.teku.reference.gloas.*ReferenceTest' \
		"-Dteku.ref-test.root-dir=$$fixtures/"
