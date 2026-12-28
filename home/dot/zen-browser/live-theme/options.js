"use strict";

const statusText = document.querySelector("[role=status]");
for (const site of [reader, ...sites]) {
  const {name, host} = site;
  const label = document.createElement("label");
  const input = document.createElement("input");
  input.type = "checkbox";
  input.disabled = true;
  label.append(name, input);
  document.querySelector("#sites").append(label);
  browser.runtime.sendMessage({host}).then(active => {
    input.checked = active;
    input.disabled = false;
  });
  input.onclick = async () => {
    statusText.textContent = "";
    input.disabled = true;
    try {
      if (input.checked && host !== sites[0].host && !await browser.permissions.request({origins: originsFor(site)})) {
        input.checked = false;
        statusText.textContent = "未授权，已保留网站原有配色。";
        return;
      }
      input.checked = await browser.runtime.sendMessage({host, active: input.checked});
    } catch {
      statusText.textContent = "配色应用失败，请检查站点权限。";
      input.checked = await browser.runtime.sendMessage({host});
    } finally {
      input.disabled = false;
    }
  };
}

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
