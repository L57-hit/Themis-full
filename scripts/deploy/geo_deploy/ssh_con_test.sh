#!/bin/bash

# ================= 配置 =================
PRIVATE_KEY="./lty57.pem" 
IP_LIST="pub_ip.txt"
USER="ubuntu"
# =======================================

if [ ! -f "$PRIVATE_KEY" ]; then
    echo "❌ 错误：私钥文件不存在：$PRIVATE_KEY"
    exit 1
fi
chmod 600 "$PRIVATE_KEY" 2>/dev/null

if [ ! -f "$IP_LIST" ]; then
    echo "❌ 错误：IP 列表文件不存在：$IP_LIST"
    exit 1
fi

echo "开始批量测试 SSH 连接..."
echo "----------------------------------------"

# 提取 IP 并循环
grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' "$IP_LIST" | while read -r ip; do
    
    echo -n "正在测试 $ip ... "

    # =======================================================
    # 核心修复：添加了 -n 参数
    # -n : 防止 SSH 读取标准输入，避免打断外层的 while 循环
    # =======================================================
    ssh -n -i "$PRIVATE_KEY" \
        -o ConnectTimeout=5 \
        -o StrictHostKeyChecking=no \
        -o UserKnownHostsFile=/dev/null \
        "$USER@$ip" "uptime" > /dev/null 2>&1

    if [ $? -eq 0 ]; then
        echo "✅ 连接成功"
    else
        echo "❌ 连接失败"
    fi

done

echo "----------------------------------------"
echo "测试完成。"
