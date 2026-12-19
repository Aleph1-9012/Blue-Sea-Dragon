import { createDivider } from "./divider.mjs";
import { createRenderer } from "./render.mjs";

const root = document.documentElement;
const reduced = matchMedia("(prefers-reduced-motion: reduce)");
const conversation = '[data-workspace-area="conversation"]';
const launcher = "[data-surface-launcher-keys] > div";
const details = '[data-thread-details-panel="inline"][data-density="full"] [data-thread-details-card] > div > [data-slot="scroll-area-viewport"]';
const composer = '[data-chat-composer-stack] [data-slot="composer-shell"]';

let jellyEpoch = performance.now();
let jellyPhase = 0;
let fallbackSheet;

async function makePond() {
  const [{ createSchool, fishShader }, { createPond, pieceShader, rippleShader }] =
    await Promise.all([import("./koi.mjs"), import("./pond.mjs")]);
  const seed = Math.floor(Math.random() * 2147483646);
  const school = createSchool(seed);
  const pond = createPond(seed + 1);
  const step = 1 / 48;
  let accumulator = 0;

  function resize(width, height, column) {
    school.resize(width, height);
    pond.resize(width, height, column || Math.min(width, 784));
  }

  function advance(delta) {
    accumulator += delta;

    while (accumulator >= step) {
      pond.step(step);
      school.step(step, pond);
      accumulator -= step;
    }
  }

  function draw(renderer, paper) {
    const alpha = accumulator / step;
    school.draw(renderer.draw, alpha, paper);
    pond.draw(renderer.draw, alpha, paper);
  }

  return {
    textures: ["atlas", "fins", "wash", "pond"],
    shaders: { fish: fishShader, piece: pieceShader, ripple: rippleShader },
    resize, advance, draw,
  };
}

async function makeJelly() {
  const { jellyShader, poseShader } = await import("./jelly.mjs");
  const pigment = new Float32Array(4);

  return {
    textures: ["jelly", "swim"],
    shaders: { pose: poseShader, jelly: jellyShader },
    draw(renderer, paper, width, height) {
      pigment[0] = Number(paper);
      renderer.draw("jelly", 0, 0, width, height, pigment);
    },
  };
}

function painting(name, makeScene) {
  const frame = document.createElement("div");
  const canvas = document.createElement("canvas");
  frame.className = "bsd-live-" + name;
  frame.setAttribute("aria-hidden", "true");
  frame.append(canvas);

  let scene;
  let renderer;
  let attempt;
  let visible = false;
  let width = 0;
  let height = 0;
  let column = 0;
  let shell;

  function fallback(error) {
    attempt = null;
    renderer = null;
    frame.setAttribute("data-fallback", "");

    if (!fallbackSheet) {
      fallbackSheet = document.createElement("link");
      fallbackSheet.rel = "stylesheet";
      fallbackSheet.href = new URL("./fallback.css", import.meta.url);
      document.head.append(fallbackSheet);
    }

    console.warn("Blue Sea Dragon using CSS for " + name, error);
  }

  async function prepare() {
    const current = {};
    attempt = current;

    try {
      scene ??= await makeScene();

      if (attempt !== current) return;

      const ready = await createRenderer(canvas, scene.textures, scene.shaders);

      if (attempt !== current) return;

      renderer = ready;
      scene.resize?.(width, height, column);
      schedule();
    } catch (error) {
      if (attempt === current) fallback(error);
    }
  }

  canvas.addEventListener("webglcontextlost", event => {
    event.preventDefault();
    fallback("graphics context lost");
  });
  canvas.addEventListener("webglcontextrestored", () => {
    frame.removeAttribute("data-fallback");
    schedule();
  });

  const viewport = new IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;

    if (visible) schedule();
  });
  viewport.observe(frame);

  const sizes = new ResizeObserver(entries => {
    for (const entry of entries) {
      if (entry.target === frame) {
        width = entry.contentRect.width;
        height = entry.contentRect.height;
      } else {
        column = entry.borderBoxSize[0].inlineSize;
      }
    }

    scene?.resize?.(width, height, column);
    schedule();
  });
  sizes.observe(frame);

  function attach(host, nextShell) {
    if (nextShell !== shell) {
      if (shell) sizes.unobserve(shell);
      shell = nextShell;
      column = 0;

      if (shell) sizes.observe(shell);
    }

    if (host === frame.parentElement) return;

    if (!host) {
      frame.remove();

      return;
    }

    host.append(frame);
  }

  function paint(delta, paper) {
    if (!frame.isConnected || !visible || width < 1 || height < 1) return false;

    if (!renderer) {
      if (!attempt && !frame.hasAttribute("data-fallback")) prepare();

      return false;
    }

    try {
      renderer.begin(width, height, devicePixelRatio, jellyPhase);
      scene.advance?.(delta);
      scene.draw(renderer, paper, width, height);

      return true;
    } catch (error) {
      fallback(error);

      return false;
    }
  }

  return { attach, paint };
}

// Both canvases survive route changes. Zeron's layer clock keeps the jelly
// in phase while hidden, but the school only simulates visible time.
const pool = painting("pond", makePond);
const moon = painting("jelly", makeJelly);
const divider = createDivider();
let enabled = false;
let paper = false;
let paused = false;
let previous;
let pending = 0;

function schedule() {
  if (enabled && !pending && !document.hidden) pending = requestAnimationFrame(tick);
}

function tick(timestamp) {
  pending = 0;
  const delta = previous === undefined || paused ? 0 : Math.min(0.1, (timestamp - previous) / 1000);

  if (!paused) jellyPhase = (Math.max(0, timestamp - jellyEpoch) % 32000) / 1000;

  const showPool = pool.paint(delta, paper);
  const showMoon = moon.paint(delta, paper);

  if (!paused && (showPool || showMoon)) {
    previous = timestamp;
    schedule();
  } else {
    previous = undefined;
  }
}

function mount() {
  const chat = enabled ? document.querySelector(conversation) : null;
  const panel = enabled ? document.querySelector(launcher) ?? document.querySelector(details) : null;
  pool.attach(chat, chat?.querySelector(composer));
  moon.attach(panel);
  // New Thread places the composer in a sibling workspace area.
  divider(enabled ? document.querySelector(composer) : null, paper);
  schedule();
}

function appearance() {
  const id = root.dataset.themeId;
  const active = id === undefined || id === "blue-sea-dragon";

  if (!active) {
    if (!enabled) return;

    enabled = false;
    layout.disconnect();
    mount();

    return;
  }

  if (!enabled) {
    enabled = true;
    layout.observe(document.body, {
      subtree: true, childList: true,
      attributeFilter: ["data-density", "data-thread-details-panel", "data-workspace-area"],
    });
  }

  paper = !root.classList.contains("dark");
  const stop = reduced.matches || getComputedStyle(root).getPropertyValue("--bsd-motion").trim() === "paused";

  if (paused && !stop) jellyEpoch = performance.now() - jellyPhase * 1000;

  paused = stop;
  mount();
}

// A removed viewport no longer matches a selector that begins at its former
// ancestor. Its canvas still identifies the detached subtree.
const mounts = [conversation, launcher, details, composer, "[data-chat-composer-footer]", ".bsd-live-pond", ".bsd-live-jelly"].join(",");
const layout = new MutationObserver(changes => {
  for (const change of changes) {
    if (change.type === "attributes") return mount();

    for (const nodes of [change.addedNodes, change.removedNodes]) {
      for (const node of nodes) {
        if (node.nodeType !== Node.ELEMENT_NODE) continue;
        if (node.matches(mounts) || node.querySelector(mounts)) return mount();
      }
    }
  }
});

new MutationObserver(appearance).observe(root, { attributeFilter: ["class", "data-theme-id", "style"] });
reduced.addEventListener("change", appearance);
document.addEventListener("visibilitychange", () => {
  previous = undefined;
  schedule();
});
window.addEventListener("resize", schedule);
appearance();
