"use strict";

const statusText = document.querySelector("[role=status]");
const input = document.querySelector("#reader");
const host = "@reader";
browser.runtime.sendMessage({host}).then(active => {
  input.checked = active;
  input.disabled = false;
});
input.onclick = async () => {
  statusText.textContent = "";
  input.disabled = true;
  try {
    if (input.checked && !await browser.permissions.request({origins: ["http://*/*", "https://*/*"]})) {
      input.checked = false;
      statusText.textContent = "未授权，继续使用启动时的色板。";
      return;
    }
    input.checked = await browser.runtime.sendMessage({host, active: input.checked});
  } catch {
    statusText.textContent = "配色应用失败，请检查网站权限。";
    input.checked = await browser.runtime.sendMessage({host});
  } finally {
    input.disabled = false;
  }
};

const exclusions = document.querySelector("#exclude");
browser.runtime.sendMessage({host: "@exclude"}).then(value => { exclusions.value = value; });
document.querySelector("#save").onclick = async () => {
  try {
    exclusions.value = await browser.runtime.sendMessage({host: "@exclude", domains: exclusions.value});
    statusText.textContent = "排除名单已保存。";
  } catch {
    statusText.textContent = "保存失败，请只填写域名，例如 example.org。";
  }
};
