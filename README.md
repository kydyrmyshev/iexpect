# iexpect: HTTP API tests in YAML, run in Docker

**English** | [Русский](README.ru.md)

A starter kit for your own tests. iexpect itself is a ready-made Docker image
[`xpat23/iexpect`](https://hub.docker.com/r/xpat23/iexpect/tags) (linux/amd64 + arm64, with Python for scripts);
this repository holds only your tests, the config and a couple of launch files. All you need is Docker and make.

Features: HTTP requests with response checks, data-preparation scripts (`exec`), database record checks (`sql`: PostgreSQL, MySQL/MariaDB, MS SQL Server),
retrying a step until it passes (`retry`), [reusing whole test files](#reusing-tests-use) (`use`), test data generators, parallel runs, JUnit report for CI.
Source code and version history: [kydyrmyshev/iexpect-go](https://github.com/kydyrmyshev/iexpect-go#версии).

## Contents

**Setup and running**

- [Getting started](#getting-started)
- [Updating iexpect](#updating-iexpect)
- [Commands](#commands)
- [Layout](#layout)
- [Reaching your API and database from the container](#reaching-your-api-and-database-from-the-container)
- [Secrets](#secrets)

**Writing tests**

- [Test file](#test-file)
- [Reusing tests (`use`)](#reusing-tests-use)
- [Scripts: preparing data (`exec`)](#scripts-preparing-data-exec)
- [Database: checking records (`sql`)](#database-checking-records-sql)
- [Retrying a step (`retry`)](#retrying-a-step-retry)
- [Checks (`expect.body`)](#checks-expectbody)
- [Variables](#variables)
- [Test data generators](#test-data-generators)
- [Config `iexpect.yaml`](#config-iexpectyaml)

## Getting started

This is a template: copy it once, and from then on the folder is entirely yours (you can keep it in your own git).

- GitHub: **Use this template** → your own repository, or
- without a GitHub account:
  ```bash
  git clone https://github.com/kydyrmyshev/iexpect.git my-api-tests
  cd my-api-tests && rm -rf .git && git init    # detach from the template
  ```

Then:

```bash
make test        # the GitHub public API examples work right away (needs internet); database.yaml needs a database
```

The first run pulls the image and builds a local one (with packages from `requirements.txt`); it takes about a minute.

The GitHub examples call the public API without a token: GitHub allows 60 requests per hour per IP.
If you see `API rate limit exceeded`, wait a bit, or delete the examples once you have your own tests.

Your own tests:

1. Set your API address in `iexpect.yaml` (`envs.local.baseUrl`).
2. Put test files into `tests/` (`.yaml` or `.json`). Examples: `tests/github.yaml`, `tests/python-script.yaml`
   and `tests/database.yaml` (API + PostgreSQL check; works once `databases` is configured in `iexpect.yaml`).
   For MySQL/MariaDB or MS SQL, replace it with `examples/database.mysql.yaml` or `examples/database.mssql.yaml`.
   Data-preparation scripts go into `scripts/`, their Python packages into `requirements.txt`.
3. Run `make test`.

## Updating iexpect

Change the version at the top of `Makefile` and run the tests; the new image is pulled automatically:

```makefile
# new version: see https://hub.docker.com/r/xpat23/iexpect/tags
IEXPECT_VERSION ?= v0.6.0
```

```bash
make test
make version     # check which version is running
```

Your files are not touched: only the image is updated. To try a version without editing the Makefile:
`make test IEXPECT_VERSION=v0.6.0`. What changed in each version: [table in iexpect-go](https://github.com/kydyrmyshev/iexpect-go#версии).

## Commands

| command | what it does |
|---|---|
| `make test` | run everything in `tests/`, JUnit report in `out/junit.xml` |
| `make tests/users/login.yaml` | a single file; the path tab-completes |
| `make tests/users` | all tests in a folder |
| `make test ENV=staging` | an environment from `iexpect.yaml` |
| `make test FILTER=client` | only files whose name contains `client` (glob works too: `client*`) |
| `make test API_URL=http://host.docker.internal:3000` | a different address without editing the config |
| `make test V=0` | short output: no steps, only per-file results (steps are shown by default) |
| `make test ARGS="-seed 42"` | any iexpect flags |
| `make validate` | check test syntax without sending requests |
| `make gens` / `make ops` | list data generators / check operators |
| `make version` | iexpect version |
| `make pull` | pull the image again (only needed for the `latest` tag) |
| `make shell` | shell inside the container |
| `make clean` | remove reports and all local images of this project (including old versions) |

The local image is rebuilt automatically when the version or `requirements.txt` changes.

Without make:

```bash
IEXPECT_VERSION=v0.6.0 docker compose run --rm iexpect run tests/ -env staging -v
```

Exit code: `0` all passed, `1` some tests failed, `2` config or syntax error. Works in CI as is.

## Layout

```
tests/           your tests; make test runs everything here (github.yaml, python-script.yaml, database.yaml are examples)
scripts/         scripts for exec steps (example.py is an example)
requirements.txt Python packages for the scripts
iexpect.yaml     environments, shared headers and variables
.env             secrets for ${env.NAME} (copy from .env.example)
out/             reports (junit.xml)
Makefile         commands and the iexpect version (IEXPECT_VERSION)
compose.yaml     the iexpect container
Dockerfile       ready-made image xpat23/iexpect + packages from requirements.txt
```

## Reaching your API and database from the container

Inside the container, `localhost` is the container itself. For an API or a database on the same machine use
`host.docker.internal` (already set up in `compose.yaml`): `http://host.docker.internal:8080`,
`postgres://…@host.docker.internal:5432/…`. The service must listen on `0.0.0.0`, not only on `127.0.0.1`
(for PostgreSQL: `listen_addresses` and `pg_hba.conf`). Remote environments are reached by their usual address.

## Secrets

```bash
cp .env.example .env     # STAGING_TOKEN=...
```

Variables from `.env` are passed into the container and are available as `${env.STAGING_TOKEN}` in `iexpect.yaml` and in tests.
`.env` is already in `.gitignore`, so passwords and tokens never end up in git.

---

## Test file

One file is one scenario. Steps run **in order**, different files run **in parallel** (up to 8 at a time, set with the `-parallel` flag). Each file's result is printed as soon as it finishes, so the output order is the completion order (with `-parallel 1` it is the file order). If a step fails, the remaining steps of that file are skipped (they usually depend on its `capture`).

```yaml
name: Category CRUD

vars:
  name: Food ${fake.string(5)}

steps:
  - name: create
    request:
      method: POST
      path: /categories          # appended to baseUrl; a full http://... works too
      headers:
        X-Trace: ${uuid}
      query: { lang: ru }
      body:                      # object/array -> JSON; string -> sent as is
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
      id: data.id                # available afterwards as ${id}

  - name: delete
    request: { method: DELETE, path: "/categories/${id}" }
    expect: { status: 204 }
```

The same format works in JSON: `.json` files.

Files and folders whose names start with `_` are skipped when folders are scanned: they are building blocks for [`use`](#reusing-tests-use).

Typos in keys (`stauts`, `expct`) are a load error, not a silently skipped check.

## Reusing tests (`use`)

Any test file can be included as a whole, as a step of another test. A post needs a user, publishing needs a post:
each file describes only its own part and includes the rest.

```yaml
# tests/users/create.yaml: a regular test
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
  - use: ../users/create.yaml          # ${userId} is available from here on
  - name: create
    request: { method: POST, path: /posts, body: { userId: "${userId}", title: "${title}" } }
    expect: { status: 201 }
    capture: { postId: data.id }
```

```yaml
# tests/posts/publish.yaml
name: Publish post
steps:
  - use: create.yaml                   # creates a user and a post: ${userId}, ${postId}
    with: { title: Breaking news }     # optional: overrides vars of the included file
  - name: publish
    request: { method: POST, path: "/posts/${postId}/publish" }
    expect: { status: 200 }
```

- **The path** is relative to the folder of the file that contains `use`; `${...}` is not allowed in it.
- **The whole file runs**, checks included. If it fails, the remaining steps of the test are skipped. Its steps appear in the
  report as `Create post › Create user › create`. Every include creates its own data, so tests don't depend on each other.
- **Available after `use`:** everything the file saved with `capture` (except in `always` steps), including values from its own `use` steps.
  With `capture` on the `use` step itself, only the listed names are available; any variable of the file can be taken, `vars` included.
  This is how to include one file twice:

  ```yaml
  - use: ../users/create.yaml
  - name: second user
    use: ../users/create.yaml
    capture: { secondUserId: userId, secondUserEmail: email }
  ```
- **Variables are isolated:** the included file sees the config, its own `vars` and `with`, but not the variables of the test; pass those through `with`.
  A `with` key missing from the file's `vars` and `params` is a load error.
- **Cleanup:** `always` steps of an included file run at the very end of the test, even if it failed;
  the last file included is cleaned up first. Until then the data can be used.
- **Building blocks:** an included file also runs as a test of its own. To avoid that, start the file or folder name with `_`
  (`_shared/user.yaml`). List required parameters in `params`:

  ```yaml
  # tests/_shared/post.yaml
  params: [userId]                   # use without with.userId is a load error
  vars: { title: My first post }
  steps: [...]
  ```
- A `use` step may only contain `name`, `use`, `with`, `capture`, `always`.

## Scripts: preparing data (`exec`)

Instead of an HTTP request, a step can run a command, for example a Python script that creates test data,
fetches a token or cleans up the database. Whatever the script prints to **stdout as JSON** is checked with `expect.body`
and saved with `capture`, just like an HTTP response body.

```yaml
steps:
  - name: create user in DB
    exec:
      cmd: [python3, scripts/create_user.py, --email, "${email}"]   # list: no shell
      env: { DB_URL: "${env.DB_URL}" }      # extra environment variables
      stdin: { role: admin }                # object -> JSON on stdin, string -> as is
      timeout: 30s                          # default 60s
      # dir: scripts                        # working directory (default: where iexpect was started)
    expect:
      exitCode: 0                           # default 0, can be omitted
      maxTime: 5s
      body:
        id: { $type: integer }
    capture:
      userId: id                            # available afterwards as ${userId}

  - name: login
    request: { method: POST, path: /login, body: { email: "${email}" } }
    expect: { status: 200 }

  - name: delete user
    always: true                            # runs even if the steps above failed
    exec:
      cmd: python3 scripts/delete_user.py ${userId}   # string: runs via sh -c
```

- **`cmd` as a list** passes arguments as is, without a shell: values with spaces, quotes and `$` are safe.
  **As a string** it runs via `sh -c` (you can use `|`, `&&`, `>`), but substituted `${...}` values reach the shell unescaped.
- **Exit code** other than 0 (or other than `expect.exitCode`) fails the step. When a step fails, the report shows the script's
  stdout and stderr, so write debug messages to stderr.
- **Script environment:** the process variables (in Docker, those from `.env`) plus `IEXPECT_BASE_URL`, `IEXPECT_RUN_ID`, `IEXPECT_SEED` and `exec.env`.
- **Timeout** kills the script together with its child processes.
- **`always: true`** works for any step, HTTP included: handy for cleanup.
- An exec step's `expect` has no `status` or `headers`; an HTTP step has no `exitCode`.

## Database: checking records (`sql`)

After an API call you can check that the database holds exactly what it should. The connection is described in `iexpect.yaml`
(PostgreSQL, MySQL/MariaDB and MS SQL Server are supported):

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

| database | `driver` | `dsn` | parameters in `query` |
|---|---|---|---|
| PostgreSQL | `postgres` (default) | `postgres://user:pass@host:5432/app?sslmode=disable` | `$1`, `$2` |
| MySQL, MariaDB | `mysql` | `user:pass@tcp(host:3306)/app` | `?`, `?` |
| MS SQL Server | `mssql` | `sqlserver://user:pass@host:1433?database=app` | `@p1`, `@p2` |

An `sql` step runs a query instead of a `request`. The result is checked with `expect.body` and saved with `capture`,
just like an API response. Result document: `{ "rows": [...], "count": N, "row": <first row or null> }`.

```yaml
steps:
  - name: create user
    request: { method: POST, path: /users, body: { email: "${email}" } }
    expect: { status: 201 }
    capture: { userId: data.id }

  - name: user saved in DB
    sql:
      db: main                    # can be omitted if there is only one database
      query: SELECT id, email, status, balance, meta, created_at FROM users WHERE id = $1
      args: ["${userId}"]         # query parameters (syntax depends on the database, see the table): no SQL injection
      # timeout: 5s               # default: the general timeout
    retry: { timeout: 10s, interval: 500ms }   # wait if the write is asynchronous
    expect:
      body:
        count: 1
        row.email: ${email}
        row.status: active
        row.balance: 0            # NUMERIC comes back as a number
        row.meta.plan: free       # JSON/JSONB as an object
        row.created_at: { $regex: "^2\\d{3}-" }   # time as an RFC3339 string
    capture: { createdAt: row.created_at }

  - name: cleanup
    always: true
    sql: { query: "DELETE FROM users WHERE id = $1", args: ["${userId}"] }
```

- Database values are converted to JSON-like types: numbers (NUMERIC included) become numbers, JSON/JSONB become objects,
  `timestamp` becomes an RFC3339 string, `date` becomes `2006-01-02`, NULL becomes `null`.
- `args` are passed as query parameters. `${...}` directly inside `query` also works, but without escaping.
- You can modify data too (setup, cleanup): INSERT/UPDATE/DELETE. With `RETURNING`, the returned rows are available in `rows`.
- If `query` holds several statements separated by `;`, `rows` gets the first result that has columns, and an error in any statement fails the step.
- **MySQL:** `BOOLEAN` is a `TINYINT`, so it comes back as `1`/`0`. There is no `RETURNING`; to get the id of a new row,
  add `?multiStatements=true&interpolateParams=true` to the `dsn` and write `INSERT …; SELECT LAST_INSERT_ID() AS id` as one
  query (a separate step will not do: it may use another connection).
- **MariaDB:** same driver (`mysql`), but `JSON` comes back as a string: in MariaDB it is an alias for `LONGTEXT`.
- **MS SQL:** instead of `RETURNING`, use `INSERT … OUTPUT inserted.id VALUES …`. `BIT` comes back as `true`/`false`,
  `UNIQUEIDENTIFIER` as a lowercase string, JSON stored in `NVARCHAR` as a string. Name computed columns:
  `COUNT(*) AS n`. If the server has a self-signed certificate, add `&TrustServerCertificate=true` to the `dsn`.
- The connection is opened on the first sql step and shared by all files of the run.
- When a step fails, the report shows `args:` and `result:`: what actually came back from the database.

## Retrying a step (`retry`)

If a record or a status does not appear right away (queues, workers), a step can be retried until its checks pass:

```yaml
- name: order is paid
  request: { method: GET, path: "/orders/${orderId}" }
  retry: { timeout: 30s, interval: 1s }    # interval defaults to 500ms
  expect: { body: { data.status: paid } }
```

- Works for any step: `request`, `sql`, `exec`. `capture` is taken from the successful attempt.
- If the checks still fail when `timeout` runs out, the report shows the last attempt's error and the number of attempts.
- For steps that create something (POST), retry repeats the request itself. Use it for checks (GET, SELECT).

## Checks (`expect.body`)

The key is a path in the response, the value is the expectation.

**Paths:** `data.items.0.name`, `data.items[0].name`, `data.items.-1` (last item), `$` is the whole response.

**A plain value** is compared for equality (objects and arrays as a whole):

```yaml
data.name: Food
data: { id: "${id}", name: Food }
```

**Operators** are an object whose keys all start with `$`. They can be combined and nested:

| operator | example | meaning |
|---|---|---|
| `$eq` / `$ne` | `{ $ne: 0 }` | equal / not equal |
| `$exists` | `{ $exists: false }` | field present / absent (`null` counts as present) |
| `$type` | `{ $type: integer }` | `string number integer boolean object array null` |
| `$count` / `$len` | `{ $count: { $gte: 1 } }` | length of an array/object/string |
| `$gt $gte $lt $lte` | `{ $gt: 0, $lt: 100 }` | compare numbers or strings |
| `$contains` | `{ $contains: required }` | substring / array element / object key |
| `$regex` | `{ $regex: "^\\d{6}$" }` | regular expression (Go RE2) |
| `$oneOf` | `{ $oneOf: [new, active] }` | one of the values |
| `$empty` | `{ $empty: true }` | empty (`[]`, `{}`, `""`) |
| `$not` | `{ $not: { $regex: "^\\d" } }` | negation |
| `$each` | see below | for every array element |

```yaml
data:
  $each: { $type: object }            # expectation for each element
items:
  $each:                              # paths inside each element
    id: { $type: string }
    price: { $gt: 0 }
```

Headers (`expect.headers`) are checked the same way; a header value is always a string.

## Variables

```
${id}                  variable (vars, capture, config, -var)
${p.lastName}          field of an object variable
${env.TOKEN}           OS environment variable
${env.PORT:-8080}      default value
${fake.phone(kg)}      generator
${run.id}  ${run.seed} id and seed of the current run
$${literal}            escaping -> "${literal}"
```

If the whole string is a single `${...}`, the value is substituted **with its own type** (`count: ${n}` stays a number). Inside text it becomes a string.

`vars` may reference each other in any order. A generator in `vars` is evaluated **once**, so the value is the same in every step and what was sent can be compared with the response. A generator directly in `body` gives a new value every time it is used.

## Test data generators

| generator | example result |
|---|---|
| `uuid` | `3f2c…-4…` (v4) |
| `now`, `now(unix)`, `now(2006-01-02)` | current time |
| `fake.int(1,100)` | `42` (a number) |
| `fake.digits(6)` | `"004215"` |
| `fake.string(8)` | `"kqzmwpra"` |
| `fake.pick(new,active)` | one of the options |
| `fake.bool` | `true` |
| `fake.email`, `fake.email(company.kg)` | `test.abcdefgh@example.com` |
| `fake.phone(kg)` | `+996555123456` |
| `fake.phone(ru)` / `fake.phone(kz)` | `+79161234567` / `+77071234567` |
| `fake.phone(0555 ## ## ##)` | mask, `#` is a digit |
| `fake.card(visa)` | `4111 11…`: 16 digits, passes the **Luhn** check |
| `fake.card(mc)`, `fake.card(mir)`, `fake.card(elcard)` | test BINs |
| `fake.card(9417,16)` | custom BIN and length |
| `fake.cardExpiry`, `fake.cvv` | `07/29`, `123` |
| `fake.fio(ru)`, `fake.fio(kg,f)` | `Иванова Анна Сергеевна` (full name with matching gender) |
| `fake.firstName(kg,m)`, `fake.lastName(ru)`, `fake.middleName(ru,f)` | parts of a full name |
| `fake.person(kg)` | object `{firstName, lastName, middleName, fullName, gender}` |
| `fake.birthDate(18,60)` | `1990-04-12` (age 18–60) |
| `fake.kgInn(m)` | Kyrgyz personal ID (PIN): gender + birth date + 5 digits |

> Check the `elcard` BIN and the `kgInn` format against your system's requirements. A custom BIN is passed as digits: `fake.card(941700)`.

**Reproducibility.** All generators are driven by `-seed`. The seed is printed at the end of a run; run again with the same `-seed` to get the same data.

**Uniqueness.** If the database has unique fields, mix in the run id: `email: test+${run.id}.${fake.string(4)}@example.com`.

## Config `iexpect.yaml`

```yaml
defaultEnv: local
timeout: 10s
headers:                       # added to every request
  Accept: application/json
vars:                          # available in every file (a file can override them)
  tag: autotest-${run.id}
envs:
  local:
    baseUrl: http://host.docker.internal:8080
  staging:
    baseUrl: https://staging.example.kg
    headers:
      Authorization: Bearer ${env.STAGING_TOKEN}
databases:                     # for sql steps
  main:
    driver: postgres           # or mysql, mssql
    dsn: postgres://app:${env.DB_PASSWORD}@host.docker.internal:5432/app?sslmode=disable
```

```bash
make test ENV=staging     # STAGING_TOKEN comes from .env
```
