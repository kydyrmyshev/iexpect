# iexpect: тесты HTTP API на YAML в Docker

Каркас для своих тестов. Сам iexpect — готовый Docker-образ
[`xpat23/iexpect`](https://hub.docker.com/r/xpat23/iexpect/tags) (с Python для скриптов);
здесь только ваши тесты, конфиг и пара файлов запуска. Нужны только Docker и make.

## Как начать

Это шаблон: скопируйте его один раз, дальше папка полностью ваша (можно хранить в своём git).

- GitHub: **Use this template** → свой репозиторий, или
- без GitHub-аккаунта:
  ```bash
  git clone https://github.com/kydyrmyshev/iexpect.git my-api-tests
  cd my-api-tests && rm -rf .git && git init    # отвязать от шаблона
  ```

Потом:

```bash
make test        # сразу работает: в tests/ лежат примеры на публичное API GitHub (нужен интернет)
```

Первый запуск скачает образ и соберёт локальный (с пакетами из `requirements.txt`), это около минуты.

Свои тесты:

1. В `iexpect.yaml` укажите адрес своего API (`envs.local.baseUrl`).
2. Положите файлы тестов в `tests/` (`.yaml` или `.json`), образцы — `tests/github.yaml` и `tests/python-script.yaml`.
   Скрипты подготовки данных — в `scripts/`, Python-пакеты для них — в `requirements.txt`.
3. Запустите `make test`.

## Обновление iexpect

Поменяйте версию в начале `Makefile` и запустите тесты — новый образ скачается сам:

```makefile
# новая версия — из https://hub.docker.com/r/xpat23/iexpect/tags
IEXPECT_VERSION ?= v0.3.0
```

```bash
make test
make version     # проверить, какая версия запущена
```

Ваши файлы при этом не трогаются: обновляется только образ. Попробовать версию без правки Makefile:
`make test IEXPECT_VERSION=v0.4.0`.

## Команды

| команда | что делает |
|---|---|
| `make test` | прогнать все `tests/`, отчёт JUnit в `out/junit.xml` |
| `make tests/users/login.yaml` | один файл; путь дополняется по Tab |
| `make tests/users` | все тесты из папки |
| `make test ENV=staging` | окружение из `iexpect.yaml` |
| `make test FILTER=client` | только файлы, где в имени есть `client` (можно glob: `client*`) |
| `make test API_URL=http://host.docker.internal:3000` | другой адрес без правки конфига |
| `make test V=0` | коротко: без шагов, только итог по файлам (по умолчанию шаги показываются) |
| `make test ARGS="-seed 42"` | любые флаги iexpect |
| `make validate` | проверить синтаксис тестов без запросов |
| `make gens` / `make ops` | список генераторов данных / операторов проверки |
| `make version` | версия iexpect |
| `make pull` | заново скачать образ (нужно только для тега `latest`) |
| `make shell` | shell внутри контейнера |
| `make clean` | удалить отчёты и локальный образ |

Локальный образ пересобирается сам после смены версии или `requirements.txt`.

Без make:

```bash
IEXPECT_VERSION=v0.3.0 docker compose run --rm iexpect run tests/ -env staging -v
```

Код выхода: `0` — всё прошло, `1` — есть упавшие тесты, `2` — ошибка конфига или синтаксиса. Подходит для CI как есть.

## Структура

```
tests/           ваши тесты — всё отсюда запускает make test (github.yaml, python-script.yaml — примеры)
scripts/         скрипты для exec-шагов (example.py — пример)
requirements.txt Python-пакеты для скриптов
iexpect.yaml     окружения, общие заголовки и переменные
.env             секреты для ${env.ИМЯ} (скопируйте из .env.example)
out/             отчёты (junit.xml)
Makefile         команды и версия iexpect (IEXPECT_VERSION)
compose.yaml     контейнер iexpect
Dockerfile       готовый образ xpat23/iexpect + пакеты из requirements.txt
```

## Адрес API из контейнера

Внутри контейнера `localhost` — это сам контейнер. Для API на этой же машине используйте
`http://host.docker.internal:ПОРТ` (уже настроено в `compose.yaml`). API должно слушать
`0.0.0.0`, а не только `127.0.0.1`. Удалённые стенды — по обычному URL.

## Секреты

```bash
cp .env.example .env     # STAGING_TOKEN=...
```

Переменные из `.env` попадают в контейнер и доступны как `${env.STAGING_TOKEN}` в `iexpect.yaml` и тестах.

---

## Тестовый файл

Один файл — один сценарий. Шаги выполняются **по порядку**, разные файлы — **параллельно** (до 8 одновременно, меняется флагом `-parallel`). Результат файла печатается сразу, как только он выполнен, поэтому порядок в выводе — порядок завершения (с `-parallel 1` — порядок файлов). Если шаг упал, остальные шаги файла пропускаются (они обычно зависят от его `capture`).

```yaml
name: Category CRUD

vars:
  name: Food ${fake.string(5)}

steps:
  - name: create
    request:
      method: POST
      path: /categories          # к baseUrl; можно и полный http://...
      headers:
        X-Trace: ${uuid}
      query: { lang: ru }
      body:                      # объект/массив -> JSON; строка -> как есть
        name: ${name}
    expect:
      status: 201
      maxTime: 300ms
      headers:
        Content-Type: { $contains: application/json }
      body:
        data.id: { $type: string }
        data.name: ${name}
    capture:
      id: data.id                # дальше доступно как ${id}

  - name: delete
    request: { method: DELETE, path: "/categories/${id}" }
    expect: { status: 204 }
```

Тот же формат в JSON — файлы `.json`.

Опечатки в ключах (`stauts`, `expct`) — ошибка загрузки, а не молча пропущенная проверка.

## Скрипты: подготовка данных (`exec`)

Шаг может вместо HTTP-запроса запустить команду, например Python-скрипт, который создаёт тестовые данные,
получает токен или чистит базу. Всё, что скрипт печатает в **stdout как JSON**, проверяется через `expect.body`
и сохраняется через `capture` так же, как тело HTTP-ответа.

```yaml
steps:
  - name: create user in DB
    exec:
      cmd: [python3, scripts/create_user.py, --email, "${email}"]   # список — без shell
      env: { DB_URL: "${env.DB_URL}" }      # доп. переменные окружения
      stdin: { role: admin }                # объект -> JSON в stdin, строка — как есть
      timeout: 30s                          # по умолчанию 60s
      # dir: scripts                        # рабочая папка (по умолчанию — где запущен iexpect)
    expect:
      exitCode: 0                           # по умолчанию 0, можно не писать
      maxTime: 5s
      body:
        id: { $type: integer }
    capture:
      userId: id                            # дальше — ${userId}

  - name: login
    request: { method: POST, path: /login, body: { email: "${email}" } }
    expect: { status: 200 }

  - name: delete user
    always: true                            # выполнится, даже если шаги выше упали
    exec:
      cmd: python3 scripts/delete_user.py ${userId}   # строка — через sh -c
```

- **`cmd` списком** передаёт аргументы как есть, без shell: значения с пробелами, кавычками и `$` безопасны.
  **Строкой** выполняется через `sh -c` (можно `|`, `&&`, `>`), но подставленные `${...}` попадают в shell без экранирования.
- **Код выхода** не 0 (или не равен `expect.exitCode`) — шаг упал. Когда шаг падает, в отчёте видны stdout и stderr скрипта:
  отладочные сообщения пишите в stderr.
- **Окружение скрипта:** переменные процесса (в Docker — из `.env`) плюс `IEXPECT_BASE_URL`, `IEXPECT_RUN_ID`, `IEXPECT_SEED` и `exec.env`.
- **Таймаут** убивает скрипт вместе с его дочерними процессами.
- **`always: true`** работает для любых шагов, в том числе HTTP: удобно для уборки.
- В `expect` exec-шага нет `status` и `headers`, у HTTP-шага нет `exitCode`.

## Проверки (`expect.body`)

Ключ — путь в ответе, значение — ожидание.

**Пути:** `data.items.0.name`, `data.items[0].name`, `data.items.-1` (последний), `$` — весь ответ.

**Обычное значение** — сравнение на равенство (объекты и массивы — целиком):

```yaml
data.name: Food
data: { id: "${id}", name: Food }
```

**Операторы** — объект, все ключи которого начинаются с `$`. Можно комбинировать и вкладывать:

| оператор | пример | смысл |
|---|---|---|
| `$eq` / `$ne` | `{ $ne: 0 }` | равно / не равно |
| `$exists` | `{ $exists: false }` | поле есть / нет (`null` считается «есть») |
| `$type` | `{ $type: integer }` | `string number integer boolean object array null` |
| `$count` / `$len` | `{ $count: { $gte: 1 } }` | длина массива/объекта/строки |
| `$gt $gte $lt $lte` | `{ $gt: 0, $lt: 100 }` | сравнение чисел или строк |
| `$contains` | `{ $contains: required }` | подстрока / элемент массива / ключ объекта |
| `$regex` | `{ $regex: "^\\d{6}$" }` | регулярное выражение (Go RE2) |
| `$oneOf` | `{ $oneOf: [new, active] }` | одно из значений |
| `$empty` | `{ $empty: true }` | пусто (`[]`, `{}`, `""`) |
| `$not` | `{ $not: { $regex: "^\\d" } }` | инверсия |
| `$each` | см. ниже | для каждого элемента массива |

```yaml
data:
  $each: { $type: object }            # ожидание к элементу
items:
  $each:                              # пути внутри элемента
    id: { $type: string }
    price: { $gt: 0 }
```

Заголовки (`expect.headers`) проверяются так же; значение заголовка — всегда строка.

## Переменные

```
${id}                  переменная (vars, capture, конфиг, -var)
${p.lastName}          поле переменной-объекта
${env.TOKEN}           переменная окружения ОС
${env.PORT:-8080}      значение по умолчанию
${fake.phone(kg)}      генератор
${run.id}  ${run.seed} id и seed текущего прогона
$${literal}            экранирование -> "${literal}"
```

Если строка целиком — один `${...}`, значение подставляется **со своим типом** (`count: ${n}` останется числом). Внутри текста — превращается в строку.

`vars` могут ссылаться друг на друга в любом порядке. Генератор в `vars` вызывается **один раз** — значение одинаковое во всех шагах, поэтому отправленное можно сверить с ответом. Генератор прямо в `body` даёт новое значение при каждом использовании.

## Генераторы тестовых данных

| генератор | пример результата |
|---|---|
| `uuid` | `3f2c…-4…` (v4) |
| `now`, `now(unix)`, `now(2006-01-02)` | текущее время |
| `fake.int(1,100)` | `42` (число) |
| `fake.digits(6)` | `"004215"` |
| `fake.string(8)` | `"kqzmwpra"` |
| `fake.pick(new,active)` | один из вариантов |
| `fake.bool` | `true` |
| `fake.email`, `fake.email(company.kg)` | `test.abcdefgh@example.com` |
| `fake.phone(kg)` | `+996555123456` |
| `fake.phone(ru)` / `fake.phone(kz)` | `+79161234567` / `+77071234567` |
| `fake.phone(0555 ## ## ##)` | маска, `#` — цифра |
| `fake.card(visa)` | `4111 11…` — 16 цифр, проходит **Луна** |
| `fake.card(mc)`, `fake.card(mir)`, `fake.card(elcard)` | тестовые BIN |
| `fake.card(9417,16)` | свой BIN и длина |
| `fake.cardExpiry`, `fake.cvv` | `07/29`, `123` |
| `fake.fio(ru)`, `fake.fio(kg,f)` | `Иванова Анна Сергеевна` (пол согласован) |
| `fake.firstName(kg,m)`, `fake.lastName(ru)`, `fake.middleName(ru,f)` | части ФИО |
| `fake.person(kg)` | объект `{firstName, lastName, middleName, fullName, gender}` |
| `fake.birthDate(18,60)` | `1990-04-12` (возраст 18–60) |
| `fake.kgInn(m)` | ПИН КР: пол + дата рождения + 5 цифр |

> BIN для `elcard` и формат `kgInn` сверь с требованиями своей системы. Свой BIN передаётся цифрами: `fake.card(941700)`.

**Воспроизводимость.** Все генераторы работают от `-seed`. Seed печатается в конце прогона; запусти с тем же `-seed`, чтобы получить те же данные.

**Уникальность.** Если в базе unique-поля, подмешивай id прогона: `email: test+${run.id}.${fake.string(4)}@example.com`.

## Конфиг `iexpect.yaml`

```yaml
defaultEnv: local
timeout: 10s
headers:                       # во все запросы
  Accept: application/json
vars:                          # во все файлы (файл может переопределить)
  tag: autotest-${run.id}
envs:
  local:
    baseUrl: http://host.docker.internal:8080
  staging:
    baseUrl: https://staging.example.kg
    headers:
      Authorization: Bearer ${env.STAGING_TOKEN}
```

```bash
make test ENV=staging     # STAGING_TOKEN из .env
```

