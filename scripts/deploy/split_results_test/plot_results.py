import pandas as pd
import matplotlib.pyplot as plt
import sys
import os
import numpy as np  # 引入 numpy 以防万一

def plot_throughput_latency(csv_file):
    # 1. 检查文件是否存在
    if not os.path.exists(csv_file):
        print(f"Error: 找不到文件 {csv_file}")
        return

    try:
        df = pd.read_csv(csv_file)
    except Exception as e:
        print(f"Error: 读取 CSV 失败 - {e}")
        return

    required_cols = ['block_size', 'client_throughput_avg', 'client_latency_final']
    for col in required_cols:
        if col not in df.columns:
            print(f"Error: CSV 文件缺少列 '{col}'。请检查 CSV 格式。")
            return

    # --- 2. 设置样式 ---
    try:
        plt.style.use('seaborn-whitegrid') 
    except:
        plt.style.use('default')
        plt.grid(True, linestyle='--', alpha=0.5)

    plt.figure(figsize=(10, 6))

    # --- 3. 数据类型转换 ---
    df['client_throughput_avg'] = pd.to_numeric(df['client_throughput_avg'], errors='coerce')
    df['client_latency_final'] = pd.to_numeric(df['client_latency_final'], errors='coerce')

    # 获取所有唯一的 block_size 并排序
    block_sizes = sorted(df['block_size'].unique())
    markers = ['o', 's', '^', 'D', 'v', '<', '>']
    
    for i, bs in enumerate(block_sizes):
        group_data = df[df['block_size'] == bs]
        # 按 Throughput 排序
        group_data = group_data.sort_values(by='client_throughput_avg')
        
        # 显式转换为 Numpy 数组
        x_data = group_data['client_throughput_avg'].to_numpy()
        y_data = group_data['client_latency_final'].to_numpy()
        
        plt.plot(
            x_data, 
            y_data, 
            marker=markers[i % len(markers)], 
            label=f'Block Size = {bs}',
            linewidth=2,
            markersize=6
        )

    # --- 4. 动态生成标题和文件名 ---
    # 提取不带后缀的文件名，例如 'split_results/results_RC5_CC4'
    base_name_path = os.path.splitext(csv_file)[0]
    # 提取纯文件名用于标题，例如 'results_RC5_CC4'
    pure_filename = os.path.basename(base_name_path)

    # 在标题中显示文件名，方便识别
    plt.title(f'Latency vs. Throughput\n[{pure_filename}]', fontsize=16)
    plt.xlabel('Throughput (Tx/s)', fontsize=14)
    plt.ylabel('Latency (ms)', fontsize=14)
    plt.legend(title="Configuration", fontsize=12)
    
    plt.grid(True, linestyle='--', alpha=0.7)

    # 生成对应的 png 文件名
    output_img = f"{base_name_path}.png"
    
    plt.savefig(output_img, dpi=300, bbox_inches='tight')
    print(f"[成功] 图表已保存为: {output_img}")

if __name__ == "__main__":
    # 默认文件
    input_csv = 'results_final.csv'
    
    # 如果命令行有参数，则使用参数
    if len(sys.argv) > 1:
        input_csv = sys.argv[1]
    
    print(f"正在处理文件: {input_csv} ...")
    plot_throughput_latency(input_csv)
