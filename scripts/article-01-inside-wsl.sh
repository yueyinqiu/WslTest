#!/usr/bin/env bash
# 第 01 篇正文序列逐字重放（2026-12-28 用户指示：as-is，零适配）
# 与 articles/01-安装与国内加速配置.md 正文同步；workflow 经 stdin 灌入 wsl，以非 root tester 运行。

echo "=== [1/5] 前置依赖 ==="
sudo apt update
sudo apt install -y curl xz-utils

echo "=== [2/5] 安装 ==="
curl -L https://mirrors.tuna.tsinghua.edu.cn/nix/latest/install | sh -s -- --daemon --no-channel-add
nix --version

echo "=== [3/5] 系统白名单 ==="
sudo mkdir -p /etc/nix
sudo tee -a /etc/nix/nix.conf > /dev/null <<'EOF'
trusted-substituters = https://mirrors.cernet.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store
EOF

echo "=== [4/5] 个人配置 ==="
mkdir -p ~/.config/nix
cat >> ~/.config/nix/nix.conf <<'EOF'
substituters = https://mirrors.cernet.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store
experimental-features = nix-command flakes
EOF

echo "=== [5/5] registry + 试吃 ==="
nix registry add nixpkgs "git+https://gh-proxy.org/https://github.com/NixOS/nixpkgs?ref=nixos-26.11&shallow=1"

nix run nixpkgs#hello
nix shell nixpkgs#python315
nix search nixpkgs hello

echo "=== 重放完成 ==="
