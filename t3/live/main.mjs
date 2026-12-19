// Let T3 paint its workspace before loading the canvas code.
const workspace = "[data-workspace-area=conversation], [data-chat-composer-stack], [data-surface-launcher-keys], [data-thread-details-card]";
const layout = new MutationObserver(start);
const theme = new MutationObserver(watch);

function start() {
  if (!document.querySelector(workspace)) return;

  layout.disconnect();
  theme.disconnect();
  requestAnimationFrame(() => {
    requestIdleCallback(() => import("./live.mjs"), { timeout: 100 });
  });
}

function watch() {
  const id = document.documentElement.dataset.themeId;

  if (id !== undefined && id !== "blue-sea-dragon") {
    layout.disconnect();

    return;
  }

  layout.observe(document.body, { childList: true, subtree: true });
  start();
}

theme.observe(document.documentElement, { attributeFilter: ["data-theme-id"] });
watch();
