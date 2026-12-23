from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
import assistant as a

with TemporaryDirectory() as d:
    p = Path(d) / 'test.txt'
    p.touch()
    assert a.add(p,'test','测试')
    assert not a.add(p,'test','测试')
    assert p.read_text().strip() == '测试\ttest\t1000'

with patch('http.client.HTTPSConnection') as conn, patch('getpass.getpass',return_value='fake'), patch('builtins.input',side_effect=['https://example.invalid/v1/chat/completions','mock','SEND']):
    resp = conn.return_value.getresponse.return_value
    resp.status = 200
    resp.read.return_value = '{"choices":[{"message":{"content":"测试"}}]}'.encode()
    assert a.cloud('ceshi') == '测试'
    conn.return_value.request.assert_called_once()
    args = conn.return_value.request.call_args.args
    assert a.json.loads(args[2])['max_tokens'] == 48
