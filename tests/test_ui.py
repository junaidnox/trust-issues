from selenium import webdriver
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from selenium.webdriver.common.by import By
import time


def test_vote():
    d = None

    for i in range(50):
        try:
            opts = webdriver.ChromeOptions()
            opts.add_argument("--headless=new")

            d = webdriver.Remote(
                command_executor="http://chrome:4444",
                options=opts
            )
            break

        except Exception:
            if i == 49:
                raise
            time.sleep(1)

    try:
        d.set_page_load_timeout(40)
        wait = WebDriverWait(d, 45)

        def check(label, pct, name):
            d.get("http://result/")

            wait.until(
                lambda b:
                b.find_element(By.ID, "result").text.strip() == label
                and
                b.find_element(
                    By.CSS_SELECTOR, ".cats .stat"
                ).text.strip() == pct
            )

            d.save_screenshot(f"/src/reports/{name}.png")
            print(f"PASSED: {label} - {pct}")

        # Verify empty database
        check("No votes yet", "50.0%", "empty")

        # Simulate two independent voters
        for choice, label, pct in [
            ("a", "1 vote", "100.0%"),
            ("b", "2 votes", "50.0%")
        ]:
            d.get("http://vote/")
            d.delete_all_cookies()
            d.refresh()

            button = wait.until(
                EC.element_to_be_clickable((By.ID, choice))
            )

            button.click()

            # Wait for vote submission and page replacement
            wait.until(EC.staleness_of(button))

            d.save_screenshot(
                f"/src/reports/vote_{choice}.png"
            )

            check(label, pct, choice)

    except Exception:
        print("Current URL:", d.current_url)
        print("Page content:", d.find_element(By.TAG_NAME, "body").text)
        d.save_screenshot("/src/reports/failure.png")
        raise

    finally:
        d.quit()
