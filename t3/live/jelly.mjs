// Port of ds/blue_dragon/jellyfish.luau. The 26×33 pose pass computes the
// inverse deformation once per frame, shared by all painted pixels.
export const poseShader = `
vec3 poseValue(int frame, int row) {
    // Interpolating stored bytes separately introduces a visible jump at carries.
    ivec2 xy = ivec2(frame & 1023, row);
    vec3 high = texelFetch(swim, xy, 0).rgb;
    vec3 low = texelFetch(swim, xy + ivec2(0, 201), 0).rgb;
    return (256.0 * high + low) / 257.0;
}

vec3 poseAt(float frame, int row) {
    int i = int(floor(frame));
    float t = fract(frame);
    vec3 a = poseValue(i - 1, row);
    vec3 b = poseValue(i, row);
    vec3 c = poseValue(i + 1, row);
    vec3 d = poseValue(i + 2, row);
    return b + 0.5*t*((c-a) + t*((2.0*a - 5.0*b + 4.0*c - d) + t*(3.0*(b-c) + d-a)));
}

vec2 bellPosition(vec2 p, vec3 left, vec3 right) {
    vec3 stroke = mix(left, right, smoothstep(51.0, 149.0, p.x));
    float core = stroke.r;
    float rim = (stroke.g - 0.30) / 0.55;
    float shoulder = smoothstep(8.0, 70.0, p.y);
    float lip = smoothstep(51.0, 80.0, p.y);
    float edge = min(1.35, abs(p.x - 100.0) / 77.0);
    float width = 1.045 - core*(0.065 + 0.19*shoulder) - 0.245*rim*lip;
    float drop = core*(-6.0 + 10.5*shoulder) + lip*(rim*(3.8 + 9.0*edge*edge) + 4.9*edge*edge*stroke.b);
    return vec2(100.0 + (p.x - 100.0)*width, 55.0 + 0.79*(p.y - 55.0) + drop);
}

vec2 bellInverse(vec2 q, vec3 left, vec3 right) {
    vec2 rest = vec2(q.x, 55.0 + (q.y - 55.0) / 0.79);

    for (int i = 0; i < 4; i++) {
        vec2 point = bellPosition(rest, left, right);
        vec2 err = point - q;
        if (dot(err, err) < 1e-10) break;

        vec2 dx = (bellPosition(rest + vec2(0.25, 0), left, right) - point) * 4.0;
        vec2 dy = (bellPosition(rest + vec2(0, 0.25), left, right) - point) * 4.0;
        float det = max(0.20, dx.x*dy.y - dx.y*dy.x);
        vec2 delta = vec2(dy.y*err.x - dy.x*err.y, dx.x*err.y - dx.y*err.x) / det;
        rest -= clamp(delta, -40.0, 40.0);
    }

    return rest - q;
}

vec4 layer() {
    ivec2 cell = ivec2(gl_FragCoord.xy);
    float frame = 1024.0 * fract(time / 32.0);

    if (cell.x < 19) {
        vec2 q = vec2(cell) * vec2(200.0/18.0, 144.0/32.0);
        return vec4(bellInverse(q, poseAt(frame, 1), poseAt(frame, 2)), 0, 1);
    }

    if (cell.x < 25) {
        int row = 3 + (cell.x - 19)*33 + cell.y;
        vec3 v = poseAt(frame, row) - 0.5;
        float sn = 2.0 * v.b;
        return vec4(300.0*v.r, 160.0*v.g, sn, sqrt(max(0.0, 1.0 - sn*sn)));
    }

    if (cell.y > 1) return vec4(0);

    // Split the transform across two texels to preserve subpixel motion in FP16.
    vec3 path = poseAt(frame, 0);
    float heading = (path.z - 0.5) * 3.14159265;
    vec4 transform = 128.0 * vec4(path.xy, cos(heading), sin(heading));
    if (cell.y == 0) return floor(transform) / 128.0;
    return fract(transform);
}
`;

export const jellyShader = `
vec2 bellSource(vec2 q) {
    vec2 cell = clamp(q * vec2(18.0/200.0, 32.0/144.0), vec2(0), vec2(18, 32));
    return q + textureLod(pose, (cell + 0.5) / vec2(26, 33), 0.0).xy;
}

vec2 strandSource(vec2 q, float part, float root) {
    float row = 32.0 * clamp((q.y - 48.0) / 240.0, 0.0, 1.0);
    vec4 m = textureLod(pose, vec2(19.5 + part, 0.5 + row) / vec2(26, 33), 0.0);
    float dx = q.x - root;
    return vec2(root + m.x + m.w*dx, q.y + m.y - m.z*dx);
}

// The painted atlas already includes its own four detail levels.
vec4 inkLevel(vec2 texel, float level) {
    const vec2 offsets[4] = vec2[4](vec2(0), vec2(0, 1320), vec2(600, 1320), vec2(900, 1320));
    vec2 at = offsets[int(level)] + texel * exp2(-level);
    vec4 ink = textureLod(jelly, at / vec2(textureSize(jelly, 0)), 0.0);
    return vec4(ink.rgb * ink.a, ink.a);
}

vec4 pigment(vec2 p, vec4 crop, vec2 origin, float lod) {
    if (any(lessThan(p, crop.xy)) || any(greaterThanEqual(p, crop.zw))) return vec4(0);

    vec2 texel = 2.5 * (origin + p - crop.xy + vec2(0, 264.0 * params[0].x));
    float base = floor(lod);
    vec4 ink = inkLevel(texel, base);
    if (lod == base) return ink;
    return mix(ink, inkLevel(texel, base + 1.0), fract(lod));
}

vec4 over(vec4 under, vec4 ink) {
    return ink + under * (1.0 - ink.a);
}

vec4 arm(vec2 q, float part, float root, vec4 crop, float x, float lod) {
    return pigment(strandSource(q, part, root), crop, vec2(x, 0), lod);
}

vec4 layer() {
    vec4 path = texelFetch(pose, ivec2(25, 0), 0) + texelFetch(pose, ivec2(25, 1), 0) / 128.0;
    float units = 232.0 / max(1.0, size.y - 8.0);
    float width = units * size.x;
    float zoom = 0.765 * clamp(width / 275.0, 0.48, 1.0);
    float lod = clamp(log2(2.5 * units / (zoom * scale)) - 0.18, 0.0, 3.0);
    float inset = 5.0 + 10.0 * (1.0 - smoothstep(390.0, 535.0, width));
    vec2 center = vec2(width*0.5 + (2.0*path.x - 1.0)*max(0.0, width*0.5 - 112.0*zoom - inset),
                       72.0 + (path.y - 0.5)*128.0);
    vec2 d = ((uv * size - vec2(0, 4)) * units - center) / zoom;
    vec2 q = vec2(path.z*d.x + path.w*d.y, -path.w*d.x + path.z*d.y) + vec2(100, 55);
    if (q.x < -86.0 || q.x > 285.0 || q.y < 0.0 || q.y > 289.0) return vec4(0);

    vec4 ink = vec4(0);

    if (q.y > 48.0) {
        if (q.y < 226.0) {
            vec2 ends = mix(strandSource(q, 0.0, 28.0), strandSource(q, 1.0, 172.0), smoothstep(28.0, 172.0, q.x));
            vec2 fringe = mix(bellSource(q), ends, smoothstep(95.0, 138.0, q.y));
            ink = pigment(fringe, vec4(0, 60, 200, 212), vec2(0, 108), lod);
        }

        ink = over(ink, arm(q, 2.0, 64.0, vec4(24, 60, 88, 267), 201.0, lod));
        ink = over(ink, arm(q, 3.0, 130.0, vec4(107, 60, 169, 267), 267.0, lod));
        ink = over(ink, arm(q, 4.0, 83.0, vec4(53, 60, 105, 267), 331.0, lod));
        ink = over(ink, arm(q, 5.0, 108.0, vec4(82, 60, 157, 267), 385.0, lod));
    }

    if (q.y < 123.0) {
        ink = over(ink, pigment(bellSource(q), vec4(0, 0, 200, 104), vec2(0), lod));
    }

    return vec4(ink.rgb / max(ink.a, 0.00001), ink.a);
}
`;
