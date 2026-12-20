import json,ssl,urllib.request,os
from http.server import HTTPServer,BaseHTTPRequestHandler
base='/var/run/secrets/kubernetes.io/serviceaccount/'
ctx=ssl.create_default_context(cafile=base+'ca.crt')
ns=open(base+'namespace').read()
def read(prefix):
    url='https://kubernetes.default.svc'+prefix+'/namespaces/'+ns+'/pods'
    req=urllib.request.Request(url,headers={'Authorization':'Bearer '+open(base+'token').read()})
    return json.load(urllib.request.urlopen(req,context=ctx,timeout=4))['items']
def quantity(x):
    for suffix,factor in [('Ki',1024),('Mi',1048576),('Gi',1073741824),('n',1e-9),('u',1e-6),('m',.001)]:
        if x.endswith(suffix):return float(x[:-len(suffix)])*factor
    return float(x)
class Metrics(BaseHTTPRequestHandler):
    def do_GET(self):
        rows=[]
        def add(key,val): rows.append('lab_'+key+'{pod="'+name+'"} '+str(val))
        for pod in read('/api/v1'):
            name=pod['metadata']['name']
            states=pod['status'].get('containerStatuses',[])
            add('restarts',sum(x['restartCount'] for x in states))
            add('ready',int(bool(states) and all(x['ready'] for x in states)))
            add('running',int(pod['status']['phase']=='Running'))
        try:
            for pod in read('/apis/metrics.k8s.io/v1beta1'):
                name=pod['metadata']['name']
                for key in ['cpu','memory']:
                    add(key,sum(quantity(c['usage'][key]) for c in pod['containers']))
        except Exception as err: print(err,flush=True)
        self.send_response(200)
        self.send_header('Content-Type','text/plain; version=0.0.4')
        self.end_headers()
        self.wfile.write(('\n'.join(rows)+'\n').encode())
HTTPServer(('',9100),Metrics).serve_forever()
