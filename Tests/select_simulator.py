import json, re
from pathlib import Path

def select(data):
    devices=[]
    for runtime, rows in data['devices'].items():
        match=re.search(r'\.iOS-(\d+)-(\d+)(?:-(\d+))?(?:-|$)',runtime)
        if not match: continue
        parts=tuple(int(x) for x in match.groups() if x is not None)
        version='.'.join(map(str,parts))
        for d in rows:
            if d.get('isAvailable') and d['name'].startswith('iPhone'):
                devices.append((version,parts,d,runtime))
    if not devices: raise ValueError('No available iPhone simulator')
    def score(item):
        version,parts,d,_=item
        return (version=='27.4' or version.startswith('27.4.'), 'duo' in d['name'].lower(),parts,'pro max' in d['name'].lower())
    version,parts,d,runtime=max(devices,key=score)
    return {'name':d['name'],'runtime':version,'runtime_identifier':runtime,'udid':d['udid'],
            'exact_iOS_27_4':version=='27.4' or version.startswith('27.4.'),'duo_available':'duo' in d['name'].lower()}

if __name__=='__main__':
    selection=select(json.loads(Path('artifacts/simulators.json').read_text()))
    Path('artifacts/simulator-selection.json').write_text(json.dumps(selection,indent=2)+'\n')
    print('udid='+selection['udid'])
