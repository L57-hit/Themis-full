#!/bin/bash

# 检查是否输入了数字参数
if [ -z "$1" ]; then
    echo "Usage: $0 <id>"
    echo "Example: $0 1"
    exit 1
fi

# 获取输入的数字
i=$1

echo "=== Starting Replica Group: run${i} ==="
./run.sh new "run${i}"

echo "=== Waiting for 5 seconds for replicas to settle down... ==="
sleep 5

echo "=== Starting Client Group: cli${i} ==="
./run_cli.sh new "cli${i}"

echo "=== Done! run${i} and cli${i} started. ==="
