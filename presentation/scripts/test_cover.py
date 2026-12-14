from pathlib import Path
from playwright.sync_api import sync_playwright
p=Path(__file__).resolve().parents[1]
with sync_playwright() as pw:
 b=pw.chromium.launch(channel='chrome',headless=True,args=['--mute-audio'])
 page=b.new_page()
 page.on('pageerror',lambda err:print(err))
 page.goto((p/'slides/ONA-preview.html').as_uri())
 page.evaluate('document.fonts.ready')
 for w,h in [(390,844),(1366,768),(1920,1080),(1440,900)]:
  page.set_viewport_size(dict(width=w,height=h))
  page.screenshot(path=p/f'qa/page{w}.jpg',quality=90,full_page=True)
  print(w,page.evaluate('[document.body.scrollWidth,document.body.scrollHeight]'))
 page.locator('.sound').click()
 page.wait_for_function("document.querySelector('audio').currentTime>0.1",timeout=3000)
 page.locator('.sound').click()
 for i in range(3):
  page.locator('.shot').nth(i).click()
  page.wait_for_function("document.querySelector('#frame').naturalWidth>0")
  if i==1: page.screenshot(path=p/'qa/preview-dialog.jpg')
  page.keyboard.press('ArrowRight')
  assert page.locator('#name').text_content()==page.locator('.shot b').nth((i+1)%3).text_content()
  page.keyboard.press('Escape')
 page.locator('#screen').click()
 page.wait_for_function('document.fullscreenElement!=null',timeout=2500)
 print('OK')
 b.close()
