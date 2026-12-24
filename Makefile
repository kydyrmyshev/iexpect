# Версия iexpect. Обновление — поменять здесь и запустить make test.
# Список версий: https://hub.docker.com/r/xpat23/iexpect/tags
IEXPECT_VERSION ?= v0.4.1
IEXPECT_IMAGE   ?= xpat23/iexpect

# Запуск iexpect в Docker. Примеры:
#   make test                         все тесты из tests/ (окружение local)
#   make tests/users/login.yaml       один файл (или папка: make tests/users)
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
export IEXPECT_VERSION IEXPECT_IMAGE

# Локальный образ = готовый образ + requirements.txt. В имени — папка проекта,
# версия и контрольная сумма requirements.txt: при их смене образ собирается заново.
PROJECT  := $(shell basename "$(CURDIR)" | tr 'A-Z' 'a-z' | tr -c 'a-z0-9_.\n-' '-')
REQ_SUM  := $(shell cksum < requirements.txt 2>/dev/null | cut -d' ' -f1)
export IEXPECT_LOCAL_IMAGE := iexpect-local/$(PROJECT):$(IEXPECT_VERSION)-$(REQ_SUM)
DC  := docker compose
RUN := $(DC) run --rm iexpect

RUN_FLAGS = -junit out/junit.xml \
	$(if $(filter 1,$(V)),-v) \
	$(if $(ENV),-env $(ENV)) \
	$(if $(FILTER),-filter $(FILTER)) \
	$(if $(API_URL),-base-url $(API_URL)) \
	$(ARGS)

.PHONY: help image pull test validate shell gens ops version clean FORCE

help:
	@sed -n '6,13p' Makefile | sed 's/^# \{0,1\}//'
	@echo
	@echo "Версия: $(IEXPECT_IMAGE):$(IEXPECT_VERSION) (меняется в начале Makefile)"
	@echo "Команды: test validate image pull shell gens ops version clean"

image:            ## собрать локальный образ (обычно не нужно — make test соберёт сам)
	$(DC) build

pull:             ## заново скачать образ iexpect этой версии и пересобрать (для тега latest)
	$(DC) build --pull

test:             ## прогнать tests/, отчёт JUnit -> out/junit.xml
	$(RUN) run tests/ $(RUN_FLAGS)

# Путь как цель: make tests/github.yaml, make tests/users — запускает только его.
# Флаги те же: make tests/github.yaml ENV=staging V=0
tests/%: FORCE
	$(RUN) run $@ $(RUN_FLAGS)

FORCE:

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

clean:            ## удалить отчёты и все локальные образы этого проекта (старые версии тоже)
	rm -f out/*.xml
	@ids=$$(docker image ls -q "iexpect-local/$(PROJECT)" | sort -u); \
	if [ -n "$$ids" ]; then docker image rm -f $$ids; else echo "локальных образов нет"; fi
