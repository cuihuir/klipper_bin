#!/bin/bash
# Klipper Nuitka 一键打包和部署工具
# 版本: 1.0
# 作者: Klipper Nuitka Project
# 日期: 2026-01-27

set -e

# ============================================================================
# 配置参数
# ============================================================================

# 默认配置
DEFAULT_INSTALL_DIR="$HOME/klipper_bin"
DEFAULT_SOURCE_DIR="$HOME/klipper"
DEFAULT_PRINTER_DATA="$HOME/printer_data"
DEFAULT_SERVICE_NAME="klipper-nuitka"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ============================================================================
# 辅助函数
# ============================================================================

print_header() {
    echo -e "${BLUE}╔══════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║                                                                  ║${NC}"
    echo -e "${BLUE}║        Klipper Nuitka 一键打包和部署工具 v1.0                   ║${NC}"
    echo -e "${BLUE}║                                                                  ║${NC}"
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

show_usage() {
    cat << EOF
用法: $0 [选项]

选项:
    -h, --help              显示此帮助信息
    -s, --source DIR        Klipper 源码目录 (默认: $DEFAULT_SOURCE_DIR)
    -i, --install DIR       安装目录 (默认: $DEFAULT_INSTALL_DIR)
    -d, --data DIR          printer_data 目录 (默认: $DEFAULT_PRINTER_DATA)
    -n, --name NAME         systemd 服务名称 (默认: $DEFAULT_SERVICE_NAME)
    -u, --user USER         运行服务的用户 (默认: 当前用户)
    --skip-build            跳过编译，仅部署已有的二进制文件
    --skip-service          跳过 systemd 服务创建
    --build-only            仅编译，不部署
    -y, --yes               自动确认所有提示

示例:
    # 使用默认配置
    $0

    # 指定自定义路径
    $0 -s ~/my-klipper -i ~/my-klipper-bin

    # 仅编译不部署
    $0 --build-only

    # 跳过编译，仅部署
    $0 --skip-build -i ~/klipper_bin

    # 为其他用户部署
    sudo $0 -u pi -i /home/pi/klipper_bin

EOF
}

check_dependencies() {
    print_step "步骤 1/8: 检查依赖"

    local missing_deps=()
    local optional_missing=()

    # 检查必需的命令
    for cmd in python3 gcc make git; do
        if ! command -v $cmd &> /dev/null; then
            missing_deps+=($cmd)
        fi
    done

    if [ ${#missing_deps[@]} -ne 0 ]; then
        print_error "缺少必需的依赖: ${missing_deps[*]}"
        print_info "请运行: sudo apt install -y ${missing_deps[*]}"
        exit 1
    fi

    # 检查 patchelf (ARM64 平台需要)
    if ! command -v patchelf &> /dev/null; then
        print_warning "未找到 patchelf (ARM64 平台需要)"
        print_info "请运行: sudo apt install -y patchelf"
        optional_missing+=("patchelf")
    fi

    # 检查 ccache (可选，加速编译)
    if ! command -v ccache &> /dev/null; then
        print_warning "未找到 ccache，建议安装以加速编译"
        print_info "请运行: sudo apt install -y ccache"
        optional_missing+=("ccache")
    fi

    # 检查 uv
    if ! command -v uv &> /dev/null; then
        print_warning "未找到 uv，将自动安装..."
        curl -LsSf https://astral.sh/uv/install.sh | sh
        export PATH="$HOME/.cargo/bin:$PATH"
        source "$HOME/.cargo/env" 2>/dev/null || true
    fi

    if [ ${#optional_missing[@]} -ne 0 ]; then
        print_warning "建议安装可选依赖: ${optional_missing[*]}"
    fi

    print_success "必需依赖已满足"
}

check_source_modified() {
    print_step "步骤 2/8: 检查源码修改"

    local chelper_init="$SOURCE_DIR/klippy/chelper/__init__.py"

    if ! grep -q "Skip compilation if c_helper.so already exists" "$chelper_init" 2>/dev/null; then
        print_warning "chelper/__init__.py 尚未修改"
        print_info "正在自动修改..."

        # 备份原文件
        cp "$chelper_init" "$chelper_init.backup.$(date +%Y%m%d_%H%M%S)"

        # 创建临时文件
        local temp_file=$(mktemp)

        # 在 check_build_c_library 函数中添加跳过检查
        awk '
        /^def check_build_c_library\(\):/ {
            print
            print "    srcdir = os.path.dirname(os.path.realpath(__file__))"
            print "    srcfiles = get_abs_files(srcdir, SOURCE_FILES)"
            print "    ofiles = get_abs_files(srcdir, OTHER_FILES)"
            print "    destlib = get_abs_files(srcdir, [DEST_LIB])[0]"
            print "    # Skip compilation if c_helper.so already exists (for Nuitka builds)"
            print "    if os.path.exists(destlib):"
            print "        return destlib"
            next
        }
        /^    srcdir = os.path.dirname/ && !printed {
            printed = 1
            next
        }
        /^    srcfiles = get_abs_files/ && printed { next }
        /^    ofiles = get_abs_files/ && printed { next }
        /^    destlib = get_abs_files/ && printed { next }
        { print }
        ' "$chelper_init" > "$temp_file"

        mv "$temp_file" "$chelper_init"
        print_success "源码修改完成"
    else
        print_success "源码已修改"
    fi
}

build_c_helper() {
    print_step "步骤 3/8: 预编译 C 扩展"

    cd "$SOURCE_DIR/klippy"

    if [ -f "chelper/c_helper.so" ]; then
        print_info "c_helper.so 已存在，跳过编译"
    else
        print_info "正在编译 c_helper.so..."
        PYTHONPATH=. uv run python -c "import chelper; chelper.get_ffi()"
        print_success "c_helper.so 编译完成"
    fi

    cd - > /dev/null
}

build_nuitka() {
    print_step "步骤 4/8: Nuitka 编译"

    cd "$SOURCE_DIR"

    # 创建临时构建目录
    local build_dir="/tmp/klippy_nuitka_build_$$"

    print_info "安装 Nuitka..."
    uv pip install nuitka > /dev/null 2>&1

    print_info "开始编译（预计 5-8 分钟）..."
    print_info "构建目录: $build_dir"

    # 检测架构
    local arch=$(uname -m)
    print_info "检测到架构: $arch"

    # Nuitka 编译参数
    local nuitka_args=(
        --standalone
        --output-dir="$build_dir"
        --include-package=extras
        --include-package=kinematics
        --include-package-data=extras
        --include-package-data=kinematics
        --follow-imports
    )

    # 执行编译（ccache 会自动被使用，如果已在 PATH 中）
    uv run nuitka "${nuitka_args[@]}" klippy/klippy.py

    # 保存构建目录路径供后续使用
    BUILD_OUTPUT_DIR="$build_dir/klippy.dist"

    print_success "Nuitka 编译完成"

    cd - > /dev/null
}

setup_deployment() {
    print_step "步骤 5/8: 设置部署文件"

    print_info "创建 chelper 目录..."
    mkdir -p "$BUILD_OUTPUT_DIR/chelper"

    print_info "复制 C 扩展..."
    cp "$SOURCE_DIR/klippy/chelper/c_helper.so" "$BUILD_OUTPUT_DIR/chelper/"
    cp "$SOURCE_DIR/klippy/chelper/__init__.py" "$BUILD_OUTPUT_DIR/chelper/"

    print_info "复制 extras 模块..."
    cp "$SOURCE_DIR/klippy/extras/"*.py "$BUILD_OUTPUT_DIR/extras/"

    print_info "复制 kinematics 模块..."
    cp -r "$SOURCE_DIR/klippy/kinematics" "$BUILD_OUTPUT_DIR/"

    print_info "清理缓存..."
    find "$BUILD_OUTPUT_DIR" -type d -name __pycache__ -exec rm -rf {} + 2>/dev/null || true

    print_success "部署文件设置完成"
}

install_binary() {
    print_step "步骤 6/8: 安装二进制文件"

    # 确保安装目录存在
    mkdir -p "$INSTALL_DIR"

    print_info "复制文件到 $INSTALL_DIR..."
    cp -r "$BUILD_OUTPUT_DIR"/* "$INSTALL_DIR/"

    print_info "设置执行权限..."
    chmod +x "$INSTALL_DIR/klippy.bin"

    # 显示安装信息
    local bin_size=$(du -h "$INSTALL_DIR/klippy.bin" | cut -f1)
    local total_size=$(du -sh "$INSTALL_DIR" | cut -f1)

    print_success "安装完成"
    print_info "  二进制文件: $bin_size"
    print_info "  总大小: $total_size"
    print_info "  安装路径: $INSTALL_DIR"
}

test_binary() {
    print_step "步骤 7/8: 测试二进制文件"

    print_info "测试 --help..."
    if "$INSTALL_DIR/klippy.bin" --help > /dev/null 2>&1; then
        print_success "--help 测试通过"
    else
        print_error "--help 测试失败"
        exit 1
    fi

    print_info "测试 --import-test..."
    if timeout 10 "$INSTALL_DIR/klippy.bin" --import-test > /dev/null 2>&1; then
        print_success "--import-test 测试通过"
    else
        print_warning "--import-test 测试失败（可能需要配置文件）"
    fi
}

create_directory_structure() {
    print_step "步骤 6.5/8: 创建目录结构"

    print_info "创建 printer_data 目录结构..."

    # 创建必要的目录
    mkdir -p "$PRINTER_DATA/config"
    mkdir -p "$PRINTER_DATA/comms"
    mkdir -p "$PRINTER_DATA/logs"
    mkdir -p "$PRINTER_DATA/gcodes"

    # 检查配置文件是否存在
    local config_file="$PRINTER_DATA/config/printer.cfg"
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

    print_success "目录结构创建完成"
    print_info "  config:  $PRINTER_DATA/config"
    print_info "  comms:   $PRINTER_DATA/comms"
    print_info "  logs:    $PRINTER_DATA/logs"
    print_info "  gcodes:  $PRINTER_DATA/gcodes"
}

create_systemd_service() {
    print_step "步骤 8/8: 创建 systemd 服务"

    # 确定配置文件路径
    local config_file="$PRINTER_DATA/config/printer.cfg"
    local serial_path="$PRINTER_DATA/comms/klippy.serial"
    local log_file="$PRINTER_DATA/logs/klippy.log"
    local socket_file="$PRINTER_DATA/comms/klippy.sock"

    # 创建服务文件
    local service_file="/tmp/${SERVICE_NAME}.service"

    cat > "$service_file" << EOF
[Unit]
Description=Klipper 3D Printer Firmware (Nuitka Optimized)
Documentation=https://www.klipper3d.org/
After=network-online.target
Wants=udev.target

[Service]
Type=simple
User=$RUN_USER
WorkingDirectory=$INSTALL_DIR
Environment="LD_LIBRARY_PATH=$INSTALL_DIR"
ExecStart=$INSTALL_DIR/klippy.bin \\
    $config_file \\
    -I $serial_path \\
    -l $log_file \\
    -a $socket_file
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

    print_info "服务文件已创建: $service_file"

    # 安装服务
    if [ "$EUID" -eq 0 ]; then
        # 以 root 运行
        cp "$service_file" "/etc/systemd/system/${SERVICE_NAME}.service"
        systemctl daemon-reload
        print_success "systemd 服务已安装"

        if [ "$AUTO_YES" = true ]; then
            systemctl enable "${SERVICE_NAME}.service"
            print_success "服务已设置为开机自启"
        else
            read -p "是否启用服务开机自启? (y/N) " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                systemctl enable "${SERVICE_NAME}.service"
                print_success "服务已设置为开机自启"
            fi
        fi
    else
        # 非 root 运行
        print_warning "需要 root 权限安装 systemd 服务"
        print_info "请运行以下命令手动安装:"
        echo ""
        echo "  sudo cp $service_file /etc/systemd/system/${SERVICE_NAME}.service"
        echo "  sudo systemctl daemon-reload"
        echo "  sudo systemctl enable ${SERVICE_NAME}.service"
        echo "  sudo systemctl start ${SERVICE_NAME}.service"
        echo ""
    fi
}

show_summary() {
    echo ""
    print_step "部署完成"

    cat << EOF
${GREEN}✅ 部署信息${NC}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  安装目录:     $INSTALL_DIR
  二进制文件:   $INSTALL_DIR/klippy.bin
  服务名称:     ${SERVICE_NAME}.service
  运行用户:     $RUN_USER
  配置目录:     $PRINTER_DATA

${BLUE}📝 后续操作${NC}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  # 启动服务
  sudo systemctl start ${SERVICE_NAME}.service

  # 查看状态
  sudo systemctl status ${SERVICE_NAME}.service

  # 查看日志
  sudo journalctl -u ${SERVICE_NAME}.service -f

  # 停止服务
  sudo systemctl stop ${SERVICE_NAME}.service

  # 重启服务
  sudo systemctl restart ${SERVICE_NAME}.service

${YELLOW}⚠️  注意事项${NC}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

  1. 首次启动前请确保配置文件存在: $PRINTER_DATA/config/printer.cfg
  2. 如果已有 klipper 服务在运行，请先停止: sudo systemctl stop klipper
  3. 建议备份原有配置: cp -r $PRINTER_DATA $PRINTER_DATA.backup

EOF
}

# ============================================================================
# 主程序
# ============================================================================

main() {
    # 解析命令行参数
    SOURCE_DIR="$DEFAULT_SOURCE_DIR"
    INSTALL_DIR="$DEFAULT_INSTALL_DIR"
    PRINTER_DATA="$DEFAULT_PRINTER_DATA"
    SERVICE_NAME="$DEFAULT_SERVICE_NAME"
    RUN_USER="$USER"
    SKIP_BUILD=false
    SKIP_SERVICE=false
    BUILD_ONLY=false
    AUTO_YES=false

    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_usage
                exit 0
                ;;
            -s|--source)
                SOURCE_DIR="$2"
                shift 2
                ;;
            -i|--install)
                INSTALL_DIR="$2"
                shift 2
                ;;
            -d|--data)
                PRINTER_DATA="$2"
                shift 2
                ;;
            -n|--name)
                SERVICE_NAME="$2"
                shift 2
                ;;
            -u|--user)
                RUN_USER="$2"
                shift 2
                ;;
            --skip-build)
                SKIP_BUILD=true
                shift
                ;;
            --skip-service)
                SKIP_SERVICE=true
                shift
                ;;
            --build-only)
                BUILD_ONLY=true
                shift
                ;;
            -y|--yes)
                AUTO_YES=true
                shift
                ;;
            *)
                print_error "未知选项: $1"
                show_usage
                exit 1
                ;;
        esac
    done

    # 展开路径中的 ~
    SOURCE_DIR="${SOURCE_DIR/#\~/$HOME}"
    INSTALL_DIR="${INSTALL_DIR/#\~/$HOME}"
    PRINTER_DATA="${PRINTER_DATA/#\~/$HOME}"

    # 如果指定了其他用户，调整路径
    if [ "$RUN_USER" != "$USER" ]; then
        local user_home=$(eval echo ~$RUN_USER)
        INSTALL_DIR="${INSTALL_DIR/$HOME/$user_home}"
        PRINTER_DATA="${PRINTER_DATA/$HOME/$user_home}"
    fi

    # 显示标题
    print_header

    # 显示配置
    print_info "配置信息:"
    print_info "  源码目录: $SOURCE_DIR"
    print_info "  安装目录: $INSTALL_DIR"
    print_info "  数据目录: $PRINTER_DATA"
    print_info "  服务名称: $SERVICE_NAME"
    print_info "  运行用户: $RUN_USER"
    echo ""

    # 确认
    if [ "$AUTO_YES" != true ]; then
        read -p "是否继续? (y/N) " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            print_info "已取消"
            exit 0
        fi
    fi

    # 检查源码目录
    if [ ! -d "$SOURCE_DIR" ]; then
        print_error "源码目录不存在: $SOURCE_DIR"
        exit 1
    fi

    # 执行构建流程
    if [ "$SKIP_BUILD" = false ]; then
        check_dependencies
        check_source_modified
        build_c_helper
        build_nuitka
        setup_deployment
    else
        print_warning "跳过编译步骤"
        # 查找已有的构建输出
        if [ -d "$INSTALL_DIR" ]; then
            BUILD_OUTPUT_DIR="$INSTALL_DIR"
            print_info "使用已有的二进制文件: $INSTALL_DIR"
        else
            print_error "未找到已有的二进制文件: $INSTALL_DIR"
            exit 1
        fi
    fi

    # 执行部署流程
    if [ "$BUILD_ONLY" = false ]; then
        if [ "$SKIP_BUILD" = false ]; then
            install_binary
        fi

        # 创建目录结构
        create_directory_structure

        test_binary

        if [ "$SKIP_SERVICE" = false ]; then
            create_systemd_service
        else
            print_warning "跳过 systemd 服务创建"
        fi

        show_summary
    else
        print_success "仅编译模式，构建输出: $BUILD_OUTPUT_DIR"
    fi
}

# 运行主程序
main "$@"
