# Makefile do ARA 342 — Processos Estocásticos em Erlang.

ERL ?= erl
ERLC ?= erlc
ESCRIPT ?= escript

.PHONY: test build demo serve clean

test:
	$(ESCRIPT) tests/test_ara342.escript

build:
	mkdir -p build
	$(ERLC) -o build src/*.erl
	@echo "Build OK: módulos compilados para build/."

demo:
	./bin/ara342 demo

serve:
	./bin/ara342 serve

clean:
	rm -rf build *.beam erl_crash.dump
