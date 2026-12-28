"use strict";

let port;
function connect() {
  port = browser.runtime.connectNative("org.md3.zen_palette");
  port.onMessage.addListener(theme => {
    updateSites(theme);
    browser.theme.update(theme).catch(error => console.warn("MD3 theme", error));
  });
  port.onDisconnect.addListener(() => {
    void browser.runtime.lastError;
    setTimeout(connect, 30000);
  });
}
connect();
