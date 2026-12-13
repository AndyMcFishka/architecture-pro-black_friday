#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

mongo_eval() {
  docker compose exec -T "$1" mongosh --quiet --port "$2" --eval "$3"
}

wait_for_mongo() {
  echo "Ожидаем $1"
  for attempt in {1..60}; do
    if mongo_eval "$1" "$2" "if (!($3)) quit(1)" >/dev/null 2>&1; then
      return
    fi
    sleep 1
  done
  echo "Сервис $1 не готов. Проверьте docker compose logs $1" >&2
  exit 1
}

for node in configSrv-1 configSrv-2 configSrv-3; do
  wait_for_mongo "$node" 27019 'db.hello().ok'
done

echo "Инициализация cfgRS"
mongo_eval configSrv-1 27019 '
  if (!db.getSiblingDB("local").system.replset.findOne()) {
    rs.initiate({
      _id: "cfgRS",
      configsvr: true,
      members: [
        { _id: 0, host: "configSrv-1:27019" },
        { _id: 1, host: "configSrv-2:27019" },
        { _id: 2, host: "configSrv-3:27019" }
      ]
    })
  }'
wait_for_mongo configSrv-1 27019 'db.hello().primary'

for i in 1 2; do
  for j in 1 2 3; do
    wait_for_mongo "shard$i-$j" 27018 'db.hello().ok'
  done

  node="shard$i-1"
  echo "Инициализация rs$i"
  mongo_eval "$node" 27018 "
    if (!db.getSiblingDB('local').system.replset.findOne()) {
      rs.initiate({
        _id: 'rs$i',
        members: [
          { _id: 0, host: 'shard$i-1:27018' },
          { _id: 1, host: 'shard$i-2:27018' },
          { _id: 2, host: 'shard$i-3:27018' }
        ]
      })
    }"
  wait_for_mongo "$node" 27018 '(() => {
    const members = rs.status().members
    return members.every(m => m.health === 1) &&
      members.filter(m => m.stateStr === "PRIMARY").length === 1 &&
      members.filter(m => m.stateStr === "SECONDARY").length === 2
  })()'
done

wait_for_mongo mongos-1 27017 'db.hello().msg === "isdbgrid"'
wait_for_mongo mongos-2 27017 'db.hello().msg === "isdbgrid"'

echo "Подключение шардов и заполнение somedb.helloDoc"
mongo_eval mongos-1 27017 '
  const config = db.getSiblingDB("config")
  if (!config.shards.findOne({_id: "rs1"})) sh.addShard("rs1/shard1-1:27018,shard1-2:27018,shard1-3:27018")
  if (!config.shards.findOne({_id: "rs2"})) sh.addShard("rs2/shard2-1:27018,shard2-2:27018,shard2-3:27018")

  if (!config.collections.findOne({_id: "somedb.helloDoc"})) {
    sh.shardCollection("somedb.helloDoc", {_id: "hashed"})
  }

  const docs = db.getSiblingDB("somedb").helloDoc
  const names = new Set(docs.distinct("name"))
  const missing = []
  for (let i = 0; i < 1000; i++) {
    const name = "ly" + i
    if (!names.has(name)) missing.push({age: i, name})
  }
  if (missing.length) docs.insertMany(missing)
  print("Документов в somedb.helloDoc", docs.countDocuments({}))'
