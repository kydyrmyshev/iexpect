# Образ с готовым бинарником iexpect. Ничего не компилирует — берёт bin/.
# Архитектура выбирается автоматически (amd64 / arm64).
FROM alpine:3.22

ARG TARGETARCH=amd64

# В alpine уже есть корневые сертификаты (ca-certificates-bundle) — https работает.
COPY bin/iexpect-linux-${TARGETARCH} /usr/local/bin/iexpect

# Сюда монтируется папка проекта (тесты, iexpect.yaml, out/).
WORKDIR /work

ENTRYPOINT ["iexpect"]
CMD ["run", "tests/"]
