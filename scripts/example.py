#!/usr/bin/env python3
"""Пример скрипта для exec-шагов iexpect.

Правила простые:
  - что скрипт печатает в stdout как JSON, то тест проверяет (expect.body)
    и сохраняет в переменные (capture);
  - код выхода 0 — успех, любой другой — шаг упал (если не указан expect.exitCode);
  - всё, что нужно для отладки, пишите в stderr — его видно, когда шаг падает;
  - данные из теста приходят аргументами, через stdin (JSON) или env;
  - доступны IEXPECT_BASE_URL, IEXPECT_RUN_ID, IEXPECT_SEED и переменные из .env.

Команды:
  example.py pick-repo ORG   выбрать последний обновлённый репозиторий организации
  example.py cleanup         прочитать JSON из stdin и «убрать» тестовые данные
"""
import json
import os
import sys
import urllib.request


def pick_repo(org: str) -> dict:
    url = f"https://api.github.com/orgs/{org}/repos?sort=pushed&per_page=1"
    req = urllib.request.Request(url, headers={"Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=10) as resp:
        repos = json.load(resp)
    if not repos:
        sys.exit(f"у организации {org} нет публичных репозиториев")
    repo = repos[0]
    return {"full_name": repo["full_name"], "name": repo["name"], "run_id": os.environ.get("IEXPECT_RUN_ID")}


def cleanup() -> dict:
    data = json.load(sys.stdin)
    print(f"cleanup: {data}", file=sys.stderr)  # отладка — в stderr
    # Здесь, например, удаление тестового пользователя из БД.
    return {"cleaned": True, "repo": data.get("repo")}


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    cmd = sys.argv[1]
    if cmd == "pick-repo" and len(sys.argv) == 3:
        result = pick_repo(sys.argv[2])
    elif cmd == "cleanup":
        result = cleanup()
    else:
        sys.exit(__doc__)
    json.dump(result, sys.stdout, ensure_ascii=False)


if __name__ == "__main__":
    main()
