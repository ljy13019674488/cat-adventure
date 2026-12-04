#!/bin/zsh
set -u
BASE="$(cd "$(dirname "$0")" && pwd)"
if ! command -v python3 >/dev/null 2>&1; then
  echo '未找到 Python 3。请先安装 Python 3，再双击此文件。'
  echo '也可以把本目录部署到普通静态网站，通过 HTTPS 打开。'
  read -r '?按回车关闭窗口。'
  exit 1
fi
python3 "$BASE/serve.py" "$@"
RESULT=$?
if [[ $RESULT -ne 0 ]]; then
  echo '启动失败，请查看上方提示。'
  read -r '?按回车关闭窗口。'
fi
exit $RESULT
