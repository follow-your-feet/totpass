// Injected into the page (isolated world) with the native host's reply.
// Must stay self-contained: chrome.scripting serialises this function on its own.
function totpassFill(res) {
  // `anchor`: field to hang the box under like a dropdown; without it the box sits in the top right corner.
  const box = (build, anchor) => {
    document.getElementById("totpass-ui")?.remove();
    const host = document.createElement("div");
    host.id = "totpass-ui";
    const at = anchor?.getBoundingClientRect();
    host.style.cssText = "position:fixed;z-index:2147483647;" + (at
      ? `top:${at.bottom + 4}px;right:${Math.max(document.documentElement.clientWidth - at.right, 4)}px`
      : "top:16px;right:16px");
    const panel = document.createElement("div");
    panel.style.cssText =
      "font:13px system-ui,sans-serif;background:#222;color:#fff;padding:10px;border-radius:8px;" +
      "box-shadow:0 4px 16px rgba(0,0,0,.4);display:flex;flex-direction:column;gap:6px;max-width:320px";
    host.attachShadow({ mode: "closed" }).append(panel);
    const close = () => { host.remove(); removeEventListener("mousedown", outside, true); removeEventListener("scroll", close, true); };
    const outside = (event) => event.target !== host && close();
    build(panel, close);
    document.documentElement.append(host);
    if (anchor) {
      // A dropdown closes on a click elsewhere and when the page scrolls away under it.
      addEventListener("mousedown", outside, true);
      addEventListener("scroll", close, true);
    }
    return host;
  };
  const toast = (text) => {
    const host = box((panel) => (panel.textContent = "TOTPass: " + text));
    setTimeout(() => host.remove(), 4000);
  };

  if (res.error) return toast(res.error);
  const matches = res.matches || [];
  if (!matches.length) return toast("Kein Token für diese Seite. In der App beim Token die URL eintragen.");

  let field = document.activeElement;
  while (field?.shadowRoot?.activeElement) field = field.shadowRoot.activeElement;
  if (field?.tagName !== "INPUT") field = document.querySelector('input[autocomplete="one-time-code"]');
  if (!field) return toast("Erst ins OTP-Feld klicken.");

  // Native setter + events so React/Vue-controlled inputs notice the change.
  const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value").set;
  const set = (input, value) => {
    setter.call(input, value);
    input.dispatchEvent(new Event("input", { bubbles: true }));
    input.dispatchEvent(new Event("change", { bubbles: true }));
  };
  const put = (code) => {
    if (field.maxLength === 1) {
      // One box per digit: spread the code over this box and the following ones.
      const boxes = [...(field.form || document).querySelectorAll("input")].filter((i) => i.maxLength === 1);
      const start = boxes.indexOf(field);
      [...code].forEach((digit, i) => boxes[start + i] && set(boxes[start + i], digit));
    } else {
      set(field, code);
    }
    field.focus();
  };

  if (matches.length === 1) return put(matches[0].code);

  // Several accounts for this site: let the user pick.
  // ponytail: codes are from the moment of the click; a picker left open past the 30 s window fills a stale code.
  box((panel, close) => {
    const title = document.createElement("div");
    title.textContent = "TOTPass – welcher Account?";
    title.style.cssText = "font-weight:600";
    panel.append(title);
    for (const match of matches) {
      const button = document.createElement("button");
      button.textContent = [match.issuer, match.account].filter(Boolean).join(" – ");
      button.style.cssText =
        "font:inherit;text-align:left;padding:6px 8px;border:0;border-radius:6px;background:#444;color:#fff;cursor:pointer";
      button.onclick = () => { close(); put(match.code); };
      panel.append(button);
    }
    const cancel = document.createElement("button");
    cancel.textContent = "Abbrechen";
    cancel.style.cssText = "font:inherit;padding:4px;border:0;background:none;color:#aaa;cursor:pointer";
    cancel.onclick = close;
    panel.append(cancel);
  }, field);
}
