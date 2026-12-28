"""Exercise both local save entry points with a synthetic HOME and no input method."""
from pathlib import Path
import os
from tempfile import TemporaryDirectory
import subprocess

root = Path(__file__).resolve().parents[1]
for mode in ('missing', 'false', 'true'):
    for app in (True, False):
        with TemporaryDirectory() as tmp:
            home = Path(tmp)
            terms = home / 'Library/Rime/custom_phrase.txt'
            terms.parent.mkdir(parents=True)
            terms.touch()
            engine = home / 'Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel'
            if mode != 'missing':
                engine.parent.mkdir(parents=True)
                engine.symlink_to('/usr/bin/' + mode)
            cmd = ['/usr/bin/python3', '-I', 'assistant.py', '--app'] if app else ['/bin/bash', 'Cadence.command']
            data = '["hcsl","合成示例",null]' if app else 'hcsl\n合成示例\n'
            result = subprocess.run(cmd, cwd=root, env={'HOME':tmp,'PATH':'/usr/bin:/bin'},
                                    input=data, text=True, capture_output=True, timeout=5)
            assert terms.read_text().strip() == '合成示例\thcsl\t1000'
            print(mode, cmd[-1], result.returncode, result.stdout.strip(), flush=True)
            assert result.returncode == 0 and '已保存' in result.stdout
            assert ('重新部署' in result.stdout) == (mode != 'true')

# Missing or unreadable personal dictionaries must not silently create/overwrite
# user data, and both entry points should explain how to recover.
for app in (True, False):
    for state in ('missing-dir', 'missing-file', 'invalid-utf8', 'directory', 'unreadable'):
        if state == 'unreadable' and os.geteuid() == 0:
            continue
        with TemporaryDirectory() as tmp:
            terms = Path(tmp) / 'Library/Rime/custom_phrase.txt'
            if state != 'missing-dir':
                terms.parent.mkdir(parents=True)
            if state == 'invalid-utf8':
                terms.write_bytes(b'\xff\xfe')
            elif state == 'directory':
                terms.mkdir()
            elif state == 'unreadable':
                terms.write_text('旧词条\tjc\t1000\n', encoding='utf-8')
                terms.chmod(0)
            cmd = ['/usr/bin/python3', '-I', 'assistant.py', '--app'] if app else ['/bin/bash', 'Cadence.command']
            data = '["hcsl","合成示例",null]' if app else 'hcsl\n合成示例\n'
            result = subprocess.run(cmd, cwd=root, env={'HOME':tmp,'PATH':'/usr/bin:/bin'},
                                    input=data, text=True, capture_output=True, timeout=5)
            assert result.returncode == 1, (state, result.stdout)
            assert ('权限' if state == 'unreadable' else '恢复') in result.stdout, (state, result.stdout)
            if state == 'invalid-utf8':
                assert 'UTF-8' in result.stdout
                assert terms.read_bytes() == b'\xff\xfe'
            elif state == 'directory':
                assert terms.is_dir()
            elif state == 'unreadable':
                terms.chmod(0o600)
                assert terms.read_text() == '旧词条\tjc\t1000\n'
            else:
                assert not terms.exists()
            print(state, cmd[-1], 'recovery guidance; original data preserved')

            # Simulate the user explicitly restoring the dictionary, then retry.
            if state == 'directory':
                terms.rmdir()
            terms.parent.mkdir(parents=True, exist_ok=True)
            terms.write_text('旧词条\tjc\t1000\n', encoding='utf-8')
            result = subprocess.run(cmd, cwd=root, env={'HOME':tmp,'PATH':'/usr/bin:/bin'},
                                    input=data, text=True, capture_output=True, timeout=5)
            assert result.returncode == 0 and '已保存' in result.stdout
            assert terms.read_text().splitlines() == ['旧词条\tjc\t1000', '', '合成示例\thcsl\t1000']
