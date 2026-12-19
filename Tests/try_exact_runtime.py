"""Try the requested runtime only; preserve evidence if Apple does not offer it."""
import json, subprocess
from pathlib import Path
from select_simulator import select
path=Path('artifacts/simulators.json')
current=select(json.loads(path.read_text()))
log=Path('artifacts/ios-27.4-runtime-attempt.txt')
if current['exact_iOS_27_4']:
    log.write_text('iOS 27.4 already installed.\n')
else:
    with log.open('w') as f:
        f.write('Attempting exact iOS 27.4 simulator runtime using Xcode.\n'); f.flush()
        try:
            p=subprocess.run(['xcodebuild','-downloadPlatform','iOS','-buildVersion','27.4'],stdout=f,stderr=subprocess.STDOUT,timeout=150)
            f.write(f'\nDownload command exit: {p.returncode}\n')
        except subprocess.TimeoutExpired:
            f.write('\nExact runtime request exceeded 150 seconds.\n')
    # Detect the new runtime after the attempt. If no such device is installed, retain fallback.
    p=subprocess.run(['xcrun','simctl','list','devices','available','-j'],capture_output=True,text=True)
    if p.returncode==0:
        path.write_text(p.stdout)
    print(log.read_text()[-2800:])
