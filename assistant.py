"""Local term editor. Network access requires a separate explicit action."""
import getpass
import json
from pathlib import Path
import re
import signal
import subprocess
import os, sys, fcntl
from datetime import date

HOME = Path.home() / "Library"
TERMS = HOME / "Rime/custom_phrase.txt"
ENGINE = HOME / "Input Methods/Squirrel.app/Contents/MacOS/Squirrel"


MODEL = "deepseek-flash"
HOST = "api.deepseek.com"
USAGE = HOME / "Application Support/Cadence/usage.json"

def payload(code):
    if not re.fullmatch("[a-z]{2,64}", code):
        raise ValueError("请检查拼音")
    return {"model": MODEL, "max_tokens": 48, "stream": False,
            "thinking": {"type": "disabled"},
            "messages": [{"role": "system", "content": "将有可能错拼的全拼解码为自然中文词语或完整句子。识别技术名词，保留英文标准大小写。只输出一个答案，不加标点和解释。"},
                         {"role": "user", "content": code}]}


def reserve(path):
    path.parent.mkdir(mode=0o700, exist_ok=True, parents=True)
    day = date.today().isoformat()
    with path.with_suffix(".lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        count = 0
        if path.exists():
            try:
                state = json.loads(path.read_text(encoding="utf-8"))
                recorded_day = state["day"]
                recorded_count = state["count"]
                if (date.fromisoformat(recorded_day).isoformat() != recorded_day
                        or type(recorded_count) is not int or not 0 <= recorded_count <= 20):
                    raise ValueError
                if recorded_day > day:
                    raise ValueError
                if recorded_day == day:
                    count = recorded_count
            except (OSError, TypeError, ValueError, KeyError):
                raise ValueError("云端查询用量记录无法读取或已损坏，请检查 usage.json 或恢复备份；未发送请求。") from None
        if count >= 20:
            raise ValueError("已达每日 20 次上限")
        tmp = path.with_suffix(".tmp")
        tmp.write_text(json.dumps({"day":day, "count":count+1}))
        tmp.replace(path)


def cloud(code, token):
    data = payload(code)
    if not token or not token.isascii() or not token.isprintable():
        raise ValueError("请填写有效的 DeepSeek API Key")
    reserve(USAGE)
    import http.client
    conn = http.client.HTTPSConnection(HOST, timeout=12)
    def timeout(*_):
        raise TimeoutError
    signal.signal(signal.SIGALRM, timeout)
    signal.alarm(12)
    try:
        conn.request("POST", "/chat/completions", json.dumps(data).encode(),
                     {"Authorization": "Bearer " + token, "Content-Type": "application/json"})
        response = conn.getresponse()
        if response.status != 200:
            raise ValueError("HTTP %s" % response.status)
        return json.loads(response.read(32768))["choices"][0]["message"]["content"].strip()
    finally:
        signal.alarm(0)
        conn.close()


def add(path, code, term):
    if not re.fullmatch("[a-z]{2,64}", code) or not re.fullmatch(r"[\w.+#\-\u4e00-\u9fff]{1,48}", term):
        raise ValueError("请使用小写字母编码和不含空白的短词")
    if term.startswith("#"):
        raise ValueError("词条不能以 # 开头，Rime 会将其视为注释")
    with path.open("r+", encoding="utf-8") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        if any(line.rstrip("\r\n").split("\t")[:2] == [term, code] for line in f):
            return False
        f.seek(0, 2)
        f.write(f"\n{term}\t{code}\t1000\n")
    return True


def require_terms_file():
    if not TERMS.parent.is_dir():
        raise ValueError("找不到 Rime 数据目录，请先安装 Cadence 或恢复备份。")
    if not TERMS.is_file():
        raise ValueError("找不到可用的 custom_phrase.txt。请恢复个人词库备份；如确认无需旧词条，可创建 UTF-8 空文件。")


def save(code, term):
    require_terms_file()
    try:
        added = add(TERMS, code, term)
    except FileNotFoundError:
        raise ValueError("个人词库已不存在，请恢复 custom_phrase.txt 后重试。") from None
    except UnicodeDecodeError:
        raise ValueError("个人词库不是有效的 UTF-8 文本，请恢复备份或修正编码后重试。") from None
    except OSError:
        raise ValueError("无法读取或写入个人词库，请检查文件权限和磁盘空间。") from None
    if not added:
        return "这个词已存在"
    try:
        subprocess.run([str(ENGINE), "--reload"], check=True, stdout=subprocess.DEVNULL)
    except (OSError, subprocess.CalledProcessError):
        return "已保存到个人词库。自动重载失败，请在鼠须管菜单点「重新部署」。"
    return "已保存到个人词库"


def main():
    require_terms_file()
    code = input("输入全拼或自定义简码（2 至 64 个字母）> ").strip().lower()
    term = input("输入要保存的词，或留空进入可选云端查询 > ").strip()
    if not term:
        print("发送至 api.deepseek.com，一次计费请求，12 秒超时，不重试。")
        print(json.dumps(payload(code), ensure_ascii=False))
        if input("输入 SEND 确认 > ") != "SEND":
            return
        term = cloud(code, os.getenv("DEEPSEEK_API_KEY") or getpass.getpass("DeepSeek API Key > "))
        if not term or not term.isprintable() or input(f"建议词 {term}，输入 y 保存 > ") != "y":
            return
    print(save(code, term))


if __name__ == "__main__":
    try:
        if sys.argv[1:] in (["--app"], ["--inline"]):
            code, term, key = json.load(sys.stdin)
            if term is None:
                result = cloud(code, key)
                if not re.fullmatch(r"[\w.+# -]{1,64}" if sys.argv[1] == "--inline" else r"[\w.+#\-]{1,48}", result):
                    raise ValueError("返回结果不适合加词")
                print(result)
            else:
                print(save(code, term))
        else:
            main()
    except (KeyboardInterrupt, EOFError):
        print("已取消")
    except Exception as e:
        print("操作失败，未重试。", type(e).__name__)
        if isinstance(e, ValueError) and type(e) is ValueError:
            print(e)
        raise SystemExit(1)
