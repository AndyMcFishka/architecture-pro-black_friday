# Задание 3. Репликация MongoDB

[Схема кластера](../diagrams/02-replication.drawio) · `somedb.helloDoc` · ключ `{ _id: "hashed" }`

## Запуск

Из корня репозитория

```bash
cd mongo-sharding-repl
```

Если порт 8080 занят стендом задания 2, остановите его API.

```bash
docker compose -f ../mongo-sharding/compose.yaml stop pymongo-api
```

Запустите стенд.

```bash
docker compose up -d
```

Скрипт настраивает репликацию, дожидается одного PRIMARY и двух SECONDARY в каждом шарде, подключает шарды и загружает 1000 документов.

```bash
./scripts/mongo-init.sh
```

## Проверка

Должны работать все 12 сервисов.

```bash
docker compose ps
```

В [API](http://localhost:8080/) проверьте два поля.

- `collections.helloDoc` — на обоих шардах есть документы, в сумме 1000 при первом запуске.
- `replicas_per_shard` — по 3 настроенных узла в `rs1` и `rs2`, включая PRIMARY.

Проверьте роли и доступность узлов. В каждой группе ожидаются один PRIMARY и два SECONDARY, у всех `health = 1`.

```bash
docker compose exec -T shard1-1 mongosh --port 27018 --quiet --eval 'rs.status().members.map(m => [m.name, m.stateStr, m.health])'
```

```bash
docker compose exec -T shard2-1 mongosh --port 27018 --quiet --eval 'rs.status().members.map(m => [m.name, m.stateStr, m.health])'
```

## Остановка с сохранением данных

```bash
docker compose down
```
