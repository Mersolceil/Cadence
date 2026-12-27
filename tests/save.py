"""Exercise both local save entry points with a synthetic HOME and no input method."""
from pathlib import Path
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
