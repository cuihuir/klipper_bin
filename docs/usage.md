# Klipper Nuitka 一键部署工具使用说明

## 快速开始

### 基本用法

```bash
# 使用默认配置（推荐）
./klipper_nuitka_deploy.sh

# 自动确认所有提示
./klipper_nuitka_deploy.sh -y
```

默认配置：
- 源码目录: `~/klipper`
- 安装目录: `~/klipper_bin`
- 数据目录: `~/printer_data`
- 服务名称: `klipper-nuitka`
- 运行用户: 当前用户

---

## 命令行选项

| 选项 | 说明 | 默认值 |
|------|------|--------|
| `-h, --help` | 显示帮助信息 | - |
| `-s, --source DIR` | Klipper 源码目录 | `~/klipper` |
| `-i, --install DIR` | 安装目录 | `~/klipper_bin` |
| `-d, --data DIR` | printer_data 目录 | `~/printer_data` |
| `-n, --name NAME` | systemd 服务名称 | `klipper-nuitka` |
| `-u, --user USER` | 运行服务的用户 | 当前用户 |
| `--skip-build` | 跳过编译，仅部署 | - |
| `--skip-service` | 跳过服务创建 | - |
| `--build-only` | 仅编译，不部署 | - |
| `-y, --yes` | 自动确认所有提示 | - |

---

## 使用场景

### 场景 1: 首次部署（默认配置）

```bash
# 一键完成：编译 + 部署 + 创建服务
./klipper_nuitka_deploy.sh -y
```

**执行步骤**：
1. 检查依赖
2. 修改源码（自动备份）
3. 预编译 C 扩展
4. Nuitka 编译（5-8 分钟）
5. 设置部署文件
6. 安装到 `~/klipper_bin`
7. 测试二进制文件
8. 创建 systemd 服务

### 场景 2: 自定义路径部署

```bash
# 指定自定义安装路径
./klipper_nuitka_deploy.sh \
    -s ~/my-klipper \
    -i ~/my-klipper-bin \
    -d ~/my-printer-data \
    -y
```

### 场景 3: 为其他用户部署（如树莓派）

```bash
# 为 pi 用户部署
sudo ./klipper_nuitka_deploy.sh \
    -u pi \
    -s /home/pi/klipper \
    -i /home/pi/klipper_bin \
    -d /home/pi/printer_data \
    -y
```

### 场景 4: 仅编译，不部署

```bash
# 编译后手动部署
./klipper_nuitka_deploy.sh --build-only

# 编译输出在: /tmp/klippy_nuitka_build_<PID>/klippy.dist/
```

### 场景 5: 使用已编译的二进制

```bash
# 跳过编译，直接部署已有的二进制文件
./klipper_nuitka_deploy.sh --skip-build -i ~/klipper_bin -y
```

### 场景 6: 不创建 systemd 服务

```bash
# 仅编译和安装，不创建服务
./klipper_nuitka_deploy.sh --skip-service -y
```

---

## 工作流程

```
┌─────────────────────────────────────────────────────────────┐
│ 步骤 1/8: 检查依赖                                          │
│   - python3, gcc, make, git                                 │
│   - uv (自动安装)                                           │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 步骤 2/8: 检查源码修改                                      │
│   - 自动修改 chelper/__init__.py                            │
│   - 自动备份原文件                                          │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 步骤 3/8: 预编译 C 扩展                                     │
│   - 编译 c_helper.so                                        │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 步骤 4/8: Nuitka 编译 (5-8 分钟)                            │
│   - 编译 Python 代码为二进制                                │
│   - 输出: /tmp/klippy_nuitka_build_<PID>/                   │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 步骤 5/8: 设置部署文件                                      │
│   - 复制 chelper/c_helper.so                                │
│   - 复制 extras/*.py (131 个)                               │
│   - 复制 kinematics/*.py (16 个)                            │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 步骤 6/8: 安装二进制文件                                    │
│   - 复制到 ~/klipper_bin                                    │
│   - 设置执行权限                                            │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 步骤 7/8: 测试二进制文件                                    │
│   - 测试 --help                                             │
│   - 测试 --import-test                                      │
└─────────────────────────────────────────────────────────────┘
                            ↓
┌─────────────────────────────────────────────────────────────┐
│ 步骤 8/8: 创建 systemd 服务                                 │
│   - 生成服务文件                                            │
│   - 安装到 /etc/systemd/system/                             │
│   - 可选：启用开机自启                                      │
└─────────────────────────────────────────────────────────────┘
```

---

## 部署后操作

### 启动服务

```bash
# 启动
sudo systemctl start klipper-nuitka.service

# 查看状态
sudo systemctl status klipper-nuitka.service

# 查看日志
sudo journalctl -u klipper-nuitka.service -f

# 查看最近 50 行日志
sudo journalctl -u klipper-nuitka.service -n 50
```

### 管理服务

```bash
# 停止
sudo systemctl stop klipper-nuitka.service

# 重启
sudo systemctl restart klipper-nuitka.service

# 启用开机自启
sudo systemctl enable klipper-nuitka.service

# 禁用开机自启
sudo systemctl disable klipper-nuitka.service
```

### 切换回 Python 版本

```bash
# 停止 Nuitka 版本
sudo systemctl stop klipper-nuitka.service
sudo systemctl disable klipper-nuitka.service

# 启动 Python 版本
sudo systemctl start klipper.service
```

---

## 目录结构

部署后的目录结构：

```
~/klipper_bin/                      # 安装目录
├── klippy.bin                      # 主程序 (38 MB)
├── libpython3.13.so.1.0            # Python 运行时 (37 MB)
├── chelper/
│   ├── __init__.py
│   └── c_helper.so
├── extras/
│   └── *.py                        # 131 个模块
├── kinematics/
│   └── *.py                        # 16 个模块
└── ...                             # 其他依赖库

~/printer_data/                     # 数据目录（与 Python 版本共用）
├── config/
│   └── printer.cfg                 # 配置文件
├── logs/
│   └── klippy.log                  # 日志文件
└── comms/
    ├── klippy.serial
    └── klippy.sock
```

---

## 故障排查

### 问题 1: ARM64 平台服务启动失败

**症状**: `systemctl status` 显示 "Failed to load environment files" 或 "No such file or directory"

**原因**:
1. 缺少必要的目录结构
2. 缺少环境文件（虽然 Nuitka 版本不需要，但原版服务配置会查找）
3. 缺少 patchelf 工具

**解决**:
```bash
# 1. 安装缺失的依赖
sudo apt install -y patchelf ccache

# 2. 运行部署脚本（会自动创建目录结构）
./klipper_nuitka_deploy.sh -y

# 3. 检查目录结构
ls -la ~/printer_data/
# 应该显示: config/, comms/, logs/, gcodes/, systemd/

# 4. 手动创建目录（如果脚本失败）
mkdir -p ~/printer_data/config
mkdir -p ~/printer_data/comms
mkdir -p ~/printer_data/logs
mkdir -p ~/printer_data/gcodes
mkdir -p ~/printer_data/systemd

# 5. 创建配置文件（如果不存在）
cp ~/klipper/config/printer.cfg ~/printer_data/config/ 2>/dev/null || \
echo "请手动创建配置文件: ~/printer_data/config/printer.cfg"

# 6. 重启服务
sudo systemctl restart klipper-nuitka.service
```

### 问题 2: 编译失败 - 缺少 patchelf

**症状**: Nuitka 编译时报错 "patchelf: command not found"

**解决**:
```bash
# Ubuntu/Debian
sudo apt install -y patchelf

# Arch Linux
sudo pacman -S patchelf

# Fedora/CentOS
sudo dnf install -y patchelf

# 重新运行部署脚本
./klipper_nuitka_deploy.sh -y
```

### 问题 3: 编译警告 - 未使用 ccache

**症状**: "WARNING: You are not using ccache, re-compilation will be slower"

**影响**: 仅影响编译速度，不影响功能

**解决（可选）**:
```bash
# 安装 ccache
sudo apt install -y ccache

# 重新运行部署脚本（会自动使用 ccache）
./klipper_nuitka_deploy.sh -y
```

### 问题 4: 编译失败 - 内存不足

**症状**: 编译过程中系统卡死或 OOM

**解决**:
```bash
# 增加 swap（树莓派）
sudo dphys-swapfile swapoff
sudo sed -i 's/CONF_SWAPSIZE=.*/CONF_SWAPSIZE=2048/' /etc/dphys-swapfile
sudo dphys-swapfile setup
sudo dphys-swapfile swapon

# 重新运行
./klipper_nuitka_deploy.sh -y
```

### 问题 2: 服务启动失败

**症状**: `systemctl status` 显示 failed

**解决**:
```bash
# 查看详细日志
sudo journalctl -u klipper-nuitka.service -n 100

# 检查配置文件是否存在
ls -la ~/printer_data/config/printer.cfg

# 手动测试二进制
~/klipper_bin/klippy.bin --help
```

### 问题 3: 权限问题

**症状**: Permission denied

**解决**:
```bash
# 检查文件权限
ls -la ~/klipper_bin/klippy.bin

# 修复权限
chmod +x ~/klipper_bin/klippy.bin

# 检查用户
id
```

### 问题 4: 找不到模块

**症状**: `Unable to load module 'xxx'`

**解决**:
```bash
# 检查 extras 模块
ls ~/klipper_bin/extras/*.py | wc -l
# 应该输出: 131

# 检查 kinematics 模块
ls ~/klipper_bin/kinematics/*.py | wc -l
# 应该输出: 16

# 如果缺失，重新部署
./klipper_nuitka_deploy.sh --skip-build -y
```

---

## 高级用法

### 批量部署到多台机器

```bash
#!/bin/bash
# deploy_to_multiple.sh

MACHINES=(
    "pi@printer1.local"
    "pi@printer2.local"
    "pi@printer3.local"
)

for machine in "${MACHINES[@]}"; do
    echo "部署到 $machine..."

    # 复制脚本
    scp klipper_nuitka_deploy.sh "$machine:~/"

    # 远程执行
    ssh "$machine" "~/klipper_nuitka_deploy.sh -y"
done
```

### 定时自动更新

```bash
# 创建更新脚本
cat > ~/update_klipper_nuitka.sh << 'EOF'
#!/bin/bash
cd ~/klipper
git pull
~/klipper_nuitka_deploy.sh -y
sudo systemctl restart klipper-nuitka.service
EOF

chmod +x ~/update_klipper_nuitka.sh

# 添加到 crontab（每周日凌晨 3 点更新）
(crontab -l 2>/dev/null; echo "0 3 * * 0 ~/update_klipper_nuitka.sh") | crontab -
```

### 回滚到之前的版本

```bash
# 备份当前版本
cp -r ~/klipper_bin ~/klipper_bin.backup.$(date +%Y%m%d)

# 恢复备份
cp -r ~/klipper_bin.backup.20260127 ~/klipper_bin

# 重启服务
sudo systemctl restart klipper-nuitka.service
```

---

## 性能对比测试

```bash
# 测试启动时间
time ~/klipper_bin/klippy.bin --help
time python3 ~/klipper/klippy/klippy.py --help

# 测试内存占用
ps aux | grep klippy | grep -v grep | awk '{print $6/1024 " MB"}'

# 测试导入时间
time ~/klipper_bin/klippy.bin --import-test
time python3 ~/klipper/klippy/klippy.py --import-test
```

---

## 卸载

```bash
# 停止并删除服务
sudo systemctl stop klipper-nuitka.service
sudo systemctl disable klipper-nuitka.service
sudo rm /etc/systemd/system/klipper-nuitka.service
sudo systemctl daemon-reload

# 删除二进制文件
rm -rf ~/klipper_bin

# 恢复源码修改（如果需要）
cd ~/klipper
git checkout klippy/chelper/__init__.py
```

---

## 常见问题

**Q: 是否需要停止原有的 klipper 服务？**
A: 是的，两个服务不能同时运行（会冲突）。部署前先停止：`sudo systemctl stop klipper`

**Q: 配置文件需要修改吗？**
A: 不需要，Nuitka 版本与 Python 版本使用相同的配置文件。

**Q: 可以与 Python 版本共存吗？**
A: 可以，但不能同时运行。通过 systemd 服务切换即可。

**Q: 编译需要多长时间？**
A: x86_64: 5-8 分钟；树莓派 4: 15-20 分钟；树莓派 5: 10-15 分钟

**Q: 部署后占用多少空间？**
A: 约 80 MB（二进制 38 MB + 运行时 37 MB + 其他 5 MB）

**Q: 性能提升有多少？**
A: 总体性能提升 3-7%，高速打印（600mm/s+）效果更明显。

---

## ARM64 平台注意事项

### 额外依赖

ARM64 平台（树莓派、Orange Pi 等）需要额外安装：

```bash
sudo apt install -y patchelf ccache
```

- **patchelf**: ARM64 必需，Nuitka 修改二进制文件需要
- **ccache**: 可选，加速重新编译

### 目录结构

ARM64 部署脚本会自动创建以下目录：

```bash
~/printer_data/
├── config/      # 配置文件
├── comms/       # 通信文件
├── logs/        # 日志文件
├── gcodes/      # G-code 文件
└── systemd/     # 环境文件
```

### 快速修复

如果在 ARM64 上遇到问题：

```bash
# 运行修复脚本
./fix_arm64_deployment.sh

# 或手动修复
sudo apt install -y patchelf ccache
mkdir -p ~/printer_data/{config,comms,logs,gcodes,systemd}
./klipper_nuitka_deploy.sh -y
```

---

## 技术支持

- 完整指南: `KLIPPER_NUITKA_GUIDE.md`
- 修复脚本: `fix_arm64_deployment.sh`
- 版本: 1.1
- 更新日期: 2026-01-27

---

**祝部署顺利！** 🚀
