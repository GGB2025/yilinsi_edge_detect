"""Native STA gate: allow only the two documented existing MIPI pairs."""
from pathlib import Path
import json,re,sys,hashlib
r=Path(__file__).resolve().parents[1];out=r/sys.argv[1]
base=json.loads((r/'doc/FINAL_RELEASE.json').read_text(encoding='utf-8'));allowed={tuple(p) for p in base['allowed_negative_setup_pairs']}
s=(out/'ti60f225_oob.timing.rpt').read_text(errors='replace')
setup=s.split('Setup (Max) Clock Relationship',1)[1].split('Hold (Min) Clock Relationship',1)[0]
hold=s.split('Hold (Min) Clock Relationship',1)[1].split('NOTE:',1)[0]
def rows(t):return [(a,b,float(v)) for a,b,v in re.findall(r'^\s*(\w+)\s+(\w+)\s+-?[\d.]+\s+(-?[\d.]+)\s+\(',t,re.M)]
ss,hs=rows(setup),rows(hold);assert ss and hs
new=[p for p in ss if p[2]<0 and tuple(p[:2]) not in allowed]
m={'new_setup_violations':new,'existing_setup_violations':[p for p in ss if p[2]<0 and tuple(p[:2]) in allowed],
 'hold_min_ns':min(p[2] for p in hs),'timing_report_sha256':hashlib.sha256((out/'ti60f225_oob.timing.rpt').read_bytes()).hexdigest().upper()}
m['accepted_with_existing_MIPI_exception']=not new and m['hold_min_ns']>=0
(out/'timing_acceptance.json').write_text(json.dumps(m,indent=2));print(json.dumps(m,indent=2))
if not m['accepted_with_existing_MIPI_exception']:sys.exit(2)
