// Runs on every page: marks fields that look like a one-time-code field with the TOTPass icon at their
// right end. A click on the icon fills the code. Loaded after fill.js, which provides totpassFill.
(() => {
  const ICON = chrome.runtime.getURL("icons/icon32.png");
  const ZONE = 28; // clickable width at the right end of the field, in px
  const YES = /otp|totp|2fa|mfa|two.?factor|zwei.?faktor|one.?time|einmal|verif|authenticator|sicherheitscode|best(ä|ae)tigungscode|(^|[^a-z])code/i;
  const NO = /promo|coupon|gutschein|voucher|discount|rabatt|zip|postal|plz|postcode|country|captcha|invite|referral|barcode/i;
  const marked = new WeakSet();
  let hasToken; // asked once per frame, and only if the page has a candidate field

  // ponytail: name-based guess. Misses fields without any hint and one-box-per-digit inputs (no room for
  // an icon) and fields inside shadow DOM; toolbar button, context menu and shortcut cover those.
  const looksLikeOtp = (field) => {
    const type = (field.getAttribute("type") || "text").toLowerCase();
    if (!["text", "tel", "number", "password"].includes(type)) return false;
    if (field.maxLength === 1 || field.readOnly || field.disabled) return false;
    if (field.autocomplete === "one-time-code") return true;
    const labels = [...(field.labels || [])].map((label) => label.textContent);
    const hint = [field.name, field.id, field.placeholder, field.getAttribute("aria-label"), ...labels].join(" ");
    return YES.test(hint) && !NO.test(hint);
  };

  const scan = async () => {
    const fields = [...document.querySelectorAll("input")].filter((f) => !marked.has(f) && looksLikeOtp(f));
    if (!fields.length) return;
    // The app only says whether it has a token for this address; codes are fetched on click.
    hasToken ??= chrome.runtime.sendMessage({ type: "has" }).catch(() => false);
    if (!(await hasToken)) return;
    for (const field of fields) {
      marked.add(field);
      field.style.setProperty("background-image", `url("${ICON}")`, "important");
      field.style.setProperty("background-repeat", "no-repeat", "important");
      field.style.setProperty("background-position", "right 6px center", "important");
      field.style.setProperty("background-size", "16px 16px", "important");
    }
  };

  const onIcon = (event) => marked.has(event.target) && event.offsetX > event.target.clientWidth - ZONE;

  document.addEventListener("mousemove", (event) => {
    if (marked.has(event.target)) event.target.style.cursor = onIcon(event) ? "pointer" : "";
  }, true);

  document.addEventListener("click", async (event) => {
    // isTrusted: only a real click of the user counts, never one the page's own scripts dispatch.
    if (!event.isTrusted || !onIcon(event)) return;
    event.target.focus();
    let reply;
    try {
      reply = await chrome.runtime.sendMessage({ type: "fill" });
    } catch (e) {
      reply = { error: "Erweiterung nicht erreichbar – Seite neu laden." };
    }
    totpassFill(reply);
  }, true);

  scan();
  // Single-page apps add the code field later.
  let timer;
  new MutationObserver(() => { clearTimeout(timer); timer = setTimeout(scan, 300); })
    .observe(document.documentElement, { childList: true, subtree: true });
})();
