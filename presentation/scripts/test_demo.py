from pathlib import Path
from playwright.sync_api import sync_playwright
p=Path(__file__).resolve().parents[1]
with sync_playwright() as pw:
 b=pw.chromium.launch(channel='chrome',headless=True,args=['--mute-audio'])
 t=b.new_page(viewport={'width':1440,'height':900})
 t.set_default_timeout(3000)
 t.on('pageerror',lambda e:print('ERROR',e))
 t.goto((p/'slides/ONA-tech.html').as_uri())
 t.evaluate('document.fonts.ready')
 def snap(n):
  t.wait_for_timeout(120)
  print(n,t.evaluate('[document.body.scrollWidth,document.body.scrollHeight]'))
  t.screenshot(path=p/f'qa/demo{n}.png',full_page=True)
 snap(1)
 t.click('.sound');t.wait_for_function("document.querySelector('audio').currentTime>0")
 t.click('.shot');t.keyboard.press('ArrowRight');t.keyboard.press('Escape')
 t.click('.copy .primary');snap(5)
 for i in range(5):
  t.locator('.points button').nth(i).click()
  t.wait_for_function("document.querySelector('#apparatus').naturalWidth>0")
 t.click('#mechanics .primary')
 t.mouse.move(0,0);snap(8)
 t.locator('#board button').nth(4).click()
 t.click('#play .primary');snap(9)
 assert t.locator('#after').text_content()=='010010111'
 t.locator('#before button').nth(0).click()
 assert t.locator('#mask').text_content()=='110100000'
 t.click('#code .primary')
 t.click('#reset');t.click('#tip')
 for k in '135':t.keyboard.press(k)
 t.wait_for_function("document.querySelector('#step').textContent.startsWith('2')")
 for k in '2469':t.keyboard.press(k)
 assert t.locator('#lights').text_content()=='9 / 9'
 t.click('#reset')
 for i in range(14):t.keyboard.press("1")
 t.wait_for_function("document.querySelector('#moves').textContent.startsWith('14')")
 for w,h in [(1366,768),(390,844)]:
  t.set_viewport_size(dict(width=w,height=h))
  for n in [1,5,8,9]:
   t.evaluate(f'go({n})');print(w,n,t.evaluate('[document.body.scrollWidth,document.body.scrollHeight]'))
 print('OK')
 b.close()
