import base64, plistlib, uuid
from pathlib import Path
actions=[]
def action(name,**p):
    uid=str(uuid.uuid4()).upper()
    actions.append(dict(WFWorkflowActionIdentifier="is.workflow.actions."+name,WFWorkflowActionParameters=dict(UUID=uid,**p)))
    return dict(WFSerializationType="WFTextTokenAttachment",Value=dict(Type="ActionOutput",OutputUUID=uid,OutputName={"gettext":"Text","base64encode":"Base64 Encoded","setitemname":"Renamed Item"}.get(name,"Result")))
gif=Path("Airdopes.gif").read_bytes()
src=action("gettext",WFTextActionText=base64.b64encode(gif).decode())
decoded=action("base64encode",WFEncodeMode="Decode",WFInput=src)
named=action("setitemname",WFInput=decoded,WFName="Airdopes.gif",WFDontIncludeFileExtension=False)
action("previewdocument",WFInput=named)
wf=dict(WFWorkflowActions=actions,WFWorkflowIcon=dict(WFWorkflowIconGlyphNumber=59511,WFWorkflowIconStartColor=463140863),WFWorkflowTypes=[],WFWorkflowInputContentItemClasses=[],WFWorkflowMinimumClientVersion=900,WFWorkflowClientVersion="2605")
Path("unsigned.shortcut").write_bytes(plistlib.dumps(wf,fmt=plistlib.FMT_BINARY))
assert base64.b64decode(plistlib.loads(Path("unsigned.shortcut").read_bytes())['WFWorkflowActions'][0]['WFWorkflowActionParameters']['WFTextActionText'])==gif
