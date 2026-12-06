"""UI-тест стенда через Selenium Grid (Selenoid) на http://localhost:4444/wd/hub."""

import logging
import os

import pytest
from selenium import webdriver
from selenium.webdriver.common.by import By
from selenium.webdriver.common.options import ArgOptions
from selenium.webdriver.remote.client_config import ClientConfig

logging.getLogger("urllib3").setLevel(logging.ERROR)


GRID_URL = os.environ.get("SELENIUM_GRID_URL", "http://localhost:4444/wd/hub")


def build_options(browser, version):
    """Capabilities для Selenoid: имя браузера и его версия приходят из скрипта."""
    options = ArgOptions()
    options.set_capability("browserName", browser)
    options.set_capability("browserVersion", version)
    # Старые релизы Selenoid читают version, новые — browserVersion.
    options.set_capability("version", version)
    options.set_capability("acceptInsecureCerts", True)
    options.set_capability("pageLoadStrategy", "normal")
    options.set_capability(
        "selenoid:options",
        {"enableVNC": True, "enableVideo": False},
    )
    return options


class SelenoidRemote(webdriver.Remote):
    """Сессия на Selenoid без служебной capability se:remoteUrl.

    Selenium добавляет её сам, а ChromeDriver в связке с Selenoid отвечает
    unrecognized capability.
    """

    def _remote_url(self):
        return None


@pytest.fixture
def driver():
    browser = os.environ.get("BROWSER", "")
    version = os.environ.get("BROWSER_VERSION", "")
    stand_url = os.environ.get("STAND_URL", "")
    missing = [
        name
        for name, value in (
            ("STAND_URL", stand_url),
            ("BROWSER", browser),
            ("BROWSER_VERSION", version),
        )
        if not value
    ]
    if missing:
        pytest.fail("Не заданы переменные: " + ", ".join(missing))

    client_config = ClientConfig(remote_server_addr=GRID_URL, timeout=60)
    session_error = None
    try:
        session = SelenoidRemote(
            command_executor=GRID_URL,
            options=build_options(browser, version),
            client_config=client_config,
        )
    except Exception as exc:
        session = None
        session_error = exc

    if session_error is not None:
        text = str(session_error)
        if "Connection refused" in text or "Failed to establish a new connection" in text:
            pytest.fail(f"Selenium Grid недоступен по адресу {GRID_URL}", pytrace=False)
        pytest.fail(f"Не удалось создать сессию на {GRID_URL}: {text}", pytrace=False)

    session.set_page_load_timeout(30)
    try:
        yield session
    finally:
        session.quit()


def test_stand_opens_in_requested_browser(driver):
    """Стенд открывается в браузере и версии, которые передали в run_tests.sh."""
    stand_url = os.environ["STAND_URL"]
    browser = os.environ["BROWSER"]

    driver.get(stand_url)

    ready_state = driver.execute_script("return document.readyState")
    assert ready_state == "complete", f"Страница не догрузилась, readyState={ready_state}"

    driver.find_element(By.TAG_NAME, "body")
    assert driver.current_url, "У открытой страницы пустой адрес"

    actual_browser = str(driver.capabilities.get("browserName", ""))
    assert actual_browser.casefold() == browser.casefold(), (
        f"Grid запустил {actual_browser or 'неизвестный браузер'}, ожидался {browser}"
    )
