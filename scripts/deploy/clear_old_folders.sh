#!/bin/bash

# 配置部分
HOSTS_FILE="replicas.txt"    # 对应你生成的那个双 IP 文件
TARGET_DIR="/home/lty/testbed"  # 要清空的目标文件夹
REMOTE_USER="lty"               # 远程用户名

# 检查IP文件是否存在
if [ ! -f "$HOSTS_FILE" ]; then
    echo "错误: 找不到文件 '$HOSTS_FILE'"
    exit 1
fi

echo "开始清理目标节点..."

# 修改这里：使用 read -r ip _ 
# ip 会获取第一个 IP，_ 会忽略后面重复的那个 IP
while read -r ip _; do
    # 跳过空行或注释行
    [[ -z "$ip" || "$ip" =~ ^# ]] && continue

    echo -n "正在清理节点: $ip ... "
    
    # 执行 SSH 命令
    # ${TARGET_DIR:?} 是一个安全保护，确保变量为空时不会运行 rm -rf /*
    ssh -n -o ConnectTimeout=5 -o StrictHostKeyChecking=no "$REMOTE_USER@$ip" "rm -rf ${TARGET_DIR:?}/*"

    if [ $? -eq 0 ]; then
        echo "✅ 完成"
    else
        echo "❌ 失败 (连接超时或权限不足)"
    fi

done < "$HOSTS_FILE"

echo "所有节点处理完毕。"
