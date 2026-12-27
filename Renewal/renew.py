"""Personal Team wireless refresh for a pinned Dots build. Run from the installed copy."""
import datetime as dt
import fcntl
import os
from pathlib import Path
import plistlib
import subprocess
import sys
import time
import json

ROOT = Path.home()/'Library/Application Support/DotsRenewal'
CACHE = Path.home()/'Library/Developer/Xcode/UserData/Provisioning Profiles'
config = json.loads((ROOT/'config.json').read_text())
TEAM = config['team']
APP = config['app']
DEVICE = config['device']
if not all(isinstance(v,str) and v.strip() for v in (TEAM,APP,DEVICE)):
    raise ValueError("Missing renewal configuration")
WIDGET = APP + '.BluetoothIslandWidget'
IDS = {TEAM+'.'+v for v in [APP,WIDGET]}
OUT = ROOT/'Derived/Build/Products/Debug-iphoneos/Bluetooth-Island.app'
STATE = ROOT/'installed.json'
os.environ.update(DEVELOPER_DIR='/Applications/Xcode.app/Contents/Developer',PATH='/usr/bin:/bin:/usr/sbin:/sbin',LC_ALL='en_US.UTF-8')
os.umask(0o077)

def log(msg):
    print(dt.datetime.now().isoformat(timespec='seconds'),msg,flush=True)

def run(*args, timeout=60):
    p = subprocess.run(args,cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                       text=True,timeout=timeout)
    if p.returncode:
        errors = [l for l in p.stdout.splitlines() if 'error' in l.lower()]
        raise RuntimeError(' '.join(errors[:3])[:700] or p.stdout[-450:])
    return p.stdout

def profile(path):
    data = run('/usr/bin/security','cms','-D','-i',str(path))
    return plistlib.loads(data[data.index('<?xml'):data.index('</plist>')+8].encode())

def expires(app):
    result={}
    for path in [app, app/'PlugIns/BluetoothIslandWidget.appex']:
        p=profile(path/'embedded.mobileprovision')
        ident=p['Entitlements']['application-identifier']
        if ident not in IDS or DEVICE not in p['ProvisionedDevices']:
            raise RuntimeError('Unexpected signing team, bundle or device')
        result[ident]=p['ExpirationDate'].replace(tzinfo=dt.timezone.utc).timestamp()
    if set(result)!=IDS: raise RuntimeError('Missing Dots profile')
    return min(result.values())

def restore():
    for path in (ROOT/'held').glob('*.mobileprovision'):
        if not (CACHE/path.name).exists():
            path.rename(CACHE/path.name)

def build():
    # Xcode can otherwise reuse a cached seven-day profile until it expires.
    # Temporarily set aside only this project's Personal Team profiles.
    try:
        for path in CACHE.glob('*.mobileprovision'):
            try: p=profile(path)
            except Exception: continue
            if (p.get('LocalProvision') and p.get('Entitlements',{}).get('application-identifier') in IDS
                and p.get('ProvisionedDevices')==[DEVICE] and not (ROOT/'held'/path.name).exists()):
                path.rename(ROOT/'held'/path.name)
        run('/usr/bin/xcrun','xcodebuild','-project','Source/Bluetooth-Island.xcodeproj',
            '-scheme','Bluetooth-Island','-configuration','Debug','-destination','id='+DEVICE,
            '-destination-timeout','30','-derivedDataPath',str(ROOT/'Derived'),
            '-allowProvisioningUpdates','-quiet','clean','build',timeout=420)
    finally:
        restore()
    run('/usr/bin/codesign','--verify','--deep',str(OUT))
    return expires(OUT)

def device(*args, timeout=30):
    return run('/usr/bin/xcrun','devicectl','device',*args,'--device',DEVICE,
               '--timeout',str(timeout),timeout=timeout+15)

def main():
    lock=(ROOT/'lock').open('a')
    fcntl.flock(lock,fcntl.LOCK_EX|fcntl.LOCK_NB)
    (ROOT/'held').mkdir(exist_ok=True)
    restore()
    last=json.loads(STATE.read_text()) if STATE.exists() else {}
    old=last.get('expires',0)
    now=time.time()
    if old-now>48*3600:
        log('Not due. Installed through '+time.ctime(old))
        return
    info=device('info','details')
    if 'Transport Type: localNetwork' not in info and 'Transport Type: wired' not in info:
        raise RuntimeError('Waiting for trusted iPhone connection')
    if APP not in device('info','apps','--bundle-id',APP):
        log('Dots absent; skipping installation')
        return
    log('Found paired iPhone over '+('Wi-Fi' if 'localNetwork' in info else 'USB'))
    try: expiry=expires(OUT)
    except Exception: expiry=0
    if expiry<=max(old,now+48*3600):
        expiry=build()
    log('Signed build expires '+time.ctime(expiry))
    if expiry<=max(old,now+48*3600):
        raise RuntimeError('Xcode did not extend both profiles; retry later')
    device('install','app',str(OUT),timeout=120)
    if APP not in device('info','apps','--bundle-id',APP):
        raise RuntimeError('Installation verification failed')
    tmp=STATE.with_suffix('.tmp')
    tmp.write_text(json.dumps(dict(installed=time.time(),expires=expiry)))
    tmp.replace(STATE)
    log('Verified Dots installed until '+time.ctime(expiry))

if __name__=='__main__':
    try: main()
    except Exception as exc:
        log('Retry needed: '+str(exc))
        sys.exit(1)
