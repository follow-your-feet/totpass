// Chrome runs this as a service worker (needs importScripts); Firefox loads fill.js via "background.scripts".
if (typeof importScripts === "function") importScripts("fill.js");

const HOST = "com.totpass.host";

chrome.runtime.onInstalled.addListener(() => {
  chrome.contextMenus.create({ id: "fill-otp", title: chrome.i18n.getMessage("fill"), contexts: ["editable"] });
});

// The app only returns tokens whose stored URL matches `url`.
// `check`: only ask whether there is a token (no codes, and no unlocking if the app is locked).
async function ask(url, check = false) {
  try {
    return await chrome.runtime.sendNativeMessage(HOST, check ? { url, check } : { url });
  } catch (e) {
    return { error: chrome.i18n.getMessage("appUnreachable") + " (" + (e?.message || e) + ")" };
  }
}

// url = address of the frame the field lives in.
async function fillOtp(tab, url, frameId = 0) {
  if (!tab?.id || !/^https?:/.test(url || "")) return;
  const reply = await ask(url);
  await chrome.scripting.executeScript({ target: { tabId: tab.id, frameIds: [frameId] }, func: totpassFill, args: [reply] });
}

// From content.js. sender.url is the frame's address as the browser knows it, not something the page can set.
// "has": is there a token for this address (no codes leave the background). "fill": the codes, after a click.
chrome.runtime.onMessage.addListener((message, sender, respond) => {
  if (!/^https?:/.test(sender.url || "")) return;
  const fill = message.type === "fill";
  // `matches` instead of `has`: an app older than the check request answers with the full reply.
  ask(sender.url, !fill).then((reply) => respond(fill ? reply : reply.has ?? !!reply.matches?.length));
  return true; // answer comes later
});

chrome.contextMenus.onClicked.addListener((info, tab) => fillOtp(tab, info.frameUrl || info.pageUrl, info.frameId || 0));
chrome.action.onClicked.addListener((tab) => fillOtp(tab, tab.url));
chrome.commands.onCommand.addListener(async (_command, tab) => {
  tab ||= (await chrome.tabs.query({ active: true, currentWindow: true }))[0];
  fillOtp(tab, tab?.url);
});
