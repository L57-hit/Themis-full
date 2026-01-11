import re
import statistics
import csv
import os
import sys
import shutil       # 用于复制文件
import subprocess   # 用于运行外部命令

def clean_and_average(data_list, method='std_dev', threshold=2):
    """
    计算列表平均值，并剔除离群点（保留均值 ± 2倍标准差范围内的数据）。
    """
    if not data_list:
        return 0, 0, []

    mean = statistics.mean(data_list)
    if len(data_list) > 1:
        stdev = statistics.stdev(data_list)
    else:
        stdev = 0

    low_limit = mean - (threshold * stdev)
    high_limit = mean + (threshold * stdev)

    filtered_data = [x for x in data_list if low_limit <= x <= high_limit]
    new_mean = statistics.mean(filtered_data) if filtered_data else 0
    
    return new_mean, len(data_list) - len(filtered_data), filtered_data

def parse_results_file(filename):
    if not os.path.exists(filename):
        print(f"Error: 文件 '{filename}' 未找到。")
        return []

    try:
        with open(filename, 'r', encoding='utf-8') as f:
            log_text = f.read()
    except Exception as e:
        print(f"Error: 读取文件失败 - {e}")
        return []

    # 使用 lookahead 正则 (?=\[Run \d+\]) 确保 [Run X] 保留在切分后的块中
    raw_blocks = re.split(r'(?=\[Run \d+\])', log_text)
    
    results = []

    for block in raw_blocks:
        if "Config:" not in block and "Block Size" not in block:
            continue

        data_entry = {}

        # 1. --- 提取配置参数 ---
        max_async_match = re.search(r'max_async=(\d+)', block)
        data_entry['max_async'] = int(max_async_match.group(1)) if max_async_match else 0

        bs_match = re.search(r'Block Size\s*:\s*(\d+)', block)
        data_entry['block_size'] = int(bs_match.group(1)) if bs_match else 0

        rc_match = re.search(r'Replica Count\s*:\s*(\d+)', block)
        data_entry['replica_count'] = int(rc_match.group(1)) if rc_match else 0

        cc_match = re.search(r'Client Count\s*:\s*(\d+)', block)
        data_entry['client_count'] = int(cc_match.group(1)) if cc_match else 0

        # 2. --- Client-Side 数据 ---
        client_section = re.search(r'>>> \[Client-Side\].*?\[([\d,\s]+)\]', block, re.DOTALL)
        if client_section:
            nums_str = client_section.group(1).replace('\n', ' ')
            raw_nums = [int(x.strip()) for x in nums_str.split(',') if x.strip()]
            avg_tp, dropped, _ = clean_and_average(raw_nums)
            data_entry['client_throughput'] = avg_tp
            data_entry['client_dropped'] = dropped
        else:
            data_entry['client_throughput'] = 0
            data_entry['client_dropped'] = 0

        # 延迟 (Latency)
        if '>>> [Client-Side]' in block:
            client_text_area = block.split('>>> [Client-Side]')[1]
            if '>>> [Replica-Side]' in client_text_area:
                client_text_area = client_text_area.split('>>> [Replica-Side]')[0]
            
            client_lats = re.findall(r'lat\s*=\s*([\d.]+)\s*ms', client_text_area)
            if client_lats:
                data_entry['client_latency'] = float(client_lats[-1])
            else:
                data_entry['client_latency'] = 0
        else:
            data_entry['client_latency'] = 0

        # 3. --- Replica-Side 数据 ---
        replica_section = re.search(r'>>> \[Replica-Side\].*?\[([\d,\s]+)\]', block, re.DOTALL)
        if replica_section:
            nums_str = replica_section.group(1).replace('\n', ' ')
            raw_nums = [int(x.strip()) for x in nums_str.split(',') if x.strip()]
            avg_tp, dropped, _ = clean_and_average(raw_nums)
            data_entry['replica_throughput'] = avg_tp
            data_entry['replica_dropped'] = dropped
        else:
            data_entry['replica_throughput'] = 0
            data_entry['replica_dropped'] = 0

        # 延迟 (Latency)
        if '>>> [Replica-Side]' in block:
            replica_text_area = block.split('>>> [Replica-Side]')[1]
            replica_lats = re.findall(r'lat\s*=\s*([\d.]+)\s*ms', replica_text_area)
            if replica_lats:
                data_entry['replica_latency'] = float(replica_lats[-1])
            else:
                data_entry['replica_latency'] = 0
        else:
            data_entry['replica_latency'] = 0
        
        if data_entry.get('block_size', 0) != 0 or data_entry.get('client_throughput', 0) != 0:
            results.append(data_entry)

    return results

def main():
    # 默认输入文件
    input_file = 'results.txt'
    if len(sys.argv) > 1:
        input_file = sys.argv[1]

    filename = os.path.basename(input_file)
    basename = os.path.splitext(filename)[0]
    output_dir = f"{basename}_split_analysis"

    # --- 修复点：添加目录创建逻辑 ---
    if not os.path.exists(output_dir):
        os.makedirs(output_dir)
        print(f"创建输出目录: {output_dir}/")
    else:
        print(f"输出目录已存在: {output_dir}/")

    print(f"正在读取文件: {input_file} ...")
    parsed_data = parse_results_file(input_file)

    if not parsed_data:
        print("未提取到有效数据，请检查文件格式。")
        return

    # --- 分组逻辑: (BlockSize, Replica, Client) ---
    grouped_data = {}
    
    for row in parsed_data:
        config_key = (row['block_size'], row['replica_count'], row['client_count'])
        if config_key not in grouped_data:
            grouped_data[config_key] = []
        grouped_data[config_key].append(row)

    print(f"\n共解析出 {len(parsed_data)} 条数据，识别出 {len(grouped_data)} 种不同的配置组合。")
    print("-" * 60)

    # --- 分别写入文件 ---
    csv_headers = [
        'max_async', 
        'block_size', 'replica_count', 'client_count', 
        'client_throughput_avg', 'client_latency_final', 'client_dropped_points',
        'replica_throughput_avg', 'replica_latency_final', 'replica_dropped_points'
    ]

    # 用于存储生成的文件名
    generated_csv_files = []

    for config, rows in grouped_data.items():
        bs, rc, cc = config
        filename = f"results_BS{bs}_RC{rc}_CC{cc}.csv"
        file_path = os.path.join(output_dir, filename)
        
        rows.sort(key=lambda x: x['max_async'])

        try:
            with open(file_path, 'w', newline='', encoding='utf-8') as csvfile:
                writer = csv.DictWriter(csvfile, fieldnames=csv_headers)
                writer.writeheader()
                for row in rows:
                    writer.writerow({
                        'max_async': row['max_async'],
                        'block_size': row['block_size'],
                        'replica_count': row['replica_count'],
                        'client_count': row['client_count'],
                        'client_throughput_avg': f"{row['client_throughput']:.2f}",
                        'client_latency_final': f"{row['client_latency']:.2f}",
                        'client_dropped_points': row['client_dropped'],
                        'replica_throughput_avg': f"{row['replica_throughput']:.2f}",
                        'replica_latency_final': f"{row['replica_latency']:.2f}",
                        'replica_dropped_points': row['replica_dropped']
                    })
            
            # 记录文件名，供后续绘图脚本使用
            generated_csv_files.append(filename)
            print(f"[生成文件] {filename:<30} (包含 {len(rows)} 条数据)")
        except IOError as e:
            print(f"[错误] 无法写入文件 {filename}: {e}")

    print("-" * 60)
    print(f"所有文件已保存至目录: {os.path.abspath(output_dir)}")

    # ==========================================
    # --- 功能集成：复制并运行 plot_results.py ---
    # ==========================================
    plot_script_name = "plot_results.py"
    
    # 1. 检查当前目录下是否有 plot_results.py
    if os.path.exists(plot_script_name):
        print(f"\n检测到 {plot_script_name}，准备处理绘图...")
        
        # 2. 复制脚本到输出目录
        dst_script_path = os.path.join(output_dir, plot_script_name)
        try:
            shutil.copy(plot_script_name, dst_script_path)
            print(f"[复制成功] {plot_script_name} -> {output_dir}/")
        except Exception as e:
            print(f"[复制失败] 无法复制绘图脚本: {e}")
            return 

        print(f"[正在执行] 准备对 {len(generated_csv_files)} 个文件进行绘图...")

        # 3. 循环遍历每个文件并运行绘图脚本
        success_count = 0
        for csv_file in generated_csv_files:
            # 命令格式: python plot_results.py current_file.csv
            command = [sys.executable, plot_script_name, csv_file]
            
            try:
                # 打印进度
                print(f"  -> 正在处理: {csv_file} ...", end=" ", flush=True)
                
                # capture_output=True 可以防止子脚本的输出刷屏，除非出错
                subprocess.run(command, cwd=output_dir, check=True, capture_output=True)
                
                print("OK")
                success_count += 1
            except subprocess.CalledProcessError as e:
                print(f"Failed! (Exit Code {e.returncode})")
                # 如果需要调试，可以取消下面这行的注释来查看子进程的报错信息
                # print(e.stderr.decode())

        print(f"\n[完成] 绘图结束。成功: {success_count}/{len(generated_csv_files)}")

    else:
        print(f"\n[提示] 当前目录下未找到 {plot_script_name}，跳过绘图步骤。")

if __name__ == "__main__":
    main()
