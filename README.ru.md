# iexpect: тесты HTTP API на YAML в Docker

[English](README.md) | **Русский**

Каркас для своих тестов. Сам iexpect — готовый Docker-образ
[`xpat23/iexpect`](https://hub.docker.com/r/xpat23/iexpect/tags) (linux/amd64 + arm64, с Python для скриптов);
здесь только ваши тесты, конфиг и пара файлов запуска. Нужны только Docker и make.

Что умеет: HTTP-запросы с проверками ответа, скрипты подготовки данных (`exec`), проверка записей в базе (`sql`: PostgreSQL, MySQL/MariaDB, MS SQL Server),
повтор шага до успеха (`retry`), [переиспользование тестов целиком](#переиспользование-тестов-use) (`use`), генераторы тестовых данных, параллельный запуск, отчёт JUnit для CI.
Исходники и история версий — [kydyrmyshev/iexpect-go](https://github.com/kydyrmyshev/iexpect-go#версии).

## Содержание

**Установка и запуск**

- [Как начать](#как-начать)
- [Обновление iexpect](#обновление-iexpect)
- [Команды](#команды)
- [Структура](#структура)
- [Адрес API и базы из контейнера](#адрес-api-и-базы-из-контейнера)
- [Секреты](#секреты)

**Как писать тесты**

- [Тестовый файл](#тестовый-файл)
- [Переиспользование тестов (`use`)](#переиспользование-тестов-use)
- [Скрипты: подготовка данных (`exec`)](#скрипты-подготовка-данных-exec)
- [База данных: проверка записей (`sql`)](#база-данных-проверка-записей-sql)
- [Повтор шага (`retry`)](#повтор-шага-retry)
- [Проверки (`expect.body`)](#проверки-expectbody)
- [Переменные](#переменные)
- [Генераторы тестовых данных](#генераторы-тестовых-данных)
- [Конфиг `iexpect.yaml`](#конфиг-iexpectyaml)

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
make test        # примеры на публичное API GitHub работают сразу (нужен интернет); database.yaml — после настройки базы
```

Первый запуск скачает образ и соберёт локальный (с пакетами из `requirements.txt`), это около минуты.

Примеры с GitHub ходят в публичное API без токена: GitHub разрешает 60 запросов в час с одного IP.
Если видите `API rate limit exceeded` — подождите или удалите примеры, когда появятся свои тесты.

Свои тесты:

1. В `iexpect.yaml` укажите адрес своего API (`envs.local.baseUrl`).
2. Положите файлы тестов в `tests/` (`.yaml` или `.json`), образцы — `tests/github.yaml`, `tests/python-script.yaml`
   и `tests/database.yaml` (API + проверка в PostgreSQL; работает после настройки `databases` в `iexpect.yaml`).
   Для MySQL/MariaDB и MS SQL скопируйте вместо него `examples/database.mysql.yaml` или `examples/database.mssql.yaml`.
   Скрипты подготовки данных — в `scripts/`, Python-пакеты для них — в `requirements.txt`.
3. Запустите `make test`.

## Обновление iexpect

Поменяйте версию в начале `Makefile` и запустите тесты — новый образ скачается сам:

```makefile
# новая версия — из https://hub.docker.com/r/xpat23/iexpect/tags
IEXPECT_VERSION ?= v0.6.0
```

```bash
make test
make version     # проверить, какая версия запущена
```

Ваши файлы при этом не трогаются: обновляется только образ. Попробовать версию без правки Makefile:
`make test IEXPECT_VERSION=v0.6.0`. Что изменилось в версиях — [таблица в iexpect-go](https://github.com/kydyrmyshev/iexpect-go#версии).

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
| `make clean` | удалить отчёты и все локальные образы проекта (в том числе старых версий) |

Локальный образ пересобирается сам после смены версии или `requirements.txt`.

Без make:

```bash
IEXPECT_VERSION=v0.6.0 docker compose run --rm iexpect run tests/ -env staging -v
```

Код выхода: `0` — всё прошло, `1` — есть упавшие тесты, `2` — ошибка конфига или синтаксиса. Подходит для CI как есть.

## Структура

```
tests/           ваши тесты — всё отсюда запускает make test (github.yaml, python-script.yaml, database.yaml — примеры)
scripts/         скрипты для exec-шагов (example.py — пример)
requirements.txt Python-пакеты для скриптов
iexpect.yaml     окружения, общие заголовки и переменные
.env             секреты для ${env.ИМЯ} (скопируйте из .env.example)
out/             отчёты (junit.xml)
Makefile         команды и версия iexpect (IEXPECT_VERSION)
compose.yaml     контейнер iexpect
Dockerfile       готовый образ xpat23/iexpect + пакеты из requirements.txt
```

## Адрес API и базы из контейнера

Внутри контейнера `localhost` — это сам контейнер. Для API или базы на этой же машине используйте
`host.docker.internal` (уже настроено в `compose.yaml`): `http://host.docker.internal:8080`,
`postgres://…@host.docker.internal:5432/…`. Сервис должен слушать `0.0.0.0`, а не только `127.0.0.1`
(для PostgreSQL — `listen_addresses` и `pg_hba.conf`). Удалённые стенды — по обычному адресу.

## Секреты

```bash
cp .env.example .env     # STAGING_TOKEN=...
```

Переменные из `.env` попадают в контейнер и доступны как `${env.STAGING_TOKEN}` в `iexpect.yaml` и тестах.
`.env` уже в `.gitignore` — пароли и токены не попадут в git.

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

Имена файлов и папок на `_` при обходе папок пропускаются: это заготовки для [`use`](#переиспользование-тестов-use).

Опечатки в ключах (`stauts`, `expct`) — ошибка загрузки, а не молча пропущенная проверка.

## Переиспользование тестов (`use`)

Любой тестовый файл можно целиком подключить как шаг другого теста. Для поста нужен пользователь, для публикации
нужен пост: каждый файл описывает только своё, а остальное подключает.

```yaml
# tests/users/create.yaml — обычный тест
name: Create user
vars:
  name: ${fake.fio(ru)}
  email: ${fake.email}
steps:
  - name: create
    request: { method: POST, path: /users, body: { name: "${name}", email: "${email}" } }
    expect: { status: 201 }
    capture: { userId: data.id }
  - name: delete
    always: true
    request: { method: DELETE, path: "/users/${userId}" }
```

```yaml
# tests/posts/create.yaml
name: Create post
vars: { title: My first post }
steps:
  - use: ../users/create.yaml          # дальше доступен ${userId}
  - name: create
    request: { method: POST, path: /posts, body: { userId: "${userId}", title: "${title}" } }
    expect: { status: 201 }
    capture: { postId: data.id }
```

```yaml
# tests/posts/publish.yaml
name: Publish post
steps:
  - use: create.yaml                   # создаст пользователя и пост: ${userId}, ${postId}
    with: { title: Breaking news }     # необязательно: перекрывает vars подключённого файла
  - name: publish
    request: { method: POST, path: "/posts/${postId}/publish" }
    expect: { status: 200 }
```

- **Путь** — от папки файла, в котором написан `use`; `${...}` в нём нельзя.
- **Файл выполняется целиком**, с проверками. Если он упал, остальные шаги теста пропускаются. В отчёте его шаги видны как
  `Create post › Create user › create`. Каждое подключение создаёт свои данные, тесты друг от друга не зависят.
- **Что доступно после `use`:** всё, что файл сохранил через `capture` (кроме `always`-шагов), в том числе из его собственных `use`.
  Если указать `capture` в самом `use`-шаге, будет доступно только перечисленное; брать можно любые переменные файла, включая `vars`.
  Так один файл подключают дважды:

  ```yaml
  - use: ../users/create.yaml
  - name: second user
    use: ../users/create.yaml
    capture: { secondUserId: userId, secondUserEmail: email }
  ```
- **Переменные изолированы:** подключённый файл видит конфиг, свои `vars` и `with`, но не переменные теста — их передают через `with`.
  Ключ `with`, которого нет в `vars` или `params` файла, — ошибка загрузки.
- **Уборка:** `always`-шаги подключённого файла выполняются в самом конце теста, даже если он упал;
  последним подключён — первым убран. До этого момента данные можно использовать.
- **Заготовки:** подключаемый файл запускается и как самостоятельный тест. Если это не нужно, назовите файл или папку с `_`
  (`_shared/user.yaml`). Обязательные параметры перечисляются в `params`:

  ```yaml
  # tests/_shared/post.yaml
  params: [userId]                   # use без with.userId — ошибка загрузки
  vars: { title: My first post }
  steps: [...]
  ```
- В `use`-шаге можно писать только `name`, `use`, `with`, `capture`, `always`.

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

## База данных: проверка записей (`sql`)

После API-вызова можно проверить, что в базе всё записалось как надо. Подключение описывается в `iexpect.yaml`
(поддерживаются PostgreSQL, MySQL/MariaDB и MS SQL Server):

```yaml
databases:
  main:
    driver: postgres
    dsn: postgres://app:${env.DB_PASSWORD}@host.docker.internal:5432/app?sslmode=disable
envs:
  staging:
    databases:
      main: { dsn: "postgres://app:${env.STAGING_DB_PASSWORD}@db.staging:5432/app" }
```

| база | `driver` | `dsn` | параметры в `query` |
|---|---|---|---|
| PostgreSQL | `postgres` (по умолчанию) | `postgres://user:pass@host:5432/app?sslmode=disable` | `$1`, `$2` |
| MySQL, MariaDB | `mysql` | `user:pass@tcp(host:3306)/app` | `?`, `?` |
| MS SQL Server | `mssql` | `sqlserver://user:pass@host:1433?database=app` | `@p1`, `@p2` |

Шаг `sql` вместо `request` выполняет запрос. Результат проверяется через `expect.body` и сохраняется через `capture`
так же, как ответ API. Документ результата: `{ "rows": [...], "count": N, "row": <первая строка или null> }`.

```yaml
steps:
  - name: create user
    request: { method: POST, path: /users, body: { email: "${email}" } }
    expect: { status: 201 }
    capture: { userId: data.id }

  - name: user saved in DB
    sql:
      db: main                    # можно не писать, если база одна
      query: SELECT id, email, status, balance, meta, created_at FROM users WHERE id = $1
      args: ["${userId}"]         # параметры запроса (вид зависит от базы, см. таблицу) — без SQL-инъекций
      # timeout: 5s               # по умолчанию — общий timeout
    retry: { timeout: 10s, interval: 500ms }   # ждём, если запись асинхронная
    expect:
      body:
        count: 1
        row.email: ${email}
        row.status: active
        row.balance: 0            # NUMERIC приходит числом
        row.meta.plan: free       # JSON/JSONB — объектом
        row.created_at: { $regex: "^2\\d{3}-" }   # время — строкой RFC3339
    capture: { createdAt: row.created_at }

  - name: cleanup
    always: true
    sql: { query: "DELETE FROM users WHERE id = $1", args: ["${userId}"] }
```

- Значения из базы приводятся к типам, как в JSON: числа (в том числе NUMERIC) становятся числами, JSON/JSONB — объектами,
  `timestamp` — строкой RFC3339, `date` — `2006-01-02`, NULL — `null`.
- `args` подставляются как параметры запроса. `${...}` прямо в тексте `query` тоже работает, но без экранирования.
- Можно и менять данные (подготовка, уборка): INSERT/UPDATE/DELETE. С `RETURNING` возвращённые строки доступны в `rows`.
- Если в `query` несколько команд через `;`, в `rows` попадает первый результат с колонками, а ошибка любой команды роняет шаг.
- **MySQL:** `BOOLEAN` — это `TINYINT`, поэтому приходит числом `1`/`0`. `RETURNING` нет; чтобы получить id новой строки,
  добавьте в `dsn` `?multiStatements=true&interpolateParams=true` и пишите `INSERT …; SELECT LAST_INSERT_ID() AS id` одним
  запросом (в отдельном шаге нельзя: он может попасть в другое соединение).
- **MariaDB:** драйвер тот же (`mysql`), но `JSON` приходит строкой: в MariaDB это псевдоним `LONGTEXT`.
- **MS SQL:** вместо `RETURNING` — `INSERT … OUTPUT inserted.id VALUES …`. `BIT` приходит как `true`/`false`,
  `UNIQUEIDENTIFIER` — строкой в нижнем регистре, JSON из `NVARCHAR` — строкой. Колонкам-выражениям давайте имя:
  `COUNT(*) AS n`. Если у сервера самоподписанный сертификат, добавьте в `dsn` `&TrustServerCertificate=true`.
- Подключение открывается при первом sql-шаге и общее для всех файлов прогона.
- Когда шаг падает, в отчёте видны `args:` и `result:`: что пришло из базы на самом деле.

## Повтор шага (`retry`)

Если запись или статус появляются не сразу (очереди, воркеры), шаг можно повторять, пока проверки не пройдут:

```yaml
- name: order is paid
  request: { method: GET, path: "/orders/${orderId}" }
  retry: { timeout: 30s, interval: 1s }    # interval по умолчанию 500ms
  expect: { body: { data.status: paid } }
```

- Работает для любых шагов: `request`, `sql`, `exec`. `capture` берётся из успешной попытки.
- Если за `timeout` проверки так и не прошли, в отчёте будет ошибка последней попытки и число попыток.
- Для шагов, которые что-то создают (POST), retry повторит и сам запрос. Используйте его для проверок (GET, SELECT).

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
databases:                     # для sql-шагов
  main:
    driver: postgres           # или mysql, mssql
    dsn: postgres://app:${env.DB_PASSWORD}@host.docker.internal:5432/app?sslmode=disable
```

```bash
make test ENV=staging     # STAGING_TOKEN из .env
```

