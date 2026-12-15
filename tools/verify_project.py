"""Verify the self-contained final project; Python standard library only."""
from pathlib import Path
import argparse,hashlib,json,re,xml.etree.ElementTree as ET
ROOT=Path(__file__).resolve().parents[1]
def sha(p):
 h=hashlib.sha256()
 with p.open('rb') as f:
  for b in iter(lambda:f.read(1024*1024),b''):h.update(b)
 return h.hexdigest().upper()
def strip(s):return re.sub(r'/\*.*?\*/|//[^\n]*','',s,flags=re.S)
def dependencies():
 keep={'ti60f225_oob.xml','ti60f225_oob.peri.xml','debug_profile.wizard.json'}
 search=[ROOT,ROOT/'rtl',ROOT/'rtl/edge',ROOT/'rtl/menu',ROOT/'rtl/ocr',ROOT/'ip/csi_rx_controller',ROOT/'ip/dsi_tx']
 for e in ET.parse(ROOT/'ti60f225_oob.xml').iter():
  tag=e.tag.rsplit('}',1)[-1]
  if tag in ('design_file','sdc_file') and e.get('name'):keep.add(e.get('name').replace('\\','/'))
  if tag=='ip':
   p=ROOT/e.get('path');keep.add(p.relative_to(ROOT).as_posix())
   keep.update(q.relative_to(ROOT).as_posix() for q in p.parent.iterdir() if q.is_file())
   keep.update(q.relative_to(ROOT).as_posix() for q in (p.parent/'ipm').glob('*') if q.is_file())
 scanned=set()
 while keep-scanned:
  for n in list(keep-scanned):
   scanned.add(n);p=ROOT/n;assert p.is_file(),'Missing project input '+n
   if p.suffix not in ('.v','.sv','.vh','.svh'):continue
   s=strip(p.read_text(errors='replace'))
   for name in re.findall(r'`include\s+"([^"]+)"',s):
    found=[q.resolve() for q in [p.parent/name]+[d/name for d in search] if q.is_file()]
    assert found,'Unresolved include '+n+' -> '+name
    assert found[0].is_relative_to(ROOT),'External HDL include '+str(found[0])
    keep.add(found[0].relative_to(ROOT).as_posix())
   for name in re.findall(r'"([^"\n]+\.(?:mem|hex|bin))"',s):
    found=[q.resolve() for q in [ROOT/name,p.parent/name]+[d/name for d in search] if q.is_file()]
    if found and found[0].is_relative_to(ROOT):keep.add(found[0].relative_to(ROOT).as_posix())
 return keep
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--inputs-only',action='store_true');a=ap.parse_args()
 m=json.loads((ROOT/'doc/FINAL_RELEASE.json').read_text(encoding='utf-8'))
 assert dependencies()==set(m['implementation_inputs']),'Project dependency set changed'
 for n,h in m['implementation_inputs'].items():assert sha(ROOT/n)==h,'Changed input '+n
 if not a.inputs_only:
  for n,h in m['retained_files'].items():assert sha(ROOT/n)==h,'Changed delivery file '+n
  for ext,v in m['artifacts'].items():
   assert sha(ROOT/v['file'])==v['sha256'],v['file']
 print('PASS final project: project XML, all HDL/includes/IP/ROMs/constraints and'+(' build inputs' if a.inputs_only else ' final artifacts/reports')+' verified; '+str(len(m['implementation_inputs']))+' implementation files')
if __name__=='__main__':main()
