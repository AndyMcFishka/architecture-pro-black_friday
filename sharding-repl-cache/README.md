# Задание 4. Кеширование

[Схема стенда](../diagrams/03-cache.drawio) · два шарда MongoDB по три узла · Redis · API

## Запуск

Из корня репозитория перейдите в каталог проекта.

```bash
cd sharding-repl-cache
```

Если порт 8080 занят API задания 3, остановите его.

```bash
docker compose -f ../mongo-sharding-repl/compose.yaml stop pymongo-api
```

Запустите стенд.

```bash
docker compose up -d
```

Настройте репликацию и шардирование, загрузите 1000 документов в `somedb.helloDoc`.

```bash
./scripts/mongo-init.sh
```

## Проверка

Должны работать все 13 сервисов, Redis должен иметь статус `healthy`.

```bash
docker compose ps
```

В [ответе API](http://localhost:8080/) проверьте `cache_enabled: true`, по три узла в `replicas_per_shard` и распределение 1000 документов по двум шардам в `collections.helloDoc`.

```bash
curl -fsS http://localhost:8080/
```

При пустом кеше первый запрос занимает около секунды. Повторные запросы в течение 60 секунд должны занимать менее 0,1 с каждый.

```bash
for i in 1 2 3 4 5; do
  curl -fsS -o /dev/null -w '%{http_code} %{time_total} s\n' http://localhost:8080/helloDoc/users
done
```

Проверьте наличие ключа в Redis до истечения 60 секунд.

```bash
docker compose exec -T redis redis-cli --scan --pattern 'api:cache*'
```

После добавления пользователя список обновится при следующем чтении после истечения срока кеша. Список ограничен 1000 записями.

## Проверка отказа Redis

Остановите Redis на работающем стенде.

```bash
docker compose stop redis
```

API должен вернуть HTTP 200 и прочитать данные из MongoDB. Флаг `cache_enabled` показывает настройку кеширования и остаётся включённым.

```bash
curl -fsS -o /dev/null -w '%{http_code} %{time_total} s\n' http://localhost:8080/helloDoc/users
```

Запустите Redis и повторите серию запросов. Кеш снова заполнится без перезапуска API.

```bash
docker compose start redis
```

## Остановка с сохранением данных MongoDB

```bash
docker compose down
```
