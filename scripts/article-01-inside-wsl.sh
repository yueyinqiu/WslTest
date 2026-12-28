#!/usr/bin/env bash
# 《Nix 安装教程（2026）》第 01 篇实测脚本（WSL 内执行）
# 用法：bash -s -- main|fallback（workflow 以 stdin 灌入；以非 root tester 身份运行）
#   main     = systemd 已启用路径（文章主路径，--daemon 应成功）
#   fallback = 无 systemd 路径（--daemon 应报错，随后按文章「报错了」节走 --no-daemon）
# 各命令与文章正文保持一致；RESULT_* / [S*] 回显是日志扫描锚点。

set +e   # 本脚本刻意观察失败路径，关掉任何继承的 errexit

MODE="${1:-fallback}"

echo "############ [S0] 环境信息 ############"
echo "whoami=$(whoami) uid=$(id -u)"
if [ "$(id -u)" != "0" ]; then echo "RESULT_NONROOT=PASS"; else echo "RESULT_NONROOT=FAIL(应以非 root 运行)"; fi
head -2 /etc/os-release
echo "kernel=$(uname -r)"
echo "PID1=$(ps -p 1 -o comm=)"
echo "systemd_is_running=$(systemctl is-system-running 2>&1)"
command -v sudo >/dev/null && echo "sudo=PRESENT" || echo "sudo=MISSING"

echo "############ [S1] 前置依赖（文章①第一行，缺才装） ############"
NEED=""
command -v curl >/dev/null || NEED="$NEED curl"
command -v xz >/dev/null || NEED="$NEED xz-utils"
if [ -n "$NEED" ]; then
  echo "缺:$NEED -> apt 安装（文章①第一行行为）"
  sudo apt update -qq && sudo apt install -y $NEED ca-certificates && echo "RESULT_APT=OK" || echo "RESULT_APT=FAIL"
else
  echo "curl/xz 已存在（文章该行标注为『缺才需要』，符合预期即跳过）"
fi

echo "############ [S2] 安装命令（$MODE 路径） ############"
run_install() { # $1=模式flag $2=日志标签；stdin 一律 </dev/null：防安装器交互提示吃掉脚本自身的 stdin（脚本正从 stdin 读！）
  local t0=$(date +%s) rc=0
  timeout 300 bash -c "sh <(curl -L https://mirrors.tuna.tsinghua.edu.cn/nix/latest/install) $1 --no-channel-add" </dev/null > /tmp/install-$2.log 2>&1 || rc=$?
  echo "--- $2 rc=$rc elapsed=$(( $(date +%s)-t0 ))s；输出尾部如下 ---"
  tail -25 /tmp/install-$2.log
  return $rc
}

if [ "$MODE" = main ]; then
  if run_install "--daemon" daemon; then echo "RESULT_DAEMON=PASS(主路径符合预期)"; else echo "RESULT_DAEMON=FAIL(主路径意外失败!rc=$?)"; fi
else
  if run_install "--daemon" daemon; then echo "RESULT_DAEMON=UNEXPECTED_PASS(无 systemd 竟成功?)"; else echo "RESULT_DAEMON=FAIL(符合预期，报错原文见上——用于校准文章「报错了」文案)"; fi
  if run_install "--no-daemon" nodaemon; then echo "RESULT_NODAEMON=PASS(文章兜底路径可用)"; else echo "RESULT_NODAEMON=FAIL(兜底也失败!rc=$?)"; fi
fi

echo "############ [S3] shell 环境重载 + 版本（文章说重开终端；这里 source 初始化文件模拟，并记录被改了哪些文件） ############"
for f in "$HOME/.profile" "$HOME/.bashrc"; do
  if [ -f "$f" ]; then echo "--- $f 中 nix 相关行:"; grep -n 'nix' "$f" | head -3; . "$f" >/dev/null 2>&1; fi
done
command -v nix >/dev/null || export PATH="$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:$PATH"
nix --version && echo "RESULT_VERSION=OK" || echo "RESULT_VERSION=FAIL"

echo "############ [S4] 国内加速三件套（与文章②逐字一致） ############"
nix registry add nixpkgs "git+https://gh-proxy.org/https://github.com/NixOS/nixpkgs?ref=nixos-26.11&shallow=1" && echo "RESULT_REGISTRY_ADD=OK" || echo "RESULT_REGISTRY_ADD=FAIL"
echo "--- nix registry list（前3行，输出样式观察点）---"; nix registry list 2>&1 | head -3

sudo mkdir -p /etc/nix && sudo tee -a /etc/nix/nix.conf > /dev/null <<'EOF'
trusted-substituters = https://mirror.nju.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store https://mirrors.cernet.edu.cn/nix-channels/store https://mirrors.ustc.edu.cn/nix-channels/store
EOF

mkdir -p ~/.config/nix && cat >> ~/.config/nix/nix.conf <<'EOF'
substituters = https://mirror.nju.edu.cn/nix-channels/store https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store https://mirrors.cernet.edu.cn/nix-channels/store https://mirrors.ustc.edu.cn/nix-channels/store
experimental-features = nix-command flakes
EOF

echo "--- /etc/nix/nix.conf（系统白名单）---"; sudo cat /etc/nix/nix.conf 2>/dev/null | head -5
echo "--- ~/.config/nix/nix.conf（个人配置）---"; head -5 ~/.config/nix/nix.conf

echo "############ [S5] 试吃三条（计时 = 页脚数据素材） ############"
echo "--- nix run nixpkgs#hello（首拉计时）---"
T0=$(date +%s%N); timeout 300 nix run nixpkgs#hello > /tmp/taste-run.log 2>&1 </dev/null; RC=$?; T1=$(date +%s%N)
echo "rc=$RC elapsed=$(( (T1-T0)/1000000 ))ms"; tail -8 /tmp/taste-run.log

echo "--- 第二次运行计时 ---"
T0=$(date +%s%N); timeout 60 nix run nixpkgs#hello >/dev/null 2>&1 </dev/null; RC2=$?; T1=$(date +%s%N)
echo "rc=$RC2 elapsed=$(( (T1-T0)/1000000 ))ms"

echo "--- nix shell nixpkgs#python3（--command 模拟进出交互会话）---"
timeout 300 nix shell nixpkgs#python3 --command bash -c 'echo IN_SHELL; python3 --version' > /tmp/taste-shell.log 2>&1 </dev/null; echo "rc=$?"; tail -5 /tmp/taste-shell.log

echo "--- nix search nixpkgs hello ---"
timeout 300 nix search nixpkgs hello 2>&1 </dev/null | head -5

echo "############ [S6] 汇总证据 ############"
echo "--- copying path 行（信任放行+镜像替换的核心证据；个人配置 substituters 生效的直接证明）---"
grep -h 'copying path' /tmp/taste-run.log /tmp/taste-shell.log /tmp/install-*.log 2>/dev/null | head -8 || echo "(未捕获到 copying path——查 S4/S5)"
echo "DONE_ALL_SECTIONS"
