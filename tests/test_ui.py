from selenium import webdriver
from selenium.webdriver.support.ui import WebDriverWait
import time
def test_vote():
    d=None
    for i in range(50):
        try:
            opts=webdriver.ChromeOptions()
            opts.add_argument('--headless=new')
            d=webdriver.Remote(command_executor='http://chrome:4444',options=opts)
            break
        except Exception:
            if i==49: raise
            time.sleep(1)
    try:
        d.set_page_load_timeout(40)
        def check(label,pct,name):
            d.get('http://result/')
            WebDriverWait(d,30).until(lambda b: b.find_element('id','result').text.strip()==label and b.find_element('css selector','.cats .stat').text.strip()==pct)
            d.save_screenshot('/src/reports/'+name+'.png')
        check('No votes yet','50.0%','empty')
        for choice,label,pct in [('a','1 vote','100.0%'),('b','2 votes','50.0%')]:
            d.get('http://vote/')
            d.delete_all_cookies()
            d.find_element('id',choice).click()
            check(label,pct,choice)
    except Exception:
        d.save_screenshot('/src/reports/failure.png')
        raise
    finally: d.quit()
