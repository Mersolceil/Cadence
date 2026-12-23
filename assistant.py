"""Local term editor. Network access requires a separate explicit action."""
import getpass
import http.client
import json
from pathlib import Path
import re
import signal
import subprocess
from urllib.parse import urlsplit

HOME = Path.home() / "Library"
TERMS = HOME / "Rime/custom_phrase.txt"
ENGINE = HOME / "Input Methods/Squirrel.app/Contents/MacOS/Squirrel"


def payload(code, model):
    if not re.fullmatch("[a-z]{2,64}", code) or not re.fullmatch(r"[\w./:-]{1,80}", model):
        raise ValueError("请检查拼音和模型名")
    return {"model": model, "max_tokens": 48, "stream": False, "n": 1,
            "messages": [{"role": "system", "content": "将可能有错拼的中文全拼还原为一个最可能的中文或技术术语。只输出这个词，不要解释。"},
                         {"role": "user", "content": code}]}


def cloud(code):
    url = urlsplit(input("完整 HTTPS Chat Completions 地址（无查询参数）> ").strip())
    if (url.scheme != "https" or not url.hostname or url.username is not None
            or url.query or url.fragment or not url.path.endswith("/chat/completions")):
        raise ValueError("地址不符合要求")
    data = payload(code, input("模型名 > ").strip())
    print("仅此一次，超时 12 秒，不重试。会发送以下请求到", url.geturl())
    print(json.dumps(data, ensure_ascii=False))
    print("费用取决于服务商，无法保证金额上限。请先在供应商设置预算。")
    if input("确认发送并接受可能的费用请输入 SEND > ") != "SEND":
        return ""
    token = getpass.getpass("临时 API Key（不保存）> ")
    if not token:
        return ""
    conn = http.client.HTTPSConnection(url.hostname, url.port, timeout=12)
    def timeout(*_):
        raise TimeoutError
    signal.signal(signal.SIGALRM, timeout)
    signal.alarm(12)
    try:
        conn.request("POST", url.path, json.dumps(data).encode(),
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
    with path.open("r+", encoding="utf-8") as f:
        if any(line.split("\t")[:2] == [term, code] for line in f):
            return False
        f.seek(0, 2)
        f.write(f"\n{term}\t{code}\t1000\n")
    return True


def main():
    if not TERMS.is_file():
        raise ValueError("请先安装清拼")
    code = input("输入全拼或自定义简码（2 至 64 个字母）> ").strip().lower()
    term = input("输入要保存的词，或留空进入可选云端查询 > ").strip()
    if not term:
        term = cloud(code)
        if not term or not term.isprintable() or input(f"建议词 {term}，输入 y 保存 > ") != "y":
            return
    if add(TERMS, code, term):
        print("已写入个人词库。若未生效，请在鼠须管菜单点「重新部署」。")
        subprocess.run([str(ENGINE), "--reload"], check=True)
    else:
        print("已有这个词。")


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        print("已取消")
    except Exception as e:
        print("操作失败，未重试。", type(e).__name__)
        if isinstance(e, ValueError) and type(e) is ValueError:
            print(e)
        raise SystemExit(1)
