import csv,pathlib
def result(name):
    lines=pathlib.Path('reports/'+name+'.log').read_text().splitlines()
    start=next(i for i,line in enumerate(lines) if 'Request Count' in line and 'Failure Count' in line)
    return next(r for r in csv.DictReader(lines[start:]) if r['Name']=='Aggregated')
print('| Scenario | Requests | Failures | Requests/s | p95 ms |')
print('|---|---:|---:|---:|---:|')
for name in ['normal','fixed','scaled']:
    r=result(name)
    print('|',name,'|',r['Request Count'],'|',r['Failure Count'],'|',round(float(r['Requests/s']),2),'|',r['95%'],'|')
