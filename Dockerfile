# Готовый образ iexpect + ваши Python-пакеты из requirements.txt.
# Версия образа задаётся в Makefile (IEXPECT_VERSION), здесь менять ничего не нужно.
ARG IEXPECT_IMAGE=xpat23/iexpect
ARG IEXPECT_VERSION=latest
FROM ${IEXPECT_IMAGE}:${IEXPECT_VERSION}

COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir --root-user-action=ignore --disable-pip-version-check -r /tmp/requirements.txt
