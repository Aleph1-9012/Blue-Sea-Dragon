// ds/blue_dragon/ink.luau uses the same "composer-body" seed at every width.
// Only the centres travel when the composer resizes. The lobes stay in points.
function makeWashes() {
  let seed = 7;

  for (const char of "composer-body") seed = (seed * 31 + char.charCodeAt(0)) >>> 0;

  function random() {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;

    return seed / 4294967296;
  }

  const loose = { dark: "#7fa8f0", light: "#4e84e2", dots: [], alpha: 0, count: 0 };
  const bands = { dark: "#4e84e2", light: "#183ca2", dots: [], alpha: 0, count: 0 };
  const core = { dark: "#cddef5", light: "#cddef5", dots: [], alpha: 0, count: 0 };

  function blot(x, y, radius, tone, angle, stretch) {
    let wash = bands;

    if (tone < .3) wash = core;
    else if (tone < .6) wash = loose;

    const r = wash === core ? radius / 2 : radius;
    const cos = Math.cos(angle);
    const sin = Math.sin(angle);
    const lobes = 4 + Math.floor(random() * 5);

    for (let i = 0; i < lobes; i++) {
      const u = (random() - .5) * 1.4 * r * stretch;
      const v = (random() - .5) * 1.3 * r;
      const size = Math.max(.8, (.3 + random() * .38) * r);
      wash.dots.push({ position: 1 - x, dx: u * cos + v * sin, y: y + v * cos - u * sin, size });
    }

    wash.count++;
    wash.alpha += (.62 + tone * .2) * (.85 + random() * .2);
  }

  for (let i = 0; i < 160; i++) {
    const x = (i + .5) / 160 * .97;
    const tail = Math.max(0, (x - .6) / .37);

    if (tail > 0 && random() < tail * .75) {
      blot(x + (random() - .5) * .01, (random() - .5) * 9.9,
        4.4 * (.5 + random() * .4) * (1 - tail * .4), .35 + random() * .2, 0, 1.6);
      continue;
    }

    const thin = 1 - tail * .55;
    const head = Math.max(0, 1 - x / .08);
    blot(x, 0, 4.4 * .8 * thin, .12 + random() * .12 + head * .4, 0, 2.8);

    for (const side of [-1, 1]) {
      blot(x + (random() - .5) * .004, side * 2.7 * thin, 4.4 * (.62 + random() * .3) * thin,
        .72 + random() * .18 - tail * .25, (random() - .5) * .25, 3);
    }
  }

  return [loose, bands, core];
}

let washes;

// Leave room for the last lobes to extend beyond the centre of the head.
const bleed = 9;

export function drawInk(ctx, width, height, paper) {
  washes ??= makeWashes();

  for (const wash of washes) {
    ctx.beginPath();

    for (const dot of wash.dots) {
      const x = dot.position * (width - bleed) + dot.dx;
      const y = height / 2 + dot.y;
      ctx.moveTo(x + dot.size, y);
      ctx.arc(x, y, dot.size, 0, 2 * Math.PI);
    }

    ctx.fillStyle = paper ? wash.light : wash.dark;
    ctx.globalAlpha = wash.alpha / wash.count;
    ctx.fill();
  }
}

function stroke(width, height, paper) {
  const canvas = document.createElement("canvas");
  canvas.width = Math.round(width * devicePixelRatio);
  canvas.height = Math.round(height * devicePixelRatio);
  const ctx = canvas.getContext("2d", { willReadFrequently: true });

  if (!ctx) return;

  ctx.scale(canvas.width / width, canvas.height / height);
  drawInk(ctx, width, height, paper);

  return canvas.toDataURL();
}

function focusDraft(event) {
  if (!event.target.matches("[data-slot=composer-context-strip], [data-chat-composer-footer]")) return;

  event.currentTarget.querySelector("[data-composer-rich-text]")?.focus({ preventScroll: true });
}

// Both CSS passes share one print. Focus, typing, and pond frames never redraw it.
export function createDivider() {
  let host;
  let footer;
  let paper;
  let last;
  let applied;

  function print() {
    if (!footer) return;

    const style = getComputedStyle(footer, "::before");
    const width = parseFloat(style.width);
    const height = parseFloat(style.height);

    if (!(width > bleed && height > 0)) return;

    if (last?.width !== width || last.height !== height || last.density !== devicePixelRatio || last.paper !== paper) {
      const image = stroke(width, height, paper);

      if (!image) return;

      last = { width, height, paper, density: devicePixelRatio, css: 'url("' + image + '") center / 100% 100%' };
    }

    if (last !== applied) {
      footer.style.setProperty("--bsd-stroke", last.css);
      applied = last;
    }
  }

  const sizes = new ResizeObserver(print);

  function checkDensity() {
    if (last?.density !== devicePixelRatio) print();
  }

  return (shell, light) => {
    const next = shell?.querySelector("[data-chat-composer-footer]");

    if (shell === host && next === footer && paper === light) return;

    if (footer) {
      sizes.disconnect();
      window.removeEventListener("resize", checkDensity);
      footer.style.removeProperty("--bsd-stroke");
      applied = undefined;
      host.removeEventListener("click", focusDraft);
    }

    host = shell;
    footer = next;
    paper = light;

    if (footer) {
      shell.addEventListener("click", focusDraft);
      window.addEventListener("resize", checkDensity);
      sizes.observe(footer);
    }
  };
}
