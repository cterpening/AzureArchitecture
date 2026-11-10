from pathlib import Path
import hashlib
import json
from urllib.parse import urljoin, urlsplit, unquote
from urllib.request import url2pathname
from playwright.sync_api import sync_playwright

ROOT=Path('C:/src-IBM/AzureArchitecture')
EVALUATION=ROOT/'ADLC_Docs/architecture/complex-ten-evaluation/2026-10-25'
BASE=ROOT/'ADLC_Docs/diagrams/architecture'
CASES=json.loads((BASE/'authoring/complex-ten-2026-10-25/cases.json').read_text())
results=[]

def links(page,index):
    failures=[];count=0;source=0
    for href in page.locator('a[href]').evaluate_all('(nodes)=>nodes.map(n=>n.getAttribute("href"))'):
        parsed=urlsplit(urljoin(index.as_uri(),href))
        if parsed.scheme!='file':continue
        target=Path(url2pathname(unquote(parsed.path)));count+=1
        if not target.is_file():failures.append('Missing target '+href);continue
        if parsed.fragment.startswith('L') and parsed.fragment[1:].isdigit():
            source+=1
            if not 0<int(parsed.fragment[1:])<=len(target.read_text(encoding='utf-8-sig').splitlines()):failures.append('Invalid line '+href)
        elif parsed.fragment and target.suffix=='.html':
            if ('id="'+parsed.fragment+'"') not in target.read_text(encoding='utf-8'):failures.append('Missing anchor '+href)
    return count,source,failures

def image_ok(page):return page.locator('img').evaluate_all('(nodes)=>nodes.every(n=>n.complete && n.naturalWidth>0)')

def screenshot(page,name):
    path=EVALUATION/'review'/name
    print('Planned output: '+str(path),flush=True);page.screenshot(path=str(path))

with sync_playwright() as p:
    browser=p.chromium.launch(channel='msedge',headless=True)
    for case in CASES:
        errors=[];external=[];failures=[]
        page=browser.new_page(viewport={'width':1440,'height':1000})
        page.on('pageerror',lambda e:errors.append(str(e)))
        page.on('request',lambda r:external.append(r.url) if r.url.startswith(('http:','https:')) else None)
        index=BASE/case['id']/'v1/index.html'
        page.goto(index.as_uri(),wait_until='load')
        total=page.locator('.resource').count()
        if not image_ok(page):failures.append('SVG image load')
        count,source,broken=links(page,index);failures+=broken
        first=page.locator('.resource').first.get_attribute('data-search')
        page.locator('#search').fill(first)
        if page.locator('.resource:not([hidden])').count()!=1:failures.append('Exact-resource search')
        page.locator('.resource:not([hidden]) summary').click()
        if not page.locator('.resource:not([hidden])').get_attribute('open')=='':failures.append('Resource details disclosure')
        page.locator('#search').fill('zz-no-resource-match-zz')
        if page.locator('.resource:not([hidden])').count()!=0:failures.append('Empty-result search')
        page.locator('#search').fill('')
        if page.locator('.resource:not([hidden])').count()!=total:failures.append('Search reset')
        for section in ['engineering','configuration','inventory','findings','overview']:
            page.locator('nav a[href="#'+section+'"]').click()
            if not page.url.endswith('#'+section):failures.append('Section navigation '+section)
        if case['id']=='iot-telemetry':screenshot(page,'iot-portfolio-desktop.png')
        if case['id']=='postgresql-platform':
            page.locator('nav a[href="#configuration"]').click();page.locator('#search').fill('postgresql_flexible_server.main')
            item=page.locator('.resource:not([hidden])');item.locator('summary').click();screenshot(page,'postgresql-configuration-desktop.png')
            page.locator('#search').fill('')
        page.set_viewport_size({'width':390,'height':844})
        page.locator('nav a[href="#overview"]').click()
        if page.evaluate('document.documentElement.scrollWidth > innerWidth'):failures.append('Mobile horizontal overflow')
        if not image_ok(page):failures.append('Mobile images')
        if case['id']=='iot-telemetry':screenshot(page,'iot-portfolio-mobile.png')
        failures+=errors
        if external:failures.append('External asset requests')
        results.append({'case':case['id'],'resources':total,'localLinks':count,'sourceLineLinks':source,'desktopViewport':[1440,1000],'mobileViewport':[390,844],'failures':failures,'externalAssetRequests':external,'indexSha256':hashlib.sha256(index.read_bytes()).hexdigest()})
        page.close();print(case['id']+': '+('passed' if not failures else str(failures)),flush=True)
    page=browser.new_page(viewport={'width':1440,'height':1000});errors=[]
    page.on('pageerror',lambda e:errors.append(str(e)))
    index=BASE/'complex-ten-portfolio/v1/index.html';page.goto(index.as_uri(),wait_until='load')
    failures=[];count,source,broken=links(page,index);failures+=broken
    if not image_ok(page) or page.locator('article').count()!=10:failures.append('Gallery cards or images')
    page.locator('#search').fill('IoT')
    if page.locator('article:not([hidden])').count()!=1:failures.append('Gallery search')
    page.locator('#search').fill('zz-no-match')
    if page.locator('article:not([hidden])').count()!=0:failures.append('Gallery no results')
    page.locator('#reset').click()
    if page.locator('#count').inner_text()!='10 of 10 examples':failures.append('Gallery reset or count')
    screenshot(page,'gallery-desktop.png');page.set_viewport_size({'width':390,'height':844})
    if page.evaluate('document.documentElement.scrollWidth > innerWidth'):failures.append('Gallery mobile overflow')
    screenshot(page,'gallery-mobile.png');failures+=errors
    results.append({'case':'gallery','localLinks':count,'failures':failures,'indexSha256':hashlib.sha256(index.read_bytes()).hexdigest()})
    browser.close()
receipt={'date':'2026-10-25','browser':'Microsoft Edge via Playwright, local file URLs','results':results,'limitations':['External Microsoft navigation was reviewed separately.','Native Draw.io editing was not exercised.','PDF export was not exercised.','Source line jumps depend on the opening application.']}
path=EVALUATION/'browser-review.json';print('Planned output: '+str(path),flush=True)
path.write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
assert not any(r['failures'] for r in results),results
print('BROWSER REVIEW PASSED',flush=True)
