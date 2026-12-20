import json, time, uuid
import redis, psycopg
def test_worker_replaces_choice():
    q=redis.Redis(host='redis')
    key=uuid.uuid4().hex[:16]
    with psycopg.connect("host=db user=postgres password=postgres",autocommit=True) as db:
        for v in 'ab':
            q.rpush('votes',json.dumps(dict(voter_id=key,vote=v)))
            for i in range(60):
                try:
                    if db.execute('SELECT vote FROM votes WHERE id=%s',(key,)).fetchall()==[(v,)]: break
                except psycopg.errors.UndefinedTable:
                    pass
                time.sleep(.5)
            else: raise AssertionError("Worker failed to persist "+v)
        db.execute('DELETE FROM votes WHERE id=%s',(key,))
