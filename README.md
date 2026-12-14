# Мобильный мир. Спринт 4

**[Итоговая схема архитектуры](diagrams/05-cdn.drawio)**

[Задания 7–10. Архитектурные решения по MongoDB и Cassandra](architecture.md)

Для проверки заданий 2, 3 и 4 запустите [sharding-repl-cache](sharding-repl-cache/). В стенде один экземпляр API, Redis и кластер MongoDB. Балансировка, Consul и CDN показаны только на схемах. Корневой `compose.yaml` запускает исходный проект.

| Задание | Решение |
|---|---|
| 1. Планирование | [Шардирование](diagrams/01-sharding.drawio), [Репликация](diagrams/02-replication.drawio), [Кеширование](diagrams/03-cache.drawio) |
| 2. Шардирование | [mongo-sharding](mongo-sharding/) |
| 3. Репликация | [mongo-sharding-repl](mongo-sharding-repl/) |
| 4. Кеширование | [sharding-repl-cache](sharding-repl-cache/) |
| 5. Service Discovery и балансировка | [Traefik и Consul](diagrams/04-service-discovery.drawio) |
| 6. CDN | [Итоговая схема](diagrams/05-cdn.drawio) |

## Запуск

Нужны Docker с Compose v2 и поддержкой `linux/amd64`, Bash, curl, свободный порт 8080, минимум 2 CPU и 4 ГБ памяти.

Из корня репозитория перейдите в каталог стенда. Все дальнейшие команды выполняйте в нём.

```bash
cd sharding-repl-cache
```

```bash
docker compose up -d
```

Скрипт настраивает репликацию и шардирование, затем загружает 1000 документов в `somedb.helloDoc`. При повторном запуске он добавляет только недостающие тестовые записи.

```bash
./scripts/mongo-init.sh
```

## Проверка

Должны работать все 13 сервисов, у Redis статус `healthy`.

```bash
docker compose ps
```

Откройте [API](http://localhost:8080/) в браузере или запросите JSON через curl.

```bash
curl -fsS http://localhost:8080/
```

На чистом стенде ожидаются следующие значения.

| Поле | Значение |
|---|---|
| `status` | `OK` |
| `mongo_topology_type` | `Sharded` |
| `collections.helloDoc.documents_count` | 1000 |
| `collections.helloDoc.documents_per_shard` | На обоих шардах есть документы, в сумме 1000 |
| `replicas_per_shard` | По 3 узла в `rs1` и `rs2`, включая PRIMARY |
| `cache_enabled` | `true` |

### MongoDB

Проверьте ключ шардирования `{ _id: "hashed" }` и сравните число документов на каждом шарде с ответом API.

```bash
docker compose exec -T mongos-1 mongosh somedb --quiet --eval '
  printjson(db.getSiblingDB("config").collections.findOne({_id: "somedb.helloDoc"}).key)
  db.helloDoc.getShardDistribution()'
```

В каждой группе репликации должен быть один PRIMARY и два SECONDARY. У всех узлов `health = 1`.

```bash
for node in configSrv-1:27019 shard1-1:27018 shard2-1:27018; do
  docker compose exec -T "${node%:*}" mongosh --port "${node#*:}" --quiet --eval 'rs.status().members.map(m => [m.name, m.stateStr, m.health])'
done
```

### Redis

При пустом кеше первый запрос занимает около секунды. В течение следующих 60 секунд каждый повторный запрос должен занимать менее 0,1 с. Все запросы должны вернуть HTTP 200.

```bash
for i in 1 2 3 4 5; do
  curl -fsS -o /dev/null -w '%{http_code} %{time_total} s\n' http://localhost:8080/helloDoc/users
done
```

До истечения 60 секунд проверьте, что в Redis появился ключ.

```bash
docker compose exec -T redis redis-cli --scan --pattern 'api:cache*'
```

## Остановка с сохранением данных MongoDB

```bash
docker compose down
```
