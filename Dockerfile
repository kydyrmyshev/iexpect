# Образ с готовым бинарником iexpect и Python для скриптов подготовки (exec-шаги).
# Архитектура выбирается автоматически (amd64 / arm64).
FROM python:3.13-alpine

ARG TARGETARCH=amd64

# Python-зависимости для scripts/. После правки requirements.txt: make image
COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir --root-user-action=ignore --disable-pip-version-check -r /tmp/requirements.txt

COPY bin/iexpect-linux-${TARGETARCH} /usr/local/bin/iexpect

# Контейнер запускается от вашего UID: без своего HOME и без __pycache__ в проекте.
ENV HOME=/tmp \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Сюда монтируется папка проекта (тесты, скрипты, iexpect.yaml, out/).
WORKDIR /work

ENTRYPOINT ["iexpect"]
CMD ["run", "tests/"]
