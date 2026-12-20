import json
from unittest.mock import patch
from app import app

def test_page():
    r = app.test_client().get('/')
    assert r.status_code == 200 and b'Cats' in r.data and b'Dogs' in r.data

def test_change_keeps_identity():
    c = app.test_client()
    with patch("app.get_redis") as redis:
        for choice in 'ab':
            assert c.post('/', data={'vote': choice}).status_code == 200
        calls = redis.return_value.rpush.call_args_list
        assert [x.args[0] for x in calls] == ['votes','votes']
        rows = [json.loads(x.args[1]) for x in calls]
        assert [r['vote'] for r in rows] == ['a','b']
        assert rows[0]['voter_id'] and rows[0]['voter_id'] == rows[1]['voter_id']
