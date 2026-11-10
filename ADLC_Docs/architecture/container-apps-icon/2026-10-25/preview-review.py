from pathlib import Path
import json,io,math
from PIL import Image,ImageDraw
from playwright.sync_api import sync_playwright
BASE=Path('C:/src-IBM/AzureArchitecture/ADLC_Docs/architecture/container-apps-icon/2026-10-25')
CASES=json.loads(Path('C:/src-IBM/AzureArchitecture/ADLC_Docs/diagrams/architecture/authoring/container-apps-icon-2026-10-25/cases.json').read_text())
review=BASE/'review';review.mkdir(exist_ok=True)
results=[]
with sync_playwright() as p:
 browser=p.chromium.launch(channel='msedge',headless=True)
 page=browser.new_page(viewport={'width':1680,'height':1500})
 for case in CASES:
  folder=BASE/'preview'/case['id'];pages=json.loads((folder/'composition.json').read_text())['pages'];bad=[]
  contact=Image.new('RGB',(1680,math.ceil(len(pages)/4)*420),'#e8eef3');draw=ImageDraw.Draw(contact)
  for index,scene in enumerate(pages):
   page.goto((folder/(scene['id']+'.svg')).as_uri(),wait_until='load')
   bounds=page.locator('svg').evaluate('(svg)=>{const v=svg.viewBox.baseVal;return [...svg.querySelectorAll("text")].map(t=>{const b=t.getBBox();return {id:t.dataset.id,text:t.textContent,x:b.x,y:b.y,right:b.x+b.width,bottom:b.y+b.height};}).filter(b=>b.x<0||b.y<0||b.right>v.width+1||b.bottom>v.height+1);}')
   bad += [{'page':scene['id'],**b} for b in bounds]
   png=page.locator('svg').screenshot()
   image=Image.open(io.BytesIO(png)).convert('RGB');image.thumbnail((404,388))
   xx=(index%4)*420;yy=(index//4)*420
   contact.paste(image,(xx+(420-image.width)//2,yy+24));draw.text((xx+8,yy+6),scene['id'],fill='#17324b')
   if scene['kind'] in {'topology','matrix'} or scene['kind']=='configuration' and not any(s['kind']=='configuration' for s in pages[:index]):
    out=review/(case['id']+'-'+scene['id']+'.png');print('Planned output: '+str(out),flush=True);out.write_bytes(png)
  out=review/(case['id']+'-all-sheets.jpg');print('Planned output: '+str(out),flush=True);contact.save(out,quality=90)
  results.append({'case':case['id'],'sheets':len(pages),'textBoundsFailures':bad})
  print(json.dumps({'case':case['id'],'sheets':len(pages),'failures':bad[:8]}),flush=True)
 browser.close()
out=BASE/'preview-review.json';print('Planned output: '+str(out),flush=True);out.write_text(json.dumps(results,indent=2)+'\n',encoding='utf-8')
