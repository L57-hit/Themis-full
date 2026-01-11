#!/bin/bash

PATTERNS="cli[0-9]* run[0-9]*"

echo "Cleaning up potential experiment directories..."

# 直接执行删除，不问是否存在
# rm 会自动处理：存在的删掉，不存在的忽略
rm -rf $PATTERNS

echo "Cleanup complete."
