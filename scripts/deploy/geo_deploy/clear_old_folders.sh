#!/bin/bash

# ================= 配置部分 =================
HOSTS_FILE="replicas.txt"       # IP 列表文件
PRIVATE_KEY="./lty57.pem"       # <--- 必须指定你的私钥文件路径！
REMOTE_USER="ubuntu"            # <--- AWS 默认用户通常是 ubuntu，而不是 lty
TARGET_DIR="/home/ubuntu/testbed" # <--- 注意：通常是在 ubuntu 的家目录下
# ===========================================

# 检查私钥权限 (防止权限太开放导致 SSH 报错)
chmod 600 "$PRIVATE_KEY" 2>/dev/null

# 检查IP文件是否存在
if [ ! -f "$HOSTS_FILE" ]; then
    echo "错误: 找不到文件 '$HOSTS_FILE'"
    exit 1
fi

echo "开始清理目标节点..."

# 读取 IP
while read -r ip _; do
    # 跳过空行或注释行
    [[ -z "$ip" || "$ip" =~ ^# ]] && continue

    echo -n "正在清理节点: $ip ... "
    
    # 执行 SSH 命令
    # 核心修改：加入了 -i "$PRIVATE_KEY"
    ssh -n -i "$PRIVATE_KEY" \
        -o ConnectTimeout=5 \
        -o StrictHostKeyChecking=no \
        "$REMOTE_USER@$ip" "rm -rf ${TARGET_DIR:?}/*"

    if [ $? -eq 0 ]; then
        echo "✅ 完成"
    else
        echo "❌ 失败 (请检查用户名或密钥)"
    fi

done < "$HOSTS_FILE"

echo "所有节点处理完毕。"
