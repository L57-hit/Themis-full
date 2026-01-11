#!/bin/bash

# ================= 配置区 =================
# 1. 你想在 AWS 里叫什么名字 (对应你 Python 代码里的 key_name)
KEY_NAME="lty57"

# 2. 本地公钥文件的路径 (必须是 .pub 结尾的文件!)
# 如果你的公钥在其他地方，请修改这里，例如: ~/.ssh/lty57.pub
PUB_KEY_PATH="./lty57.pub" 
# ==========================================

# 检查公钥文件是否存在
if [ ! -f "$PUB_KEY_PATH" ]; then
    echo "❌ 错误: 找不到公钥文件: $PUB_KEY_PATH"
    exit 1
fi

echo "正在获取所有可用区域列表..."
# 获取所有区域 (如果你只想导入特定几个，可以将下面这行换成 list="us-east-1 ap-northeast-2 ...")
REGIONS=$(aws ec2 describe-regions --query "Regions[].RegionName" --output text)

for region in $REGIONS; do
    echo -n "正在处理 $region ... "
    
    # 尝试导入
    # 使用 fileb:// 前缀是 AWS CLI 读取二进制/Blob 文件的标准方式
    OUTPUT=$(aws ec2 import-key-pair \
        --region "$region" \
        --key-name "$KEY_NAME" \
        --public-key-material "fileb://$PUB_KEY_PATH" 2>&1)
    
    if [ $? -eq 0 ]; then
        echo "✅ 成功导入"
    else
        # 检查是不是因为名字重复 (Duplicate)
        if echo "$OUTPUT" | grep -q "InvalidKeyPair.Duplicate"; then
            echo "⚠️  已存在 (跳过)"
        else
            echo "❌ 失败: $OUTPUT"
        fi
    fi
done

echo "全部完成。"
