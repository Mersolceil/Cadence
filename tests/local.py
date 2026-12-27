from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
import assistant as a

with TemporaryDirectory() as d:
    p = Path(d) / 'test.txt'
    p.write_bytes("合成样词\thcyc\r\n".encode())
    assert not a.add(p, 'hcyc', '合成样词')
    try:
        a.add(p, 'bqcs', '#标签')
        raise AssertionError('comment accepted')
    except ValueError as exc:
        assert '#' in str(exc)
    assert p.read_bytes() == "合成样词\thcyc\r\n".encode()
    assert a.add(p, 'csharp', 'C#')
    p.write_text('')
    assert a.add(p,'test','测试')
    assert not a.add(p,'test','测试')
    assert p.read_text().strip() == '测试\ttest\t1000'

with TemporaryDirectory() as d, patch('http.client.HTTPSConnection') as conn, patch.object(a,'USAGE',Path(d)/'usage.json'):
    resp = conn.return_value.getresponse.return_value
    resp.status = 200
    resp.read.return_value = '{"choices":[{"message":{"content":"测试"}}]}'.encode()
    assert a.cloud('ceshi','fake') == '测试'
    conn.assert_called_once_with('api.deepseek.com',timeout=12)
    conn.return_value.request.assert_called_once()
    args = conn.return_value.request.call_args.args
    assert args[:2] == ('POST','/chat/completions')
    body = a.json.loads(args[2])
    assert body['max_tokens'] == 48 and body['model'] == 'deepseek-flash'
    assert body['thinking']['type'] == 'disabled'
    assert 'ceshi' not in a.USAGE.read_text()
    state = a.json.loads(a.USAGE.read_text())
    assert state['count'] == 1
    state['count'] = 20
    a.USAGE.write_text(a.json.dumps(state))
    try:
        a.cloud('ceshi','fake')
        raise AssertionError('limit ignored')
    except ValueError as exc:
        assert '20' in str(exc)
    conn.return_value.request.assert_called_once()
