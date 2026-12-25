(() => {
  "use strict";
  const feed = document.getElementById("iac-live-preview-feed");
  const online = document.getElementById("iac-live-preview-online-count");
  const status = document.getElementById("iac-live-preview-status");
  const base = String(window.IAC_CHAT_CONFIG?.chatApiUrl || "").replace(/\\/+$/, "");
  if (!feed || !online || !status) return;

  function relativeTime(value) {
    const stamp = Date.parse(value || "");
    if (!Number.isFinite(stamp)) return "just now";
    const seconds = Math.max(0, Math.floor((Date.now() - stamp) / 1000));
    if (seconds < 60) return "just now";
    if (seconds < 3600) return Math.floor(seconds / 60) + "m ago";
    if (seconds < 86400) return Math.floor(seconds / 3600) + "h ago";
    return "recently";
  }

  function emptyState(message) {
    feed.setAttribute("aria-busy", "false");
    feed.replaceChildren();
    const item = document.createElement("p");
    item.className = "iac-live-preview-empty";
    item.textContent = message;
    feed.append(item);
  }

  function render(payload) {
    feed.setAttribute("aria-busy", "false");
    const rows = Array.isArray(payload?.messages) ? payload.messages.slice(0, 3) : [];
    const count = Number.isFinite(Number(payload?.online)) ? Math.max(0, Number(payload.online)) : 0;
    online.textContent = String(count);
    status.textContent = "Refreshed just now";

    if (!rows.length) {
      emptyState("No recent messages yet. Be the first to start a conversation.");
      return;
    }

    const fragment = document.createDocumentFragment();
    for (const row of rows) {
      if (!row || typeof row.body !== "string" || !row.body.trim()) continue;
      const card = document.createElement("article");
      card.className = "iac-live-preview-message";
      const meta = document.createElement("div");
      meta.className = "iac-live-preview-message-meta";
      const room = document.createElement("span");
      room.textContent = "Global Chat";
      const time = document.createElement("time");
      if (typeof row.created_at === "string") time.dateTime = row.created_at;
      time.textContent = relativeTime(row.created_at);
      const body = document.createElement("p");
      body.textContent = row.body;
      meta.append(room, time);
      card.append(meta, body);
      fragment.append(card);
    }
    if (!fragment.childNodes.length) {
      emptyState("No recent messages yet. Be the first to start a conversation.");
      return;
    }
    feed.replaceChildren(fragment);
  }

  async function refresh() {
    if (!base || document.visibilityState === "hidden") return;
    try {
      const response = await fetch(base + "/api/public-preview", {
        method: "GET",
        mode: "cors",
        credentials: "omit",
        cache: "no-store",
        headers: { "accept": "application/json" }
      });
      if (!response.ok) throw new Error("Preview unavailable");
      render(await response.json());
    } catch (_) {
      status.textContent = "Preview temporarily unavailable";
      emptyState("The chat preview is taking a break. Open Live Chat to see the room.");
    }
  }

  refresh();
  window.setInterval(refresh, 60000);
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "visible") refresh();
  });
})();
