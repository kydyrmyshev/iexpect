# Запуск iexpect в Docker. Примеры:
#   make test                         все тесты из tests/ (окружение local)
#   make test ENV=staging             другое окружение из iexpect.yaml
#   make test FILTER=client           только файлы, где в имени есть "client"
#   make test API_URL=http://host.docker.internal:3000   свой адрес без правки конфига
#   make test V=0                     коротко: без шагов, только итог по файлам
#   make test ARGS="-seed 42"         любые флаги iexpect
ENV     ?=
FILTER  ?=
API_URL ?=
ARGS    ?=
V       ?= 1

export UID := $(shell id -u)
export GID := $(shell id -g)
DC  := docker compose
RUN := $(DC) run --rm iexpect

RUN_FLAGS = -junit out/junit.xml \
	$(if $(filter 1,$(V)),-v) \
	$(if $(ENV),-env $(ENV)) \
	$(if $(FILTER),-filter $(FILTER)) \
	$(if $(API_URL),-base-url $(API_URL)) \
	$(ARGS)

.PHONY: help image test validate shell gens ops version clean

help:
	@sed -n '1,8p' Makefile | sed 's/^# \{0,1\}//'
	@echo
	@echo "Команды: image test validate shell gens ops version clean"

image:            ## собрать образ (после обновления бинарников в bin/)
	$(DC) build

test:             ## прогнать tests/, отчёт JUnit -> out/junit.xml
	$(RUN) run tests/ $(RUN_FLAGS)

validate:         ## проверить синтаксис тестов без запросов
	$(RUN) validate tests/

shell:            ## shell внутри контейнера
	$(DC) run --rm --entrypoint sh iexpect

gens:             ## список генераторов данных
	@$(RUN) gens

ops:              ## список операторов проверки
	@$(RUN) ops

version:
	@$(RUN) version

clean:
	rm -f out/*.xml
	$(DC) down --rmi local
