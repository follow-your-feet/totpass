// Chrome runs this as a service worker (needs importScripts); Firefox loads fill.js via "background.scripts".
if (typeof importScripts === "function") importScripts("fill.js");

const HOST = "com.totpass.host";

chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({ id: "fill-otp", title: "OTP ausfüllen (TOTPass)", contexts: ["editable"] });
});

// url = address of the frame the field lives in; the app only returns tokens whose stored URL matches it.
async function fillOtp(tab, url, frameId = 0) {
  if (!tab?.id || !/^https?:/.test(url || "")) return;
  let reply;
  try {
    reply = await chrome.runtime.sendNativeMessage(HOST, { url });
  } catch (e) {
    reply = { error: "App nicht erreichbar – TOTPass einmal starten. (" + (e?.message || e) + ")" };
  }
  await chrome.scripting.executeScript({ target: { tabId: tab.id, frameIds: [frameId] }, func: totpassFill, args: [reply] });
}

chrome.contextMenus.onClicked.addListener((info, tab) => fillOtp(tab, info.frameUrl || info.pageUrl, info.frameId || 0));
chrome.action.onClicked.addListener((tab) => fillOtp(tab, tab.url));
chrome.commands.onCommand.addListener(async (_command, tab) => {
  tab ||= (await chrome.tabs.query({ active: true, currentWindow: true }))[0];
  fillOtp(tab, tab?.url);
});
