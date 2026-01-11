#!/bin/bash

# 定义输出文件
output_file="pub_ip.txt"
> "$output_file"  # 清空输出文件内容

# 指定要查询的区域列表
regions="us-east-1 ap-northeast-2 ca-central-1 eu-west-2 us-west-2"

# 遍历每个指定的区域
for region in $regions; do
    # 获取当前区域中所有实例的公共IP地址
    ips=$(aws ec2 describe-instances --region "$region" \
          --query "Reservations[*].Instances[*].PublicIpAddress" \
          --output text | tr '\t' '\n' | grep -v "^$")

    # 仅当存在公共 IP 地址时写入文件
    if [ -n "$ips" ]; then
        echo "Region: $region" >> "$output_file"
        echo "$ips" >> "$output_file"
        echo "" >> "$output_file"  # 添加空行分隔
    fi
done

echo "Public IP addresses have been saved to $output_file."

