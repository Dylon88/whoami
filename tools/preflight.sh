#!/usr/bin/env bash
# 上传前自检：脱敏、密钥、内网地址、禁用词、大文件。
# 用法：bash tools/preflight.sh
# 退出码 0 = 全部通过；1 = 有阻断项。

set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

FAIL=0
note() { printf '%s\n' "$*"; }
ok()   { printf '  PASS  %s\n' "$*"; }
bad()  { printf '  FAIL  %s\n' "$*"; FAIL=1; }

# 要扫描的文件：仓库内文本文件，排除工具自身、审查清单、.git
FILES=$(find . -type f \
  -not -path './.git/*' \
  -not -path './tools/*' \
  -not -name 'REVIEW.md' \
  -not -name '.gitignore' \
  \( -name '*.md' -o -name '*.txt' -o -name '*.json' -o -name '*.yml' -o -name '*.yaml' \) \
  | sort)

note "扫描 $(echo "$FILES" | wc -l | tr -d ' ') 个文件"

# 1. 手机号
OWNER_PHONE='18767163399'
HITS=$(grep -En '(^|[^0-9])1[3-9][0-9]{9}([^0-9]|$)' $FILES 2>/dev/null | grep -v "$OWNER_PHONE")
if [ -n "$HITS" ]; then bad "发现本人号码之外的手机号："; echo "$HITS" | sed 's/^/        /'; else ok "手机号只有本人号码"; fi

# 2. 身份证 / 银行卡
HITS=$(grep -En '(^|[^0-9])[1-9][0-9]{16}[0-9Xx]([^0-9]|$)|(^|[^0-9])[0-9]{16,19}([^0-9]|$)' $FILES 2>/dev/null)
if [ -n "$HITS" ]; then bad "发现疑似身份证/银行卡号："; echo "$HITS" | sed 's/^/        /'; else ok "无身份证/银行卡号"; fi

# 3. 邮箱白名单
ALLOWED='50567000@qq.com'
HITS=$(grep -Eho '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' $FILES 2>/dev/null | grep -v "^${ALLOWED}$" | sort -u)
if [ -n "$HITS" ]; then bad "发现白名单外邮箱："; echo "$HITS" | sed 's/^/        /'; else ok "邮箱只在白名单内"; fi

# 4. 密钥特征
HITS=$(grep -En 'sk-[A-Za-z0-9]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{30,}|xox[baprs]-[0-9A-Za-z-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|eyJ[A-Za-z0-9_-]{20,}\.' $FILES 2>/dev/null)
if [ -n "$HITS" ]; then bad "发现密钥特征："; echo "$HITS" | sed 's/^/        /'; else ok "无密钥特征"; fi

# 5. 内网地址与本地端口
HITS=$(grep -En '127\.0\.0\.1|localhost:[0-9]+|192\.168\.[0-9]+\.[0-9]+|10\.[0-9]+\.[0-9]+\.[0-9]+|172\.(1[6-9]|2[0-9]|3[01])\.[0-9]+\.[0-9]+' $FILES 2>/dev/null)
if [ -n "$HITS" ]; then bad "发现内网地址 / 本地端口："; echo "$HITS" | sed 's/^/        /'; else ok "无内网地址"; fi

# 6. 私密话题关键词
HITS=$(grep -En '期望薪资|月薪|离职原因|身份证|银行卡|家庭住址|社保账号|薪酬包|offer 谈判|面试记录|候选人电话' $FILES 2>/dev/null)
if [ -n "$HITS" ]; then bad "出现私密话题词（确认是否该公开）："; echo "$HITS" | sed 's/^/        /'; else ok "无私密话题词"; fi

# 7. 禁用词（带 lint:allow-banned 标记的行、以及 profile.json 的禁用词字段本身豁免）
BANNED='赋能|闭环|抓手|生态位|护城河|降本增效|助力|打造|一站式|全方位|深度融合|值得注意的是|不难发现|众所周知|让我们一起'
HITS=$(grep -En "$BANNED" $FILES 2>/dev/null | grep -v 'lint:allow-banned' | grep -v '"bannedWords"')
if [ -n "$HITS" ]; then bad "出现禁用词："; echo "$HITS" | sed 's/^/        /'; else ok "无禁用词"; fi

# 8. 大文件与依赖目录
BIG=$(find . -type f -size +2M -not -path './.git/*' 2>/dev/null)
if [ -n "$BIG" ]; then bad "有超过 2MB 的文件："; echo "$BIG" | sed 's/^/        /'; else ok "无大文件"; fi
DIRS=$(find . -maxdepth 2 \( -name node_modules -o -name .venv -o -name dist \) -not -path './.git/*' 2>/dev/null)
if [ -n "$DIRS" ]; then bad "有依赖/构建目录："; echo "$DIRS" | sed 's/^/        /'; else ok "无依赖目录"; fi

# 9. 字数统计（给 AI 读的总量）
WORDS=$(cat $FILES 2>/dev/null | wc -m | tr -d ' ')
note "总字数：${WORDS}（建议 ≤ 12000）"

echo
if [ "$FAIL" -eq 0 ]; then
  note "结果：全部通过，可以提交。"
else
  note "结果：有阻断项，先改再提交。"
fi
exit "$FAIL"
