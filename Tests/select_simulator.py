import json, os
from pathlib import Path
data=json.loads(Path('artifacts/simulators.json').read_text())
devices=[]
for runtime, rows in data['devices'].items():
    if '.iOS-' not in runtime: continue
    version=runtime.split('.iOS-')[1].replace('-', '.')
    for d in rows:
        if d.get('isAvailable') and d['name'].startswith('iPhone'):
            devices.append((version,d))
if not devices: raise SystemExit('No available iPhone simulator')
def score(item):
    version,d=item
    parts=tuple(int(x) for x in version.split('.'))
    return (version=='27.4', 'duo' in d['name'].lower(),parts, 'pro max' in d['name'].lower())
version,d=max(devices,key=score)
selection={'name':d['name'],'runtime':version,'udid':d['udid'],'exact_iOS_27_4':version=='27.4','duo_available':'duo' in d['name'].lower()}
Path('artifacts/simulator-selection.json').write_text(json.dumps(selection,indent=2)+'\n')
print('udid='+d['udid'])
