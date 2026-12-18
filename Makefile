CASE ?= FLINK-40078
ifeq ($(CASE),FLINK-40078)
check: validate
	python3 run.py fast
check-all: validate
	python3 run.py all
mutations: validate
	python3 run.py mutations
report:
	cat reports/all.md
else ifeq ($(CASE),FLINK-39414)
check: partition-check
check-all: partition-check
mutations: partition-check
report:
	cat reports/FLINK-39414/all.md reports/FLINK-39414/epochs/results.md
else ifeq ($(CASE),PROTOCOLS)
check: protocol-check
check-all: protocol-check
mutations: protocol-check
report:
	cat reports/protocol-expansion/results.md
else
$(error Unknown case)
endif
.PHONY: bootstrap validate check check-all mutations report java local sources stock partition-check protocol-check protocol-stock-check
bootstrap:
	@test -f tla2tools.jar || curl -fLsS https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar -o tla2tools.jar
	@echo '936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88  tla2tools.jar' | shasum -a 256 -c -
local: bootstrap
	python3 local.py
sources:
	python3 sources.py
validate: bootstrap sources
	java -cp tla2tools.jar tla2sany.SANY OperatorEventFailure.tla
stock: bootstrap
	python3 stock/run.py all
java: sources
	bash java/test.sh

partition-check: bootstrap
	python3 local.py
	java -cp tla2tools.jar tla2sany.SANY specs/partition-lifecycle/PartitionRetention.tla
	java -cp tla2tools.jar tla2sany.SANY specs/partition-lifecycle/PartitionTimerEpochs.tla
	python3 specs/partition-lifecycle/run.py all
	python3 specs/partition-lifecycle/run.py mutations
	python3 specs/partition-lifecycle/run_epochs.py

protocol-check: bootstrap sources
	python3 scripts/check_protocol_expansion.py

protocol-stock-check: bootstrap sources
	python3 scripts/check_protocol_expansion.py --stock
