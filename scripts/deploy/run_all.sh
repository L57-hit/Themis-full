#!/bin/bash

# ================= 配置区域 =================

# 1. 设置要测试的 block-size 参数列表 (外层循环)
BLOCK_SIZE_VALUES=(5 10 25 50 100 200 400 800)

# 2. 配置文件路径
CLIENT_CONFIG="group_vars/clients.yml"
GEN_CONFIG="hotstuff.gen.conf"

# 3. 【修改点】动态确定结果输出文件名
if [ ! -f "$GEN_CONFIG" ]; then
    echo "Error: Configuration file $GEN_CONFIG not found!"
    exit 1
fi

# 计算 "replica" 在配置文件中出现的次数
# grep -o 会把每个匹配项单独输出一行，wc -l 统计行数
REPLICA_COUNT=$(grep -o "replica" "$GEN_CONFIG" | wc -l)

# 去除可能存在的空白字符（以防万一）
REPLICA_COUNT=$(echo "$REPLICA_COUNT" | xargs)

# 定义动态结果文件名，例如 results_R4.txt
RESULTS_FILE="results_R${REPLICA_COUNT}.txt"
echo "Detected Replica Count: $REPLICA_COUNT"
echo "Target Output File: $RESULTS_FILE"

# 4. 设置起始 Run ID
if [ -n "$1" ]; then
    CURRENT_ID=$1
    echo "Custom Start: Run ID will start from $CURRENT_ID"
else
    CURRENT_ID=1
    echo "Default Start: Run ID will start from 1"
fi

# ===========================================

# 检查客户端配置文件是否存在
if [ ! -f "$CLIENT_CONFIG" ]; then
    echo "Error: Configuration file $CLIENT_CONFIG not found!"
    exit 1
fi

echo "=== Starting Automated Experiments (Dynamic Params) ==="
echo "Results will be appended to: $RESULTS_FILE"

# 如果结果文件不存在，创建表头
if [ ! -f "$RESULTS_FILE" ]; then
    echo "Experiment_ID, Block_Size, Max_Async, Output..." > "$RESULTS_FILE"
fi

# ================= 外层循环：遍历 block-size =================
for bsize in "${BLOCK_SIZE_VALUES[@]}"; do
    
    # ---------------------------------------------------------
    # 根据 block-size 动态设置 ASYNC_VALUES
    # ---------------------------------------------------------
    case $bsize in
        5)
            ASYNC_VALUES=(3 4 6 8 10)
            ;;
        10)
            ASYNC_VALUES=(5 7 10 12 14 16)
            ;;
        25)
            ASYNC_VALUES=(14 16 18 20 22 25 30 35 40)
            ;;
        50)
            ASYNC_VALUES=(25 27 30 32 35 38 40 45 50)
            ;;
        100)
            ASYNC_VALUES=(50 52 55 58 60 62 65 70 80 90 100)
            ;;
        200)
            ASYNC_VALUES=(100 105 110 115 120 125 130 150 180)
            ;;
        400)
            ASYNC_VALUES=(200 205 210 215 220 225 230 250 300)
            ;;
        800)
            ASYNC_VALUES=(400 405 410 415 420 425 430 450 500)
            ;;
        *)
            echo "Warning: No specific async values for block-size $bsize, using default."
            ASYNC_VALUES=(200)
            ;;
    esac

    echo ""
    echo "########################################################"
    echo "### Switching to Block Size: $bsize"
    echo "### Target Async Values: ${ASYNC_VALUES[*]}"
    echo "########################################################"

    # 修改 hotstuff.gen.conf 中的 block-size
    if grep -q "block-size" "$GEN_CONFIG"; then
        sed -i "s/^block-size.*/block-size = $bsize/" "$GEN_CONFIG"
        echo "    -> Updated $GEN_CONFIG: block-size = $bsize"
    else
        echo "Error: 'block-size' parameter not found in $GEN_CONFIG"
        exit 1
    fi

    # ================= 内层循环：遍历该组对应的 max_async =================
    for val in "${ASYNC_VALUES[@]}"; do
        echo ""
        echo ">>> [Experiment #$CURRENT_ID] block-size=$bsize, max_async=$val"
        
        # ---------------------------------------------------------
        # 1. 修改 clients.yml 配置文件
        # ---------------------------------------------------------
        echo "    -> Updating $CLIENT_CONFIG: max_async = $val"
        if grep -q "max_async:" "$CLIENT_CONFIG"; then
            sed -i "s/^max_async:.*/max_async: $val/" "$CLIENT_CONFIG"
        else
            echo "Error: 'max_async' not found in $CLIENT_CONFIG"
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
        echo "    -> Waiting 30s..."
        sleep 30

        # ---------------------------------------------------------
        # 4. 记录参数到结果文件 (使用动态文件名)
        # ---------------------------------------------------------
        echo "--------------------------------------------------" >> "$RESULTS_FILE"
        echo "[Run $CURRENT_ID] Config: block-size=$bsize, max_async=$val" >> "$RESULTS_FILE"

        # ---------------------------------------------------------
        # 5. 停止实验并收集结果
        # ---------------------------------------------------------
        echo "    -> Stopping & Collecting results..."
        ./stop_exp.sh "$CURRENT_ID"

        # ---------------------------------------------------------
        # 6. ID 自增
        # ---------------------------------------------------------
        CURRENT_ID=$((CURRENT_ID + 1))
        
        echo ">>> Completed Run $((CURRENT_ID - 1))."
    done
done

echo ""
echo "=== Experiments Completed! Data saved to $RESULTS_FILE ==="
echo ""

# ================= 【修改点】数据后处理 =================

echo ">>> Starting Data Processing..."

# 1. 运行 process_data.py
if [ -f "process_data.py" ]; then
    echo "Running process_data.py on $RESULTS_FILE ..."
    python3 process_data.py "$RESULTS_FILE"
else
    echo "Warning: process_data.py not found in current directory!"
fi

# 2. 运行 split_process_data.py
#if [ -f "split_process_data.py" ]; then
#    echo "Running split_process_data.py on $RESULTS_FILE ..."
#    python3 split_process_data.py "$RESULTS_FILE"
#else
#    echo "Warning: split_process_data.py not found in current directory!"
#fi

# 3. clear the space
echo "Starting cleanup..."

# 定义要运行的清理脚本列表
cleanup_scripts=("clean_runclifolders.sh" "clear_old_folders.sh")

for script in "${cleanup_scripts[@]}"; do
    if [ -f "$script" ]; then
        # 使用 bash 运行，防止脚本没有 +x 执行权限
        bash "$script"
    else
        echo "Warning: $script not found, skipping."
    fi
done

echo "Cleanup finished."

echo "=== All Tasks Done! ==="
