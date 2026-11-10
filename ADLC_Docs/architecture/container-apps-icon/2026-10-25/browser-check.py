from pathlib import Path
import json,sys
from playwright.sync_api import sync_playwright

BASE=Path(__file__).resolve().parent
CASES=json.loads(Path('C:/src-IBM/AzureArchitecture/ADLC_Docs/diagrams/architecture/authoring/container-apps-icon-2026-10-25/cases.json').read_text())
final='--final' in sys.argv
root=Path('C:/src-IBM/AzureArchitecture/ADLC_Docs/diagrams/architecture')
results=[]
with sync_playwright() as pw:
 browser=pw.chromium.launch(channel='msedge',headless=True)
 page=browser.new_page(viewport={'width':1440,'height':1000})
 errors=[];page.on('pageerror',lambda e:errors.append(str(e)))
 page.on('console',lambda m:errors.append(m.text) if m.type=='error' else None)
 for case in CASES:
  folder=root/case['id']/case['teamVersion'] if final else BASE/'preview'/case['id']
  scenes=json.loads((folder/'composition.json').read_text())['pages'];bad=[]
  def check(ok,label):
   if not ok:bad.append(label)
  page.set_viewport_size({'width':1440,'height':1000});errors.clear()
  page.goto((folder/'index.html').as_uri(),wait_until='load')
  check(page.locator('.sheet').count()==len(scenes),'sheet count')
  for scene in scenes:
   page.evaluate('(id)=>location.hash=id',scene['id'])
   page.wait_for_function('(id)=>document.querySelector("#diagram").getAttribute("src")===id+".svg"',arg=scene['id'])
   page.locator('#diagram').evaluate('(img)=>img.decode()')
   check(page.locator('#sheetTitle').inner_text()==scene['title'],'sheet title '+scene['id'])
  page.locator('#sheetSearch').fill('___no_such_setting___')
  check(page.locator('#empty').is_visible(),'empty state')
  page.locator('#reset').click();check(page.locator('.sheet:visible').count()==len(scenes),'reset')
  chapter=next(s['domain'] for s in scenes if s['kind']=='configuration')
  page.locator('#domain').select_option(chapter)
  check(page.locator('.sheet:visible').count()==sum(s['domain']==chapter for s in scenes),'chapter filter')
  page.locator('#reset').click()
  page.locator('#sheetSearch').fill('name')
  check(page.locator('.sheet:visible').count()>0,'setting search')
  page.locator('#reset').click()
  page.locator('#actual').click()
  check(page.locator('#diagram').evaluate('(img)=>img.style.width')==str(scenes[-1]['width'])+'px','readable size')
  page.locator('#fit').click();check(page.locator('#diagram').evaluate('(img)=>img.style.width')=='100%','fit width')
  page.locator('#resourceSearch').fill('___no_such_resource___')
  check(page.locator('.resource:visible').count()==0,'resource empty state')
  page.locator('#resourceSearch').fill('');check(page.locator('.resource:visible').count()>0,'resource reset')
  check(page.evaluate('document.documentElement.scrollWidth<=innerWidth+1'),'desktop body overflow')
  page.set_viewport_size({'width':390,'height':844})
  check(page.evaluate('document.documentElement.scrollWidth<=innerWidth+1'),'mobile body overflow')
  page.locator('#actual').click()
  check(page.evaluate('document.documentElement.scrollWidth<=innerWidth+1'),'mobile readable size body overflow')
  check(not errors,'browser errors: '+repr(errors))
  results.append({'case':case['id'],'sheetImagesLoaded':len(scenes),'failures':bad})
  print(json.dumps(results[-1]),flush=True)
 if final:
  page.goto((root/'team-next-ten-portfolio/v2/index.html').as_uri(),wait_until='load')
  bad=[]
  if page.locator('article').count()!=10:bad.append('gallery count')
  page.locator('#search').fill('___no_such_case___')
  if page.locator('article:visible').count()!=0:bad.append('gallery empty state')
  page.locator('#reset').click()
  if page.locator('article:visible').count()!=10:bad.append('gallery reset')
  if not page.evaluate('document.documentElement.scrollWidth<=innerWidth+1'):bad.append('gallery mobile overflow')
  results.append({'case':'gallery','failures':bad})
 browser.close()
out=BASE/('browser-final.json' if final else 'browser-preview.json')
print('Planned output: '+str(out),flush=True)
out.write_text(json.dumps(results,indent=2)+'\n',encoding='utf-8')
if any(r['failures'] for r in results):raise SystemExit(1)
