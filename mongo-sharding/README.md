# Задание 2. Шардирование MongoDB

[Схема кластера](../diagrams/01-sharding.drawio) · `somedb.helloDoc` · ключ `{ _id: "hashed" }`

## Запуск

Из корня репозитория

```bash
cd mongo-sharding
```

```bash
docker compose up -d
```

Настраиваем шардирование и загружаем 1000 документов.

```bash
./scripts/mongo-init.sh
```

## Проверка

```bash
docker compose ps
```

В [API](http://localhost:8080/) проверяем `collections.helloDoc`. На обоих шардах должны быть данные, в сумме 1000 документов.

Сверяем счётчики с MongoDB.

```bash
docker compose exec -T shard1-1 mongosh somedb --port 27018 --quiet --eval 'db.helloDoc.countDocuments({})'
```

```bash
docker compose exec -T shard2-1 mongosh somedb --port 27018 --quiet --eval 'db.helloDoc.countDocuments({})'
```

## Остановка

```bash
docker compose down
```

С удалением данных

```bash
docker compose down -v
```
