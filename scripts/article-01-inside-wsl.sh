#!/usr/bin/env bash
# 第 01 篇正文序列字面重放——只拿输出，无诊断无断言（2026-12-28 按用户指示简化）
# 与 articles/01-安装与国内加速配置.md 正文同步；workflow 以 stdin 灌入 wsl，非 root tester 身份运行。
# 仅两处非交互适配（与正文不同处，行内注明）：python315 用 --command 拿版本即出；search 截断防爆日志。

echo "=== [1/5] 前置依赖 ==="
sudo apt update
sudo apt install -y curl xz-utils

echo "=== [2/5] 安装（--daemon 多用户；stdin 已切断防安装器提示吃脚本）==="
curl -L https://mirrors.tuna.tsinghua.edu.cn/nix/latest/install | sh -s -- --daemon --no-channel-add </dev/null
echo "--- installer rc=$? ---"

echo "=== [3/5] 系统白名单 /etc/nix/nix.conf ==="
sudo mkdir -p /etc/nix
sudo tee -a /etc/nix/nix.conf > /dev/null <<'EOF'
trusted-substituters = https://mirrors.cernet.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store 
EOF

echo "=== [4/5] 个人配置 ~/.config/nix/nix.conf ==="
mkdir -p ~/.config/nix
cat >> ~/.config/nix/nix.conf <<'EOF'
substituters = https://mirrors.cernet.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store 
experimental-features = nix-command flakes 
EOF

echo "=== [5/5] registry + 试吃 ==="
nix registry add nixpkgs "git+https://gh-proxy.org/https://github.com/NixOS/nixpkgs?ref=nixos-26.11&shallow=1"

nix run nixpkgs#hello

# 正文为交互式 `nix shell nixpkgs#python315`；无头环境用 --command 等价拿输出后退出
nix shell nixpkgs#python315 --command python3 --version

nix search nixpkgs hello | head -20   # 正文无 head；rig 截断防爆日志

echo "=== 重放完成 ==="
