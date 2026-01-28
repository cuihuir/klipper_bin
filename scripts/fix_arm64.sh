#!/bin/bash
# ARM64 部署问题快速修复脚本
# 修复：patchelf 缺失、目录结构缺失、ccache 警告

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_header() {
    echo -e "${BLUE}╔══════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║         ARM64 部署问题快速修复脚本 v1.0                       ║${NC}"
    echo -e "${BLUE}╚══════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_step() {
    echo ""
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}$1${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
}

# 默认配置
PRINTER_DATA="${1:-$HOME/printer_data}"
INSTALL_DIR="${2:-$HOME/klipper_bin}"

print_header

print_info "配置信息:"
print_info "  数据目录: $PRINTER_DATA"
print_info "  安装目录: $INSTALL_DIR"
echo ""

# 修复 1: 安装 patchelf
print_step "修复 1/3: 安装 patchelf"

if command -v patchelf &> /dev/null; then
    print_success "patchelf 已安装"
else
    print_info "正在安装 patchelf..."
    if command -v apt-get &> /dev/null; then
        sudo apt-get update -qq
        sudo apt-get install -y patchelf
    elif command -v pacman &> /dev/null; then
        sudo pacman -S --noconfirm patchelf
    elif command -v dnf &> /dev/null; then
        sudo dnf install -y patchelf
    else
        print_error "无法自动安装 patchelf，请手动安装"
        exit 1
    fi
    print_success "patchelf 安装完成"
fi

# 修复 2: 安装 ccache（可选）
print_step "修复 2/3: 安装 ccache（可选）"

if command -v ccache &> /dev/null; then
    print_success "ccache 已安装"
else
    print_warning "ccache 未安装，建议安装以加速编译"
    read -p "是否安装 ccache? (y/N) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_info "正在安装 ccache..."
        if command -v apt-get &> /dev/null; then
            sudo apt-get install -y ccache
        elif command -v pacman &> /dev/null; then
            sudo pacman -S --noconfirm ccache
        elif command -v dnf &> /dev/null; then
            sudo dnf install -y ccache
        fi
        print_success "ccache 安装完成"
    else
        print_info "跳过 ccache 安装"
    fi
fi

# 修复 3: 创建目录结构
print_step "修复 3/3: 创建目录结构"

print_info "创建 printer_data 目录结构..."
mkdir -p "$PRINTER_DATA/config"
mkdir -p "$PRINTER_DATA/comms"
mkdir -p "$PRINTER_DATA/logs"
mkdir -p "$PRINTER_DATA/gcodes"

print_success "目录结构创建完成"
print_info "  config:  $PRINTER_DATA/config"
print_info "  comms:   $PRINTER_DATA/comms"
print_info "  logs:    $PRINTER_DATA/logs"
print_info "  gcodes:  $PRINTER_DATA/gcodes"

# 检查配置文件
config_file="$PRINTER_DATA/config/printer.cfg"
if [ ! -f "$config_file" ]; then
    print_warning "配置文件不存在: $config_file"
    print_info "创建示例配置文件..."

    cat > "$config_file" << EOF
# Klipper 配置文件
# 请根据您的打印机配置修改此文件

# MCU 配置
[mcu]
serial: /dev/ttyACM0

# 打印机配置
[printer]
kinematics: cartesian
max_velocity: 300
max_accel: 3000

# 请添加更多配置...

EOF
    print_warning "请编辑配置文件: $config_file"
fi

# 验证安装
print_step "验证安装"

if [ -f "$INSTALL_DIR/klippy.bin" ]; then
    print_success "二进制文件存在: $INSTALL_DIR/klippy.bin"

    # 测试执行
    if "$INSTALL_DIR/klippy.bin" --help > /dev/null 2>&1; then
        print_success "二进制文件可执行"
    else
        print_error "二进制文件测试失败"
        exit 1
    fi
else
    print_warning "二进制文件不存在: $INSTALL_DIR/klippy.bin"
    print_info "请先运行部署脚本: ./klipper_nuitka_deploy.sh"
fi

# 显示总结
echo ""
print_step "修复完成"

cat << EOF
${GREEN}✅ 已完成的修复${NC}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  ✓ patchelf 已安装
  ✓ ccache 已安装（可选）
  ✓ 目录结构已创建
  ✓ 配置文件已检查

${BLUE}📝 下一步操作${NC}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  # 1. 如果尚未部署，运行部署脚本
  ./klipper_nuitka_deploy.sh -y

  # 2. 启动服务
  sudo systemctl start klipper-nuitka.service

  # 3. 查看状态
  sudo systemctl status klipper-nuitka.service

  # 4. 查看日志
  sudo journalctl -u klipper-nuitka.service -f

${YELLOW}⚠️  注意事项${NC}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  1. 请根据实际情况编辑配置文件: $config_file
  2. 确保 MCU 设备（如 /dev/ttyACM0）存在且可访问
  3. 如果原有 klipper 服务在运行，请先停止
  4. 检查日志排查问题: sudo journalctl -xeu klipper-nuitka.service

EOF
