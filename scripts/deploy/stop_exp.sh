#!/bin/bash

# ================= 配置与文件名生成 =================

# 1. 定义配置文件路径 (用于计算文件名)
GEN_CONFIG="hotstuff.gen.conf"

# 2. 动态生成文件名
# 逻辑：检查 hotstuff.gen.conf 是否存在，如果存在则统计 "replica" 出现的次数
if [ -f "$GEN_CONFIG" ]; then
    # 计算 "replica" 在配置文件中出现的次数
    # grep -o: 只输出匹配的部分 (每行一个)
    # wc -l: 统计行数
    # xargs: 去除可能存在的空白符
    R_COUNT=$(grep -o "replica" "$GEN_CONFIG" | wc -l | xargs)
    
    RESULTS_FILE="results_R${R_COUNT}.txt"
    # echo "Detected output file: $RESULTS_FILE"
else
    # 如果找不到配置文件，回退到默认文件名
    RESULTS_FILE="results.txt"
    echo "Warning: $GEN_CONFIG not found, defaulting to $RESULTS_FILE"
fi

# ==================================================

# 检查参数
if [ -z "$1" ]; then
    echo "错误：请提供一个实验编号作为参数。"
    echo "用法: ./stop_exp.sh <编号>"
    exit 1
fi

EXP_NUM="$1"
CLI_NAME="cli${EXP_NUM}"
RUN_NAME="run${EXP_NUM}"

# 辅助函数：同时输出到终端和文件
log_msg() {
    echo "$1" | tee -a "${RESULTS_FILE}"
}

# --- 1. 停止与拉取 ---
echo "--- [1/3] 停止实验 ${EXP_NUM} 并拉取数据 ---"

echo "停止客户端 ${CLI_NAME}..."
./run_cli.sh stop "${CLI_NAME}"
echo "拉取客户端日志..."
./run_cli.sh fetch "${CLI_NAME}"

echo "停止 Replica 进程 ${RUN_NAME}..."
./run.sh stop "${RUN_NAME}"
#echo "拉取 Replica 日志..."
#./run.sh fetch "${RUN_NAME}"

# --- 2. 解析配置 (自动查找) ---
echo "--- [2/3] 解析实验配置 ---"

# A. 解析 hotstuff.conf (Block Size & Replica Count)
# 在 remote 目录下查找任意一个 hotstuff.conf 文件
CONF_FILE=$(find "${CLI_NAME}/remote/1/conf" -name "hotstuff.conf" | head -n 1)

BLOCK_SIZE="Unknown"
REPLICA_COUNT="0"

if [ -f "$CONF_FILE" ]; then
    # 1. 提取 block-size
    BLOCK_SIZE=$(grep "^\s*block-size" "${CONF_FILE}" | awk -F '=' '{print $2}' | xargs)
    
    # 2. 计算 Replica 数量
    REPLICA_COUNT=$(grep -c "^\s*replica\s*=" "${CONF_FILE}")
else
    echo "警告：未找到配置文件 hotstuff.conf，无法解析参数。"
fi

# B. 解析 nodes.ini (Client Count)
# 【新增功能】读取当前目录下的 nodes.ini 统计客户端数量
NODES_FILE="nodes.ini"
CLIENT_COUNT="0"

if [ -f "$NODES_FILE" ]; then
    # 逻辑：在 nodes.ini 中查找以 "client" 开头的行 (例如 client0, client1)
    # 使用 ^client 可以避免统计到 [clients] 这一行标题
    CLIENT_COUNT=$(grep -c "^client" "${NODES_FILE}")
else
    # 如果 nodes.ini 不存在，尝试找 nodes (有些脚本生成的文件名可能没有后缀)
    if [ -f "nodes" ]; then
        NODES_FILE="nodes"
        CLIENT_COUNT=$(grep -c "^client" "${NODES_FILE}")
    else
        echo "警告：未找到 nodes.ini 文件，无法统计 Client 数量。"
        CLIENT_COUNT="Unknown"
    fi
fi

# --- 3. 分析与记录 ---
echo "--- [3/3] 开始分析并记录结果 ---"

# 写入本次实验头信息
log_msg "=========================================================="
log_msg "Experiment ID: ${EXP_NUM} | Date: $(date)"
log_msg "Configuration Summary:"
log_msg "  - Config Source: ${CONF_FILE}"
log_msg "  - Block Size   : ${BLOCK_SIZE}"
log_msg "  - Replica Count: ${REPLICA_COUNT}"
# 【新增输出】将 Client 数量写入结果文件
log_msg "  - Client Count : ${CLIENT_COUNT}"
log_msg "----------------------------------------------------------"

# A. 分析客户端日志 (Client End-to-End)
CLI_LOG_PATTERN="${CLI_NAME}/remote/*/log/stderr"
CLI_FILES=$(compgen -G "${CLI_LOG_PATTERN}")

if [ -n "$CLI_FILES" ]; then
    log_msg ">>> [Client-Side] End-to-End Throughput:"
    # 合并所有客户端日志进行计算
    cat ${CLI_LOG_PATTERN} | python3 ../thr_hist.py | tee -a "${RESULTS_FILE}"
else
    log_msg ">>> [Client-Side] Skipped (No logs found)"
fi

log_msg "----------------------------------------------------------"

# B. 分析 Replica 日志 (Replica Consensus)
# 优先找文件夹 '0'，如果不存在则找任意一个存在的 stderr
#REP_LOG_FILE="${RUN_NAME}/remote/0/log/stderr"
#if [ ! -f "$REP_LOG_FILE" ]; then
 #   REP_LOG_FILE=$(find "${RUN_NAME}/remote" -name "stderr" | head -n 1)
#fi

#if [ -f "$REP_LOG_FILE" ]; then
 #   log_msg ">>> [Replica-Side] Consensus Throughput (Source: ${REP_LOG_FILE}):"
    # Replica 端只需分析一份日志，不要合并
 #   cat "${REP_LOG_FILE}" | python3 ../thr_hist.py | tee -a "${RESULTS_FILE}"
#else
#    log_msg ">>> [Replica-Side] Skipped (No logs found)"
#fi

log_msg "=========================================================="
echo ""

# --- 4. 清理 ---
echo "--- 清理远程进程记录释放存储空间 ---"
./run.sh reset "${RUN_NAME}" > /dev/null 2>&1
./run_cli.sh reset "${CLI_NAME}" > /dev/null 2>&1
echo "清理完成。"

