#!/bin/bash
# extract-sysroot-from-toolchain.sh

# 配置参数
TOOLCHAIN_DIR="/usr/local/arm-2019.12"
SYSROOT_DIR="/home/light/Documents/sysroot"
TARGET_ARCH="arm-none-linux-gnueabihf"

echo "=== 从预编译工具链提取 Sysroot ==="

# 1. 查找工具链中的 sysroot 目录
# 常见位置
POSSIBLE_PATHS=(
    "${TOOLCHAIN_DIR}/${TARGET_ARCH}/sysroot"
    "${TOOLCHAIN_DIR}/${TARGET_ARCH}/libc"
    "${TOOLCHAIN_DIR}/sysroot"
    "${TOOLCHAIN_DIR}/arm-linux-gnueabihf/libc"
)

for path in "${POSSIBLE_PATHS[@]}"; do
    if [ -d "$path" ]; then
        echo "找到 sysroot: $path"
        SYSROOT_SRC="$path"
        break
    fi
done

if [ -z "$SYSROOT_SRC" ]; then
    echo "错误: 在工具链中未找到 sysroot 目录"
    echo "尝试手动查找:"
    find "$TOOLCHAIN_DIR" -name "libc.so.6" -type f 2>/dev/null | head -5
    exit 1
fi

# 2. 创建目标 sysroot 目录
mkdir -p "$SYSROOT_DIR"
echo "目标 sysroot 目录: $SYSROOT_DIR"

# 3. 复制 sysroot 内容
echo "复制 sysroot 内容..."
cp -r "$SYSROOT_SRC"/* "$SYSROOT_DIR/" 2>/dev/null || true

# 4. 检查关键文件是否存在
check_essential_files() {
    local missing=0
    local files=(
        "$SYSROOT_DIR/lib/libc.so.6"
        "$SYSROOT_DIR/usr/include/stdio.h"
        "$SYSROOT_DIR/usr/lib/libstdc++.so.6"
    )
    
    for file in "${files[@]}"; do
        if [ ! -e "$file" ]; then
            echo "警告: 缺少关键文件 $file"
            missing=$((missing + 1))
        fi
    done
    
    if [ $missing -eq 0 ]; then
        echo "✓ Sysroot 基本文件完整"
    else
        echo "⚠ Sysroot 缺少 $missing 个关键文件"
    fi
}

check_essential_files

# 5. 验证提取的 sysroot
echo -e "\n=== 验证提取的 Sysroot ==="
echo "1. 检查架构:"
find "$SYSROOT_DIR/lib" -name "*.so" -exec file {} \; | head -3

echo -e "\n2. 检查 GCC 与 sysroot 的兼容性:"
cat > /tmp/test_sysroot.c << 'EOF'
#include <stdio.h>
#include <stddef.h>
int main() {
    printf("Sysroot test successful!\n");
    printf("Pointer size: %zu bytes\n", sizeof(void*));
    return 0;
}
EOF

# 使用工具链编译器测试 sysroot
if command -v ${TARGET_ARCH}-gcc &> /dev/null; then
    ${TARGET_ARCH}-gcc /tmp/test_sysroot.c --sysroot="$SYSROOT_DIR" -o /tmp/test_sysroot
    if [ $? -eq 0 ]; then
        echo "✓ 编译器能正确使用 sysroot"
        file /tmp/test_sysroot
    else
        echo "✗ 编译器无法使用 sysroot"
    fi
    rm -f /tmp/test_sysroot
fi

rm -f /tmp/test_sysroot.c

echo -e "\n=== Sysroot 提取完成 ==="
echo "位置: $SYSROOT_DIR"
echo "大小: $(du -sh "$SYSROOT_DIR" | cut -f1)"
