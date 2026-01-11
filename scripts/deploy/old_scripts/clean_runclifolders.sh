#!/bin/bash

# 定义要查找的文件夹模式
PATTERNS="cli[0-9]* run[0-9]*"

echo "=== Cleaning Up Experiment Directories ==="
echo "Searching for folders matching: $PATTERNS"
echo "------------------------------------------"

# 查找并列出符合条件的文件/文件夹
# 使用 ls -d 列出目录，2>/dev/null 屏蔽如果没有找到文件时的报错
TARGETS=$(ls -d $PATTERNS 2>/dev/null)

if [ -z "$TARGETS" ]; then
    echo "No matching directories found."
    echo "Nothing to clean."
    exit 0
fi

# 显示将要删除的列表
echo "The following directories/files will be DELETED:"
echo ""
echo "$TARGETS"
echo ""
echo "------------------------------------------"

# 请求用户确认
read -p "Are you sure you want to delete these files? (y/n): " confirm

if [[ "$confirm" == "y" || "$confirm" == "Y" ]]; then
    echo "Deleting..."
    # 执行删除
    rm -rf $TARGETS
    echo "Done. Cleanup complete."
else
    echo "Operation cancelled. No files were deleted."
fi

