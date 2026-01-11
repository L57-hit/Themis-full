#!/bin/bash

# ================= 配置区域 =================

# 1. 设置要测试的 max_async 参数列表
ASYNC_VALUES=(2 4 6 8 10 12 15 20 25 30 40 50)

# 2. 配置文件路径
CONFIG_FILE="group_vars/clients.yml"

# 3. 结果输出文件 (确保这里的文件名与 stop_exp.sh 中写入的文件名一致)
RESULTS_FILE="results.txt"


# 4. 设置起始 Run ID (从命令行参数读取，如果没有则默认为 1)
if [ -n "$1" ]; then
    CURRENT_ID=$1
    echo "Custom Start: Run ID will start from $CURRENT_ID"
else
    CURRENT_ID=1
    echo "Default Start: Run ID will start from 1"
fi

# ===========================================

# 检查配置文件
if [ ! -f "$CONFIG_FILE" ]; then
    echo "Error: Configuration file $CONFIG_FILE not found!"
    exit 1
fi

echo "=== Starting Automated Experiments ==="
echo "Results will be appended to: $RESULTS_FILE"

# 如果结果文件不存在，可以先创建一个表头（可选）
if [ ! -f "$RESULTS_FILE" ]; then
    echo "Experiment_ID, max_async, Output..." > "$RESULTS_FILE"
fi

# 开始循环
for val in "${ASYNC_VALUES[@]}"; do
    echo ""
    echo ">>> [Experiment #$CURRENT_ID] max_async = $val"
    
    # ---------------------------------------------------------
    # 1. 修改配置文件
    # ---------------------------------------------------------
    echo "    -> Updating config: max_async = $val"
    if grep -q "max_async:" "$CONFIG_FILE"; then
        # Linux sed 语法
        sed -i "s/^max_async:.*/max_async: $val/" "$CONFIG_FILE"
    else
        echo "Error: 'max_async' not found in $CONFIG_FILE"
        exit 1
    fi

    # ---------------------------------------------------------
    # 2. 启动实验
    # ---------------------------------------------------------
    echo "    -> Starting run $CURRENT_ID ..."
    ./new_run.sh "$CURRENT_ID"
    
    if [ $? -ne 0 ]; then
        echo "Error: Startup failed."
        exit 1
    fi

    # ---------------------------------------------------------
    # 3. 等待稳定
    # ---------------------------------------------------------
    echo "    -> Waiting 20s..."
    sleep 20

    # ---------------------------------------------------------
    # 4. 记录参数到结果文件 (关键步骤)
    # ---------------------------------------------------------
    # 在 stop_exp.sh 写入性能数据之前，先写入本次的参数分割线
    echo "--------------------------------------------------" >> "$RESULTS_FILE"
    echo "[Run $CURRENT_ID] Configuration: max_async = $val" >> "$RESULTS_FILE"
    
    # 如果您希望格式更像 CSV 方便解析，可以用下面这种格式（把上面两行注释掉）:
    # echo -n "$val, " >> "$RESULTS_FILE" 
    # (前提是 stop_exp.sh 输出的是纯数字且不换行，否则这行可能不太好配合)

    # ---------------------------------------------------------
    # 5. 停止实验并收集结果
    # ---------------------------------------------------------
    echo "    -> Stopping & Collecting results..."
    # 假设 stop_exp.sh 内部会将吞吐量/延迟数据追加(>>)到 results.txt 文件中
    ./stop_exp.sh "$CURRENT_ID"

    # ---------------------------------------------------------
    # 6. ID 自增
    # ---------------------------------------------------------
    CURRENT_ID=$((CURRENT_ID + 1))
    
    echo ">>> Completed."
done

echo ""
echo "=== All Done! Check $RESULTS_FILE for details. ==="
