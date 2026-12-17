CASE ?= FLINK-40078
ifneq ($(CASE),FLINK-40078)
$(error Unknown case)
endif
.PHONY: bootstrap validate check check-all mutations report java local sources stock
bootstrap:
	@test -f tla2tools.jar || curl -fLsS https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar -o tla2tools.jar
	@echo '936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88  tla2tools.jar' | shasum -a 256 -c -
local: bootstrap
	python3 local.py
sources:
	python3 sources.py
validate: bootstrap sources
	java -cp tla2tools.jar tla2sany.SANY OperatorEventFailure.tla
check: validate
	python3 run.py fast
check-all: validate
	python3 run.py all
mutations: validate
	python3 run.py mutations
stock: bootstrap
	python3 stock/run.py all
report:
	cat reports/all.md
java: sources
	bash java/test.sh
