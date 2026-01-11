import pandas as pd
import matplotlib.pyplot as plt
import sys
import os
import numpy as np

def plot_throughput_latency(csv_file):
    # 1. 检查文件
    if not os.path.exists(csv_file):
        print(f"Error: 找不到文件 {csv_file}")
        return

    try:
        df = pd.read_csv(csv_file)
    except Exception as e:
        print(f"Error: 读取 CSV 失败 - {e}")
        return

    # 检查列名 (增加了 max_async 的检查)
    required_cols = ['block_size', 'max_async', 'client_throughput_avg', 'client_latency_final']
    for col in required_cols:
        if col not in df.columns:
            print(f"Error: CSV 文件缺少列 '{col}'。请检查 CSV 格式。")
            return

    # 2. 设置样式
    try:
        plt.style.use('seaborn-whitegrid') 
    except:
        plt.style.use('default')
        plt.grid(True, linestyle='--', alpha=0.5)

    plt.figure(figsize=(10, 6))

    # 3. 数据类型转换
    df['client_throughput_avg'] = pd.to_numeric(df['client_throughput_avg'], errors='coerce')
    df['client_latency_final'] = pd.to_numeric(df['client_latency_final'], errors='coerce')
    df['max_async'] = pd.to_numeric(df['max_async'], errors='coerce')

    # 获取所有唯一的 block_size 并排序
    block_sizes = sorted(df['block_size'].unique())
    markers = ['o', 's', '^', 'D', 'v', '<', '>']
    
    for i, bs in enumerate(block_sizes):
        group_data = df[df['block_size'] == bs]
        
        # --- 核心修改：按 max_async 从小到大排序 ---
        # 这样连线就会按照参数增加的顺序进行，而不是按照吞吐量大小
        group_data = group_data.sort_values(by='max_async')
        
        # 转为 numpy 数组 (防止报错)
        x_data = group_data['client_throughput_avg'].to_numpy()
        y_data = group_data['client_latency_final'].to_numpy()
        # 也可以提取 async 值用于标注
        async_vals = group_data['max_async'].to_numpy()
        
        # 绘图
        plt.plot(
            x_data, 
            y_data, 
            marker=markers[i % len(markers)], 
            label=f'Block Size = {bs}',
            linewidth=2,
            markersize=6
        )

        # --- 可选：在数据点旁边标注 max_async 的值 ---
        # 如果你想看每个点对应的 max_async 是多少，可以取消下面这两行的注释
        for x, y, val in zip(x_data, y_data, async_vals):
            plt.text(x, y, str(val), fontsize=8, ha='right', va='bottom')

    # 4. 动态标题和保存
    base_name_path = os.path.splitext(csv_file)[0]
    pure_filename = os.path.basename(base_name_path)

    plt.title(f'Latency vs. Throughput (Ordered by max_async)\n[{pure_filename}]', fontsize=16)
    plt.xlabel('Throughput (Tx/s)', fontsize=14)
    plt.ylabel('Latency (ms)', fontsize=14)
    plt.legend(title="Configuration", fontsize=12)
    plt.grid(True, linestyle='--', alpha=0.7)

    output_img = f"{base_name_path}.png"
    plt.savefig(output_img, dpi=300, bbox_inches='tight')
    print(f"[成功] 图表已保存为: {output_img}")

if __name__ == "__main__":
    input_csv = 'results_final.csv'
    if len(sys.argv) > 1:
        input_csv = sys.argv[1]
    
    print(f"正在处理文件: {input_csv} ...")
    plot_throughput_latency(input_csv)
