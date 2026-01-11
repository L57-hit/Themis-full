#!/bin/bash

# ================= 配置区域 =================
# 1. 定义 Block Size 列表 (根据你的要求)
BLOCK_SIZES=(5 10 25 50 100 200 400 800)

# 2. 定义 Replica Count 列表 (在此处添加你有的数值，例如: 5 7)
REPLICAS=(21)

# 3. 定义 Client Count 列表 (在此处添加你有的数值，例如: 4 8)
CLIENTS=(8)

# 4. 数据文件所在的文件夹 (如果是当前目录则留空或填 .)
# 如果文件在 split_results 文件夹里，请改成: DIR="split_results"
DIR="."
# ===========================================

# 开始循环
for rc in "${REPLICAS[@]}"; do
    for cc in "${CLIENTS[@]}"; do
        for bs in "${BLOCK_SIZES[@]}"; do
            
            # 构造文件名
            # 格式: results_BS<bs>_RC<rc>_CC<cc>.csv
            FILENAME="results_BS${bs}_RC${rc}_CC${cc}.csv"
            
            # 拼接完整路径
            FILEPATH="${DIR}/${FILENAME}"

            # 检查文件是否存在，存在才运行 Python 脚本
            if [ -f "$FILEPATH" ]; then
                echo "----------------------------------------"
                echo "正在处理: $FILENAME"
                
                # 执行 Python 画图脚本
                python3 plot_results.py "$FILEPATH"
                
            else
                # (可选) 如果文件不存在，打印提示
                # echo "跳过: $FILENAME (文件未找到)"
                :
            fi
        done
    done
done

echo "----------------------------------------"
echo "✅ 所有任务执行完毕！"
