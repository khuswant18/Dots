from pathlib import Path
import os,shutil,plistlib,json
os.umask(0o077)
root=Path.home()/'Library/Application Support/DotsRenewal'
src=Path(__file__).resolve().parent.parent/'Island'
config = json.loads(Path(__file__).with_name('config.json').read_text())
if not all(isinstance(config.get(k), str) and config[k].strip() for k in ('team','app','device')):
    raise ValueError("Fill in your own team, app, and device in config.json")
if not (src/'Bluetooth-Island/Views/LocalKey.swift').is_file():
    raise ValueError("Build Dots on the Mac first")
root.mkdir(mode=0o700,exist_ok=True)
(root/'config.json').write_text(json.dumps(config))
(root/'Source').mkdir(exist_ok=True)
for name in ['Bluetooth-Island.xcodeproj','Bluetooth-Island','BluetoothIslandWidget','DotsArt.xcassets']:
    if not (root/'Source'/name).exists():
        shutil.copytree(src/name,root/'Source'/name,ignore=shutil.ignore_patterns('xcuserdata'))
shutil.copy2(src/'LICENSE',root/'Source/LICENSE')
shutil.copy2(Path(__file__).with_name('renew.py'),root/'renew.py')
label='local.dots.renewal'
job=dict(Label=label,ProgramArguments=['/usr/bin/python3',str(root/'renew.py')],StartInterval=172800,
         RunAtLoad=True,ProcessType='Background',StandardOutPath=str(root/'renew.log'),StandardErrorPath=str(root/'renew.log'),
         EnvironmentVariables={'DEVELOPER_DIR':'/Applications/Xcode.app/Contents/Developer'})
path=Path.home()/'Library/LaunchAgents'/(label+'.plist')
path.parent.mkdir(exist_ok=True)
path.write_bytes(plistlib.dumps(job))
