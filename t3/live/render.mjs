// Project in CSS pixels. Rounding the bounds of a moving fish to the
// framebuffer's integer viewport would introduce a small judder every stroke.
const vertex = `#version 300 es
uniform vec2 page;
uniform vec2 origin;
uniform vec2 size;
out vec2 uv;
void main() {
    uv = vec2(gl_VertexID & 1, gl_VertexID >> 1);
    vec2 xy = (origin + uv * size) / page;
    gl_Position = vec4(xy * vec2(2,-2) + vec2(-1,1), 0, 1);
}`;

function compile(gl, type, source) {
  const shader = gl.createShader(type);
  gl.shaderSource(shader, source);
  gl.compileShader(shader);

  return shader;
}

function link(gl, vs, body, textures) {
  const fragment = `#version 300 es
precision highp float;
precision highp int;
precision highp sampler2D;
in vec2 uv;
uniform vec2 size;
uniform float scale;
uniform float time;
uniform vec4 params[3];
${textures.map(name => `uniform sampler2D ${name};`).join("\n")}
out vec4 color;
${body}
void main() { color = layer(); }`;

  const fs = compile(gl, gl.FRAGMENT_SHADER, fragment);
  const handle = gl.createProgram();
  gl.attachShader(handle, vs);
  gl.attachShader(handle, fs);
  gl.linkProgram(handle);
  gl.deleteShader(fs);

  return handle;
}

function program(gl, handle, textures) {
  if (!gl.getProgramParameter(handle, gl.LINK_STATUS)) {
    throw new Error(gl.getProgramInfoLog(handle));
  }

  const location = name => gl.getUniformLocation(handle, name);
  gl.useProgram(handle);

  for (const [unit, name] of textures.entries()) {
    const sampler = location(name);

    if (sampler !== null) gl.uniform1i(sampler, unit);
  }

  return {
    handle,
    page: location("page"),
    origin: location("origin"),
    size: location("size"),
    params: location("params[0]"),
    scale: location("scale"),
    time: location("time"),
  };
}

function bindTexture(gl, unit) {
  const texture = gl.createTexture();
  gl.activeTexture(gl.TEXTURE0 + unit);
  gl.bindTexture(gl.TEXTURE_2D, texture);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);

  return texture;
}

async function upload(gl, file, unit) {
  const response = await fetch(new URL(file, import.meta.url));

  if (!response.ok) throw new Error(`Missing Blue Sea Dragon texture ${file}`);

  // These include numeric displacement fields and the low bytes of every
  // jelly pose. Browser colour management must not change those values.
  const bitmap = await createImageBitmap(await response.blob(), {
    premultiplyAlpha: "none",
    colorSpaceConversion: "none",
  });

  bindTexture(gl, unit);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, bitmap);
  bitmap.close();
}

function poseTarget(gl, unit) {
  if (!gl.getExtension("EXT_color_buffer_float") && !gl.getExtension("EXT_color_buffer_half_float")) {
    throw new Error("Jelly pose rendering requires half-float support");
  }

  const texture = bindTexture(gl, unit);
  gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA16F, 26, 33);
  const target = gl.createFramebuffer();
  gl.bindFramebuffer(gl.FRAMEBUFFER, target);
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, texture, 0);

  if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) {
    throw new Error("Could not render jelly poses");
  }

  gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  return target;
}

export async function createRenderer(canvas, textures, shaders) {
  const gl = canvas.getContext("webgl2", {
    alpha: true, antialias: false, depth: false, stencil: false, premultipliedAlpha: true,
  });

  if (!gl) throw new Error("WebGL 2 unavailable");

  const target = shaders.pose ? poseTarget(gl, textures.length) : null;
  const units = target ? [...textures, "pose"] : textures;
  const parallel = gl.getExtension("KHR_parallel_shader_compile");
  const vs = compile(gl, gl.VERTEX_SHADER, vertex);
  const handles = Object.entries(shaders).map(([key, source]) => [key, link(gl, vs, source, units)]);
  gl.deleteShader(vs);

  // Status and uniform queries can stall the UI thread until the driver finishes.
  await Promise.all(textures.map((name, index) => upload(gl, name + ".webp", index)));

  if (parallel) {
    while (!gl.isContextLost() && handles.some(([, handle]) => !gl.getProgramParameter(handle, parallel.COMPLETION_STATUS_KHR))) {
      await new Promise(requestAnimationFrame);
    }
  }

  const programs = new Map(handles.map(([key, handle]) => [key, program(gl, handle, units)]));

  // The source paints are straight RGBA. The browser composites the
  // drawing buffer as premultiplied alpha, including translucent fin edges.
  gl.blendFuncSeparate(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA, gl.ONE, gl.ONE_MINUS_SRC_ALPHA);

  let current;
  let seconds;
  let ratio;
  let pageWidth;
  let pageHeight;

  function draw(key, x, y, width, height, values) {
    const shader = programs.get(key);

    if (shader !== current) {
      gl.useProgram(shader.handle);
      gl.uniform2f(shader.page, pageWidth, pageHeight);

      if (shader.scale !== null) gl.uniform1f(shader.scale, ratio);
      if (shader.time !== null) gl.uniform1f(shader.time, seconds);

      current = shader;
    }

    gl.uniform2f(shader.origin, x, y);
    gl.uniform2f(shader.size, width, height);

    if (values) gl.uniform4fv(shader.params, values);

    gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
  }

  function begin(width, height, dpr, time) {
    const w = Math.round(width * dpr);
    const h = Math.round(height * dpr);

    if (canvas.width !== w) canvas.width = w;
    if (canvas.height !== h) canvas.height = h;

    current = null;
    ratio = dpr;
    seconds = time;

    if (target) {
      pageWidth = 26;
      pageHeight = 33;
      gl.disable(gl.BLEND);
      gl.bindFramebuffer(gl.FRAMEBUFFER, target);
      gl.viewport(0, 0, 26, 33);
      draw("pose", 0, 0, 26, 33);
      gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    }

    pageWidth = width;
    pageHeight = height;
    gl.viewport(0, 0, w, h);
    gl.clear(gl.COLOR_BUFFER_BIT);
    gl.enable(gl.BLEND);
  }

  return { begin, draw };
}
