#!/bin/bash

# 定义文件路径
pub_dns="pub_ip.txt"
output_file="known_hosts"

# SSH 选项
ssh_options="-o StrictHostKeyChecking=no"

# 定义 PEM 文件路径
pem_file="mykey.pem"

# 清空输出文件
> "$output_file"

# IP 地址正则表达式
ip_regex="^([0-9]{1,3}\.){3}[0-9]{1,3}$"

# 初始化 IP 计数器
ip_count=0

# 遍历 pub_ip.txt 文件的每一行
while read -r line; do
    # 检查该行是否为有效的 IP 地址
    if [[ $line =~ $ip_regex ]]; then
        echo "Connecting to $line..."
        ssh-keyscan -H "$line" >> "$output_file" &
        echo "done"
        ((ip_count++))
    else
        echo "Skipping non-IP line: $line"
    fi
done < "$pub_dns"

# 等待所有后台进程完成
wait

# 检查 known_hosts 文件中的 key 数量
key_count=$(wc -l < "$output_file")

# 验证 key 的数量是否等于 IP 数量的三倍
if (( key_count == ip_count * 3 )); then
    echo "All known_hosts have saved correctly to $output_file. Total keys: $key_count"
else
    echo "Error: The number of keys in $output_file ($key_count) does not match the expected count ($((ip_count * 3)))."
fi

