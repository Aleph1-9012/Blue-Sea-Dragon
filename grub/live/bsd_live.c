/* SPDX-License-Identifier: GPL-3.0-or-later
 * Copyright 2026 Aleph1-9012
 * Portions derived from GNU GRUB, Copyright 2008, 2009 Free Software Foundation, Inc.
 *
 * Blue Sea Dragon's live pond for GRUB's graphical menu. Koi swim under the
 * menu and the lily pads, a moon jelly pulses and lotus petals drift.
 *
 * The module keeps GRUB's own menu viewer, input and boot actions. It draws
 * the pond between the theme's background and its components: each frame
 * repaints only the rectangles a creature left or entered, through GRUB's
 * own redraw, so the menu, its text and the countdown stay on top.
 * Frames are drawn while GRUB waits for a key; a key is never held back.
 *
 * GRUB modules have no floating point. Everything here is 16.16 fixed point.
 */
#include <grub/dl.h>
#include <grub/command.h>
#include <grub/env.h>
#include <grub/menu.h>
#include <grub/menu_viewer.h>
#include <grub/term.h>
#include <grub/time.h>
#include <grub/mm.h>
#include <grub/misc.h>
#include <grub/video.h>
#include <grub/bitmap.h>
#include <grub/bitmap_scale.h>
#include <grub/gui.h>
#include <grub/gfxmenu_view.h>
#include "sine.h"

GRUB_MOD_LICENSE ("GPLv3+");

typedef grub_int32_t fx;
#define ONE 65536
#define FX(v) ((fx) ((v) * 65536.0))
#define PI FX (3.14159265358979)
#define TAU FX (6.28318530717959)
#define UNIT 128            /* simulation unit, in pixels */
#define STEP 1365           /* 1/48 s: the template's own simulation step */
#define FRAME_MS 33
#define MAX_KOI 4
#define MAX_PETALS 4
#define SPRITES (MAX_KOI + 1 + MAX_PETALS)

/* ------------------------------------------------------------ arithmetic */

static inline fx
mul (fx a, fx b)
{
  return (fx) (((grub_int64_t) a * b) >> 16);
}

/* i386 GRUB has no __divdi3: divide through grub_divmod64. */
static fx
fdiv (fx a, fx b)
{
  grub_int64_t n = (grub_int64_t) a << 16;
  int negative = (n < 0) != (b < 0);
  grub_uint64_t q;
  if (!b)
    return a >= 0 ? 0x7fffffff : -0x7fffffff;
  q = grub_divmod64 (n < 0 ? -n : n, b < 0 ? -(grub_int64_t) b : b, 0);
  if (q > 0x7fffffff)
    q = 0x7fffffff;
  return negative ? -(fx) q : (fx) q;
}

static inline fx
clamp (fx v, fx low, fx high)
{
  return v < low ? low : (v > high ? high : v);
}

static inline fx
fmax (fx a, fx b)
{
  return a > b ? a : b;
}

static inline fx
fabs_ (fx a)
{
  return a < 0 ? -a : a;
}

static fx
fsqrt (fx a)
{
  grub_uint64_t n, root = 0, bit = (grub_uint64_t) 1 << 62;
  if (a <= 0)
    return 0;
  n = (grub_uint64_t) a << 16;
  while (bit > n)
    bit >>= 2;
  while (bit)
    {
      if (n >= root + bit)
        {
          n -= root + bit;
          root = (root >> 1) + bit;
        }
      else
        root >>= 1;
      bit >>= 2;
    }
  return (fx) root;
}

static fx
fsin (fx radians)
{
  /* 4096 steps per turn: 4096 / tau = 651.8986, here scaled by 2^16. */
  grub_int64_t index = ((grub_int64_t) radians * 42722326) >> 16;
  unsigned i = (unsigned) (index >> 16) & 4095;
  fx frac = (fx) (index & 0xffff);
  fx a = sine_table[i], b = sine_table[i + 1];
  return (a + (((b - a) * frac) >> 16)) * 2;
}

static fx
fcos (fx radians)
{
  return fsin (radians + PI / 2);
}

static fx
atan_unit (fx z)
{
  fx z2 = mul (z, z);
  fx p = FX (0.0208351);
  p = FX (-0.0851330) + mul (z2, p);
  p = FX (0.1801410) + mul (z2, p);
  p = FX (-0.3302995) + mul (z2, p);
  p = FX (0.9998660) + mul (z2, p);
  return mul (z, p);
}

static fx
fatan2 (fx y, fx x)
{
  fx ax = fabs_ (x), ay = fabs_ (y), r;
  if (!ax && !ay)
    return 0;
  r = ax >= ay ? atan_unit (fdiv (ay, ax)) : PI / 2 - atan_unit (fdiv (ax, ay));
  if (x < 0)
    r = PI - r;
  return y < 0 ? -r : r;
}

static fx
wrap (fx angle)
{
  while (angle >= PI)
    angle -= TAU;
  while (angle < -PI)
    angle += TAU;
  return angle;
}

/* value + (target - value) * (1 - exp(-rate * dt)), the template's follow. */
static fx
follow (fx value, fx target, fx rate)
{
  fx k = mul (rate, STEP);
  fx k2 = mul (k, k);
  fx alpha = k - k2 / 2 + mul (k2, k) / 6;
  return value + mul (target - value, alpha);
}

static fx
smooth (fx t)
{
  t = clamp (t, 0, ONE);
  return mul (mul (t, t), FX (3.0) - 2 * t);
}

/* ------------------------------------------------------------------ art */

struct sprite_art {
  int width, height;
  grub_uint32_t *paint;   /* premultiplied R, G, B, A bytes */
};

struct layer {
  struct grub_video_bitmap *out;   /* straight RGBA, as GRUB blends it */
  int capacity_w, capacity_h;
  grub_video_rect_t drawn;         /* what `out` holds, on screen */
  int shown;
};

static grub_uint32_t recip[256];

static grub_uint32_t
lerp2 (grub_uint32_t a, grub_uint32_t b, unsigned f)
{
  unsigned g = 256 - f;
  grub_uint32_t rb = (((a & 0xff00ff) * g + (b & 0xff00ff) * f) >> 8) & 0xff00ff;
  grub_uint32_t ga = (((a >> 8) & 0xff00ff) * g + ((b >> 8) & 0xff00ff) * f) & 0xff00ff00;
  return rb | ga;
}

/* Bilinear premultiplied sample; x and y are 16.16 source pixels. */
static inline grub_uint32_t
sample (const struct sprite_art *art, fx x, fx y)
{
  int ix = x >> 16, iy = y >> 16;
  const grub_uint32_t *row;
  grub_uint32_t top, bottom;
  unsigned fx_ = (x >> 8) & 255, fy = (y >> 8) & 255;
  if (ix < 0 || iy < 0 || ix >= art->width - 1 || iy >= art->height - 1)
    return 0;
  row = art->paint + iy * art->width + ix;
  if (!(row[0] | row[1] | row[art->width] | row[art->width + 1]))
    return 0;
  top = lerp2 (row[0], row[1], fx_);
  bottom = lerp2 (row[art->width], row[art->width + 1], fx_);
  return lerp2 (top, bottom, fy);
}

static inline grub_uint32_t
unpremultiply (grub_uint32_t p)
{
  grub_uint32_t a = p >> 24, r, g, b;
  if (!a)
    return 0;
  if (a == 255)
    return p;
  r = ((p & 0xff) * recip[a]) >> 16;
  g = (((p >> 8) & 0xff) * recip[a]) >> 16;
  b = (((p >> 16) & 0xff) * recip[a]) >> 16;
  return (a << 24) | (grub_min (b, 255U) << 16) | (grub_min (g, 255U) << 8) | grub_min (r, 255U);
}

static void
free_art (struct sprite_art *art)
{
  grub_free (art->paint);
  art->paint = 0;
  art->width = art->height = 0;
}

static grub_err_t
load_art (struct sprite_art *art, const char *dir, const char *name)
{
  struct grub_video_bitmap *bitmap = 0;
  struct grub_video_mode_info info;
  grub_uint8_t *data;
  char *path = grub_xasprintf ("%s/live/%s", dir, name);
  unsigned i, count;
  grub_err_t err;
  if (!path)
    return grub_errno;
  err = grub_video_bitmap_load (&bitmap, path);
  grub_free (path);
  if (err)
    return err;
  grub_video_bitmap_get_mode_info (bitmap, &info);
  if (info.blit_format != GRUB_VIDEO_BLIT_FORMAT_RGBA_8888)
    {
      grub_video_bitmap_destroy (bitmap);
      return grub_error (GRUB_ERR_BAD_FILE_TYPE, "%s is not RGBA", name);
    }
  art->width = info.width;
  art->height = info.height;
  count = info.width * info.height;
  art->paint = grub_malloc (count * sizeof (grub_uint32_t));
  if (!art->paint)
    {
      grub_video_bitmap_destroy (bitmap);
      return grub_errno;
    }
  data = grub_video_bitmap_get_data (bitmap);
  for (i = 0; i < count; i++)
    {
      grub_uint32_t r = data[4 * i], g = data[4 * i + 1], b = data[4 * i + 2], a = data[4 * i + 3];
      art->paint[i] = ((r * a + 127) / 255) | (((g * a + 127) / 255) << 8)
                      | (((b * a + 127) / 255) << 16) | (a << 24);
    }
  grub_video_bitmap_destroy (bitmap);
  return GRUB_ERR_NONE;
}

static grub_err_t
make_layer (struct layer *l, int w, int h)
{
  l->capacity_w = w;
  l->capacity_h = h;
  l->shown = 0;
  return grub_video_bitmap_create (&l->out, w, h, GRUB_VIDEO_BLIT_FORMAT_RGBA_8888);
}

static grub_uint32_t *
layer_row (struct layer *l, int y)
{
  return (grub_uint32_t *) grub_video_bitmap_get_data (l->out) + y * l->capacity_w;
}

static int
intersect (grub_video_rect_t *out, const grub_video_rect_t *a, const grub_video_rect_t *b)
{
  int x = grub_max (a->x, b->x), y = grub_max (a->y, b->y);
  int right = grub_min (a->x + (int) a->width, b->x + (int) b->width);
  int bottom = grub_min (a->y + (int) a->height, b->y + (int) b->height);
  out->x = x;
  out->y = y;
  out->width = grub_max (0, right - x);
  out->height = grub_max (0, bottom - y);
  return out->width && out->height;
}

static grub_video_rect_t
unite (grub_video_rect_t a, grub_video_rect_t b)
{
  int right, bottom;
  if (!a.width || !a.height)
    return b;
  if (!b.width || !b.height)
    return a;
  right = grub_max (a.x + a.width, b.x + b.width);
  bottom = grub_max (a.y + a.height, b.y + b.height);
  a.x = grub_min (a.x, b.x);
  a.y = grub_min (a.y, b.y);
  a.width = right - a.x;
  a.height = bottom - a.y;
  return a;
}

/* Rotate `art` about its pivot (px, py) to `angle`, centred on screen point
 * (cx, cy). `bend`, indexed by source column, moves that column across the
 * body. Writes the result into `l` and records where it lies. */
static void
draw_turned (struct layer *l, const struct sprite_art *art, fx cx, fx cy,
             fx angle, fx px, fx py, const fx *bend, fx margin,
             const grub_video_rect_t *screen)
{
  fx c = fcos (angle), s = fsin (angle);
  fx corners[4][2] = { { -px, -py - margin }, { (art->width << 16) - px, -py - margin },
                       { -px, (art->height << 16) - py + margin },
                       { (art->width << 16) - px, (art->height << 16) - py + margin } };
  fx x0 = 0x7fffffff, y0 = 0x7fffffff, x1 = -0x7fffffff, y1 = -0x7fffffff;
  grub_video_rect_t box, clipped;
  int i, x, y;
  for (i = 0; i < 4; i++)
    {
      fx sx = cx + mul (corners[i][0], c) - mul (corners[i][1], s);
      fx sy = cy + mul (corners[i][0], s) + mul (corners[i][1], c);
      x0 = grub_min (x0, sx); x1 = grub_max (x1, sx);
      y0 = grub_min (y0, sy); y1 = grub_max (y1, sy);
    }
  box.x = (x0 >> 16) - 1;
  box.y = (y0 >> 16) - 1;
  box.width = grub_min ((x1 >> 16) + 2 - box.x, l->capacity_w);
  box.height = grub_min ((y1 >> 16) + 2 - box.y, l->capacity_h);
  if (!intersect (&clipped, &box, screen))
    {
      l->shown = 0;
      l->drawn.width = l->drawn.height = 0;
      return;
    }
  for (y = 0; y < (int) clipped.height; y++)
    {
      grub_uint32_t *out = layer_row (l, y);
      /* Local coordinates of this row's first pixel centre. */
      fx dx = ((clipped.x) << 16) + ONE / 2 - cx;
      fx dy = ((clipped.y + y) << 16) + ONE / 2 - cy;
      fx lx = mul (dx, c) + mul (dy, s) + px;
      fx ly = -mul (dx, s) + mul (dy, c) + py;
      for (x = 0; x < (int) clipped.width; x++, lx += c, ly -= s)
        {
          int column = lx >> 16;
          fx sy = ly;
          if (column < 0 || column >= art->width)
            {
              out[x] = 0;
              continue;
            }
          if (bend)
            sy -= bend[column];
          out[x] = unpremultiply (sample (art, lx - ONE / 2, sy - ONE / 2));
        }
    }
  l->drawn = clipped;
  l->shown = 1;
}

/* ------------------------------------------------------------------ koi
 * A port of ds/blue_dragon/swim_motion.luau. Positions are in simulation
 * units (UNIT pixels); rates and stroke timing are in body lengths and
 * seconds, so every profile swims with the same gait. */

struct koi {
  fx x, y, vx, vy, heading, length, inverse_length;
  fx frequency, phase, cadence, rate, effort, tail_effort;
  fx steer, yaw, bend, tail_bend, caution;
  int coasting;
  fx time_left, coast_age, intensity, tx, ty, goal_time, next_turn;
  grub_uint32_t seed;
  int side[MAX_KOI];
  struct sprite_art art;
  fx *columns;
};

static const struct {
  fx frequency, x, y, heading, phase, glide;
} school_profile[MAX_KOI] = {
  { FX (1.43), FX (0.20), FX (0.46), FX (-0.38), 0, FX (0.04) },
  { FX (1.73), FX (0.77), FX (0.60), FX (2.82), FX (3.14159), FX (0.32) },
  { FX (1.57), FX (0.29), FX (0.76), FX (-0.92), FX (1.81), FX (0.52) },
  { FX (1.84), FX (0.72), FX (0.25), FX (2.18), FX (4.35), FX (0.21) },
};

static struct koi school[MAX_KOI];
static int koi_count;
static fx pond_w, pond_h;   /* in simulation units */

static fx
random (struct koi *f)
{
  f->seed ^= f->seed << 13;
  f->seed ^= f->seed >> 17;
  f->seed ^= f->seed << 5;
  return (fx) (f->seed >> 16);
}

static void
goal (struct koi *f)
{
  int i;
  for (i = 0; i < 6; i++)
    {
      fx bearing = f->heading + mul (random (f) - ONE / 2, FX (2.30));
      fx reach = mul (f->length, FX (1.35) + mul (FX (2.4), random (f)));
      fx x = f->x + mul (fcos (bearing), reach), y = f->y + mul (fsin (bearing), reach);
      fx margin = mul (FX (0.55), f->length);
      if (x > margin && x < pond_w - margin && y > margin && y < pond_h - margin)
        {
          f->tx = x;
          f->ty = y;
          f->goal_time = FX (2.3) + mul (FX (3.0), random (f));
          return;
        }
    }
  f->tx = mul (pond_w, FX (0.26) + mul (FX (0.48), random (f)));
  f->ty = mul (pond_h, FX (0.26) + mul (FX (0.48), random (f)));
  f->goal_time = FX (2.6);
}

static fx
bearing (struct koi *f)
{
  fx dx, dy, distance, c, s, nx, ny, margin, wall_x, wall_y;
  int other;
  f->goal_time -= STEP;
  dx = f->tx - f->x;
  dy = f->ty - f->y;
  if (f->goal_time <= 0 || mul (dx, dx) + mul (dy, dy) < mul (mul (FX (0.58), f->length), mul (FX (0.58), f->length)))
    {
      goal (f);
      dx = f->tx - f->x;
      dy = f->ty - f->y;
    }
  distance = fmax (ONE / UNIT, fsqrt (mul (dx, dx) + mul (dy, dy)));
  dx = fdiv (dx, distance);
  dy = fdiv (dy, distance);
  c = fcos (f->heading);
  s = fsin (f->heading);
  f->caution = 0;
  for (other = 0; other < koi_count; other++)
    {
      struct koi *peer = &school[other];
      fx rx, ry, rvx, rvy, speed2, ahead, ax, ay, gap, room, present, near, conflict, closing;
      if (peer == f)
        continue;
      rx = peer->x - f->x;
      ry = peer->y - f->y;
      rvx = peer->vx - f->vx;
      rvy = peer->vy - f->vy;
      speed2 = fmax (ONE / (UNIT * UNIT) + 1, mul (rvx, rvx) + mul (rvy, rvy));
      ahead = clamp (fdiv (-(mul (rx, rvx) + mul (ry, rvy)), speed2), 0, FX (2.0));
      ax = rx + mul (ahead, rvx);
      ay = ry + mul (ahead, rvy);
      gap = fmax (ONE / UNIT, fsqrt (mul (ax, ax) + mul (ay, ay)));
      room = mul (FX (0.70), f->length + peer->length);
      present = fmax (ONE / UNIT, fsqrt (mul (rx, rx) + mul (ry, ry)));
      near = clamp (ONE - fdiv (present, room), 0, ONE);
      conflict = clamp (ONE - fdiv (gap, room), 0, ONE);
      if (conflict > 0)
        {
          fx repel = mul (FX (2.95), conflict);
          if (!f->side[other])
            f->side[other] = mul (c, ay) - mul (s, ax) > mul (FX (0.12), f->length) ? -1 : 1;
          dx -= mul (repel, fdiv (ax, gap) + s * f->side[other]) + mul (mul (FX (3.5), near), fdiv (rx, present));
          dy -= mul (repel, fdiv (ay, gap) - c * f->side[other]) + mul (mul (FX (3.5), near), fdiv (ry, present));
        }
      else
        f->side[other] = 0;
      closing = clamp (fdiv (mul (c, rx) + mul (s, ry), present), 0, ONE);
      f->caution = fmax (f->caution, fmax (near, mul (conflict, closing)));
    }
  /* Look past the nose. Give the wall the deciding vote when it is close. */
  nx = f->x + mul (FX (1.27), f->vx) + mul (mul (FX (0.48), f->length), c);
  ny = f->y + mul (FX (1.27), f->vy) + mul (mul (FX (0.48), f->length), s);
  margin = mul (FX (0.95), f->length);
  wall_x = fmax (0, ONE - fdiv (nx, margin)) - fmax (0, ONE - fdiv (pond_w - nx, margin));
  wall_y = fmax (0, ONE - fdiv (ny, margin)) - fmax (0, ONE - fdiv (pond_h - ny, margin));
  dx += mul (FX (5.1), wall_x);
  dy += mul (FX (5.1), wall_y);
  f->caution = fmax (f->caution, clamp (-mul (c, wall_x) - mul (s, wall_y), 0, ONE));
  return fatan2 (mul (c, dy) - mul (s, dx), mul (c, dx) + mul (s, dy));
}

static void
gait (struct koi *f, fx error)
{
  f->time_left -= STEP;
  if (f->coasting)
    {
      fx draw;
      int strokes;
      f->coast_age += STEP;
      if (f->time_left > 0 && (f->coast_age < FX (0.25) || fabs_ (error) < FX (1.12)))
        return;
      draw = random (f);
      strokes = draw < FX (0.29) ? 1 : (draw < FX (0.65) ? 2 : (draw < FX (0.9) ? 3 : 4));
      f->cadence = mul (f->frequency, FX (0.82) + mul (FX (0.33), random (f)));
      f->intensity = FX (0.71) + mul (FX (0.34), random (f));
      f->time_left = fdiv (FX (0.11) + strokes * FX (0.5), f->cadence);
      f->coasting = 0;
    }
  else if (f->time_left <= 0)
    {
      f->coasting = 1;
      f->coast_age = 0;
      f->time_left = mul (FX (0.52) + mul (FX (0.78), random (f)), fdiv (FX (1.52), f->frequency));
    }
}

static void
propel (struct koi *f, fx thrust, fx drag)
{
  fx c = fcos (f->heading), s = fsin (f->heading);
  fx forward = mul (mul (f->vx, c) + mul (f->vy, s), f->inverse_length);
  fx side = mul (mul (-mul (f->vx, s) + mul (f->vy, c), f->inverse_length), FX (0.846482));
  fx vx, vy;
  forward = fmax (0, forward + mul (thrust - mul (drag, mul (forward, forward)) - mul (FX (0.12), forward), STEP));
  vx = mul (mul (forward, c) - mul (side, s), f->length);
  vy = mul (mul (forward, s) + mul (side, c), f->length);
  f->x += mul ((f->vx + vx) / 2, STEP);
  f->y += mul ((f->vy + vy) / 2, STEP);
  f->vx = vx;
  f->vy = vy;
}

static void
swim (struct koi *f, fx error)
{
  fx drive, cadence, speed, limit, request, purchase, curve, sweep, thrust;
  gait (f, error);
  drive = f->coasting ? 0 : f->intensity;
  /* The last wave still travels to the peduncle after the shoulder relaxes. */
  f->effort = follow (f->effort, drive, f->coasting ? FX (8.5) : FX (10.5));
  f->tail_effort = follow (f->tail_effort, f->effort, f->coasting ? FX (6.7) : FX (8.5));
  cadence = f->coasting ? FX (0.56) : f->cadence;
  f->rate = follow (f->rate, cadence, f->coasting ? FX (3.8) : FX (7.0));
  f->phase = wrap (f->phase + mul (mul (TAU, f->rate), STEP));
  if (fabs_ (error) > FX (2.45) && ((error < 0) != (f->steer < 0)) && fabs_ (f->steer) > FX (0.36))
    error = -error;
  speed = mul (fsqrt (mul (f->vx, f->vx) + mul (f->vy, f->vy)), f->inverse_length);
  limit = FX (1.75) + mul (FX (0.85), f->caution);
  request = clamp (mul (FX (1.75), error), -limit, limit);
  f->steer = follow (f->steer, request, FX (3.5) + mul (FX (2.5), f->caution));
  purchase = FX (0.54) + mul (FX (0.63), f->tail_effort) + mul (FX (0.25), f->caution);
  f->yaw = follow (f->yaw, mul (mul (f->steer, speed + mul (FX (0.35), f->caution)), purchase), FX (5.0));
  f->heading = wrap (f->heading + mul (f->yaw, STEP));
  /* Curvature reaches the shoulder first; the aft body loads later. */
  curve = mul (f->steer, FX (0.47) + mul (FX (0.34), f->effort) + mul (FX (0.15), f->caution));
  f->bend = follow (f->bend, curve, FX (6.5));
  f->tail_bend = follow (f->tail_bend, mul (FX (1.24), f->bend) + mul (FX (0.16), f->yaw), FX (3.7));
  sweep = fcos (f->phase);
  thrust = fdiv (mul (mul (FX (0.70) + mul (FX (2.35), mul (sweep, sweep)), f->effort), f->tail_effort),
                 ONE + mul (FX (0.23), fabs_ (f->steer)));
  propel (f, mul (thrust, ONE - mul (FX (0.64), f->caution)),
          FX (0.44) + mul (FX (0.84), f->effort) + mul (FX (2.2), f->caution));
}

static void
step_school (void)
{
  int i;
  /* Everyone sees the same positions before anyone moves. */
  for (i = 0; i < koi_count; i++)
    school[i].next_turn = bearing (&school[i]);
  for (i = 0; i < koi_count; i++)
    swim (&school[i], school[i].next_turn);
}

/* The painted tile spans 1.1 body lengths: x from -0.55 to 0.55 and y from
 * -0.265 to 0.395, head to the right. For each source column, how far the
 * spine has moved across: the travelling tail wave plus two arcs, one from
 * the shoulder and one, later, from the joint behind it. */
static void
koi_columns (struct koi *f)
{
  fx px_per_length = fdiv (f->art.width << 16, FX (1.1));
  int column;
  for (column = 0; column < f->art.width; column++)
    {
      fx x = fdiv ((column << 16) + ONE / 2, px_per_length) - FX (0.55);
      fx q = clamp (FX (0.5) - x, 0, FX (1.08));
      fx a = FX (0.025) + mul (q, FX (-0.065) + mul (FX (0.14), q));
      fx t = clamp (fdiv (q - FX (0.18), FX (0.72)), 0, ONE);
      fx power = f->effort + mul (f->tail_effort - f->effort, smooth (t));
      fx wave = mul (mul (power, a), fsin (f->phase + mul (FX (6.35), ONE - q)));
      fx arc = 0;
      if (x < FX (0.23))
        {
          fx d = FX (0.23) - (x > FX (-0.11) ? x : FX (-0.11));
          arc = mul (f->bend, mul (d, d)) / 2;
          if (x < FX (-0.11))
            {
              fx e = FX (-0.11) - x;
              arc += mul (mul (f->bend, FX (0.34)), e) + mul (f->tail_bend, mul (e, e)) / 2;
            }
        }
      f->columns[column] = mul (wave + arc, px_per_length);
    }
}

/* ---------------------------------------------------------- jelly, petals */

static struct sprite_art jelly_art, petal_art[2];
static fx *jelly_shift, *jelly_widen;
static int have_jelly, petal_count;

struct petal {
  fx x, y, vx, vy, angle, spin, wander;
  int art;
};
static struct petal petals[MAX_PETALS];

/* The bell contracts quickly and relaxes slowly, about every 2.6 s. */
static fx
pulse (fx t)
{
  fx cycle = FX (2.6), p;
  while (t >= cycle)
    t -= cycle;
  if (t < FX (0.45))
    return smooth (fdiv (t, FX (0.45)));
  p = ONE - smooth (fdiv (t - FX (0.45), FX (1.7)));
  return p;
}

/* ----------------------------------------------------------- the viewer */

struct input {
  struct input *next;
  grub_term_input_t term;
  int (*getkey) (grub_term_input_t);
};

static struct layer layers[SPRITES];
static struct grub_video_bitmap *water, *surface;
static char *art_dir;
static int art_w, art_h, art_ready;
static grub_gfxmenu_view_t view;
static struct grub_gui_component_ops canvas_ops;
static struct grub_gui_component_ops *canvas_original;
static struct grub_gfxmenu_timeout_notify *own_notifications, *previous_notifications;
static int owns_notifications, active;
static struct input *inputs;
static grub_err_t (*previous_hook) (int, grub_menu_t, int);
static grub_command_t command;
static char *active_theme;
static grub_uint64_t started, last_step, next_frame;
static fx clock;             /* seconds since the pond started */
static unsigned frames, frame_ms, max_frame_ms, render_ms, paint_ms, swap_ms;

static void
blit_layer (struct layer *l, const grub_video_rect_t *region)
{
  grub_video_rect_t part;
  if (!l->shown || !intersect (&part, &l->drawn, region))
    return;
  grub_video_blit_bitmap (l->out, GRUB_VIDEO_BLIT_BLEND, part.x, part.y,
                          part.x - l->drawn.x, part.y - l->drawn.y,
                          part.width, part.height);
}

/* Between the water and the theme's components: koi, the jelly, the
 * surface with its pads and the menu's glass, then the petals on top. */
static void
paint_pond (void *self, const grub_video_rect_t *region)
{
  int i;
  if (art_ready)
    {
      for (i = 0; i < koi_count; i++)
        blit_layer (&layers[i], region);
      if (have_jelly)
        blit_layer (&layers[MAX_KOI], region);
      if (surface)
        grub_video_blit_bitmap (surface, GRUB_VIDEO_BLIT_BLEND, region->x, region->y,
                                region->x, region->y, region->width, region->height);
      for (i = 0; i < petal_count; i++)
        blit_layer (&layers[MAX_KOI + 1 + i], region);
    }
  canvas_original->paint (self, region);
}

static void
render (void)
{
  int i, y;
  for (i = 0; i < koi_count; i++)
    {
      struct koi *f = &school[i];
      fx px_per_length = fdiv (f->art.width << 16, FX (1.1));
      fx heading = f->heading + mul (FX (0.21), f->bend) + mul (FX (0.02), f->steer - f->bend);
      koi_columns (f);
      draw_turned (&layers[i], &f->art, f->x * UNIT, f->y * UNIT, heading,
                   mul (FX (0.55), px_per_length), mul (FX (0.265), px_per_length),
                   f->columns, mul (FX (0.12), px_per_length), &view->screen);
    }
  if (have_jelly)
    {
      /* The jelly hangs near the right edge, rising a little after each
       * pulse; its arms sway in a wave that travels down them. */
      struct layer *l = &layers[MAX_KOI];
      fx p = pulse (clock), w = jelly_art.width << 16, h = jelly_art.height << 16;
      fx cx = mul (view->screen.width << 16, FX (0.885)) + mul (FX (14.0), fsin (mul (clock, FX (0.23))));
      fx top = mul (view->screen.height << 16, FX (0.47)) - h / 2
               + mul (FX (26.0), fsin (mul (clock, FX (0.37)))) - mul (FX (9.0), p);
      fx squash = ONE + mul (FX (0.035), p);
      fx sway = mul (w, FX (0.05));
      grub_video_rect_t box, clipped;
      int rows = jelly_art.height;
      for (y = 0; y < rows; y++)
        {
          fx depth = fdiv (y << 16, h);
          fx bell = ONE - smooth (fdiv (depth - FX (0.40), FX (0.15)));
          fx arm = clamp (fdiv (depth - FX (0.38), FX (0.62)), 0, ONE);
          jelly_widen[y] = fdiv (ONE, ONE - mul (mul (FX (0.075), p), bell));
          jelly_shift[y] = mul (mul (sway, mul (arm, arm)),
                                fsin (mul (clock, FX (2.1)) - mul (depth, FX (7.5))));
        }
      box.x = ((cx - w / 2 - sway) >> 16) - 2;
      box.y = (top >> 16) - 2;
      box.width = grub_min ((int) ((w + 2 * sway) >> 16) + 4, l->capacity_w);
      box.height = grub_min ((int) (mul (h, squash) >> 16) + 4, l->capacity_h);
      if (intersect (&clipped, &box, &view->screen))
        {
          for (y = 0; y < (int) clipped.height; y++)
            {
              grub_uint32_t *out = layer_row (l, y);
              fx sy = fdiv (((clipped.y + y) << 16) + ONE / 2 - top, squash);
              int row = sy >> 16, x;
              if (row < 0 || row >= rows)
                {
                  grub_memset (out, 0, clipped.width * 4);
                  continue;
                }
              for (x = 0; x < (int) clipped.width; x++)
                {
                  fx dx = ((clipped.x + x) << 16) + ONE / 2 - cx;
                  fx sx = mul (dx, jelly_widen[row]) + w / 2 - jelly_shift[row];
                  out[x] = unpremultiply (sample (&jelly_art, sx - ONE / 2, sy - ONE / 2));
                }
            }
          l->drawn = clipped;
          l->shown = 1;
        }
      else
        l->shown = 0;
    }
  for (i = 0; i < petal_count; i++)
    {
      struct petal *p = &petals[i];
      const struct sprite_art *art = &petal_art[p->art];
      draw_turned (&layers[MAX_KOI + 1 + i], art, p->x, p->y, p->angle,
                   (art->width << 16) / 2, (art->height << 16) / 2, 0, 0, &view->screen);
    }
}

static void
drift_petals (fx dt)
{
  int i;
  fx w = view->screen.width << 16, h = view->screen.height << 16, edge = FX (40.0);
  for (i = 0; i < petal_count; i++)
    {
      struct petal *p = &petals[i];
      p->wander += mul (dt, FX (0.31) + i * FX (0.07));
      p->x += mul (p->vx + mul (FX (4.0), fsin (p->wander)), dt);
      p->y += mul (p->vy + mul (FX (3.0), fcos (mul (p->wander, FX (1.3)))), dt);
      p->angle = wrap (p->angle + mul (p->spin, dt));
      if (p->x > w + edge) p->x = -edge;
      if (p->x < -edge) p->x = w + edge;
      if (p->y > h + edge) p->y = -edge;
      if (p->y < -edge) p->y = h + edge;
    }
}

static void
present (void)
{
  grub_video_rect_t dirty[SPRITES], before[SPRITES];
  int count = 0, i, j, merged, pass;
  grub_uint64_t t0 = grub_get_time_ms ();
  unsigned cost;
  grub_uint64_t t1, t2;
  for (i = 0; i < SPRITES; i++)
    before[i] = layers[i].shown ? layers[i].drawn : (grub_video_rect_t) { 0, 0, 0, 0 };
  render ();
  t1 = grub_get_time_ms ();
  render_ms += t1 - t0;
  for (i = 0; i < SPRITES; i++)
    {
      grub_video_rect_t now = layers[i].shown ? layers[i].drawn : (grub_video_rect_t) { 0, 0, 0, 0 };
      grub_video_rect_t area = unite (before[i], now);
      if (area.width && area.height)
        dirty[count++] = area;
    }
  /* Paint overlapping rectangles once. */
  do
    {
      merged = 0;
      for (i = 0; i < count && !merged; i++)
        for (j = i + 1; j < count; j++)
          {
            grub_video_rect_t overlap;
            if (intersect (&overlap, &dirty[i], &dirty[j]))
              {
                dirty[i] = unite (dirty[i], dirty[j]);
                dirty[j] = dirty[--count];
                merged = 1;
                break;
              }
          }
    }
  while (merged);
  grub_video_set_viewport (0, 0, view->screen.width, view->screen.height);
  for (pass = 0; pass <= view->double_repaint; pass++)
    {
      for (i = 0; i < count; i++)
        {
          grub_video_set_area_status (GRUB_VIDEO_AREA_ENABLED);
          grub_video_set_region (dirty[i].x, dirty[i].y, dirty[i].width, dirty[i].height);
          grub_gfxmenu_view_redraw (view, &dirty[i]);
        }
      if (!pass)
        {
          t2 = grub_get_time_ms ();
          grub_video_swap_buffers ();
          swap_ms += grub_get_time_ms () - t2;
        }
    }
  paint_ms += grub_get_time_ms () - t1;
  grub_video_set_area_status (GRUB_VIDEO_AREA_DISABLED);
  cost = grub_get_time_ms () - t0;
  frames++;
  frame_ms += cost;
  max_frame_ms = grub_max (max_frame_ms, cost);
}

static void
tick (void)
{
  grub_uint64_t now = grub_get_time_ms ();
  int steps = 0;
  if (!active || now < next_frame)
    return;
  /* Fixed simulation steps; after a long stall, skip ahead rather than run. */
  if (now - last_step > 500)
    last_step = now - 500;
  while (now - last_step >= 21)
    {
      if (koi_count)
        step_school ();
      last_step += 21;
      steps++;
    }
  clock = (fx) (grub_divmod64 ((now - started) << 16, 1000, 0) & 0x7fffffff);
  if (petal_count)
    drift_petals (steps * STEP);
  present ();
  next_frame = grub_get_time_ms () + FRAME_MS;
}

static int
getkey (grub_term_input_t term)
{
  struct input *in;
  int key = GRUB_TERM_NO_KEY;
  for (in = inputs; in; in = in->next)
    if (in->term == term)
      {
        key = in->getkey (term);
        break;
      }
  /* Draw only after the last input was polled, and never ahead of a key. */
  if (key == GRUB_TERM_NO_KEY && in && !in->next)
    tick ();
  return key;
}

static void
finish (void)
{
  active = 0;
  while (inputs)
    {
      struct input *in = inputs;
      inputs = in->next;
      if (in->term->getkey == getkey)
        in->term->getkey = in->getkey;
      grub_free (in);
    }
  if (owns_notifications)
    {
      own_notifications = grub_gfxmenu_timeout_notifications;
      grub_gfxmenu_timeout_notifications = previous_notifications;
      owns_notifications = 0;
    }
}

static void
close_view (void *data __attribute__ ((unused)))
{
  finish ();
}

static void
release_art (void)
{
  int i;
  for (i = 0; i < SPRITES; i++)
    if (layers[i].out)
      {
        grub_video_bitmap_destroy (layers[i].out);
        layers[i].out = 0;
        layers[i].shown = 0;
      }
  for (i = 0; i < MAX_KOI; i++)
    {
      free_art (&school[i].art);
      grub_free (school[i].columns);
      school[i].columns = 0;
    }
  free_art (&jelly_art);
  free_art (&petal_art[0]);
  free_art (&petal_art[1]);
  grub_free (jelly_shift);
  grub_free (jelly_widen);
  jelly_shift = jelly_widen = 0;
  if (view && view->scaled_desktop_image == water)
    view->scaled_desktop_image = 0;
  if (water)
    grub_video_bitmap_destroy (water);
  if (surface)
    grub_video_bitmap_destroy (surface);
  water = surface = 0;
  koi_count = petal_count = have_jelly = 0;
  art_ready = 0;
  grub_free (art_dir);
  art_dir = 0;
}

static grub_err_t
screen_bitmap (struct grub_video_bitmap **out, const char *dir, const char *name, int w, int h)
{
  struct grub_video_bitmap *raw = 0;
  char *path = grub_xasprintf ("%s/live/%s", dir, name);
  grub_err_t err;
  if (!path)
    return grub_errno;
  err = grub_video_bitmap_load (&raw, path);
  grub_free (path);
  if (err)
    return err;
  if ((int) grub_video_bitmap_get_width (raw) == w && (int) grub_video_bitmap_get_height (raw) == h)
    {
      *out = raw;
      return GRUB_ERR_NONE;
    }
  err = grub_video_bitmap_create_scaled (out, w, h, raw, GRUB_VIDEO_BITMAP_SCALE_METHOD_BEST);
  grub_video_bitmap_destroy (raw);
  return err;
}

static void
seed_pond (void)
{
  int i;
  grub_uint32_t seed = (grub_uint32_t) grub_get_time_ms () | 1;
  pond_w = (view->screen.width << 16) / UNIT;
  pond_h = (view->screen.height << 16) / UNIT;
  for (i = 0; i < koi_count; i++)
    {
      struct koi *f = &school[i];
      int k;
      f->length = fdiv ((f->art.width << 16) / UNIT, FX (1.1));
      f->inverse_length = fdiv (ONE, f->length);
      f->frequency = school_profile[i].frequency;
      f->heading = school_profile[i].heading;
      f->phase = school_profile[i].phase;
      f->x = mul (pond_w, school_profile[i].x);
      f->y = mul (pond_h, school_profile[i].y);
      f->vx = mul (mul (ONE / 2, f->length), fcos (f->heading));
      f->vy = mul (mul (ONE / 2, f->length), fsin (f->heading));
      f->rate = FX (0.68);
      f->cadence = ONE;
      f->effort = f->tail_effort = f->steer = f->yaw = f->bend = f->tail_bend = f->caution = 0;
      f->coasting = 1;
      f->time_left = school_profile[i].glide;
      f->coast_age = 0;
      f->intensity = 0;
      f->seed = seed + i * 7919;
      for (k = 0; k < 8; k++)
        random (f);
      for (k = 0; k < MAX_KOI; k++)
        f->side[k] = 0;
      goal (f);
    }
  for (i = 0; i < petal_count; i++)
    {
      struct petal *p = &petals[i];
      static const int start[MAX_PETALS][2] = { { 240, 340 }, { 830, 700 }, { 120, 620 }, { 620, 930 } };
      p->x = (view->screen.width << 16) / 1000 * start[i][0];
      p->y = (view->screen.height << 16) / 1000 * start[i][1];
      p->vx = FX (5.0) + i * FX (1.5);
      p->vy = (i & 1) ? FX (1.8) : FX (-1.2);
      p->angle = i * FX (1.1);
      p->spin = (i & 1) ? FX (0.07) : FX (-0.05);
      p->wander = i * FX (1.7);
      p->art = i & 1;
    }
}

/* Load the pond for `dir` at this screen size. Missing creatures are left
 * out; without the water or surface the pond stays still. */
static grub_err_t
load_pond (const char *dir, int w, int h)
{
  int i;
  grub_err_t err;
  if (art_ready && art_w == w && art_h == h && !grub_strcmp (art_dir, dir))
    return GRUB_ERR_NONE;
  release_art ();
  art_dir = grub_strdup (dir);
  if (!art_dir)
    return grub_errno;
  if ((err = screen_bitmap (&water, dir, "water.png", w, h))
      || (err = screen_bitmap (&surface, dir, "surface.png", w, h)))
    goto fail;
  for (i = 0; i < MAX_KOI; i++)
    {
      struct koi *f = &school[i];
      char name[16];
      int r;
      grub_snprintf (name, sizeof (name), "koi-%d.png", i);
      if (load_art (&f->art, dir, name))
        {
          grub_errno = GRUB_ERR_NONE;
          break;
        }
      f->columns = grub_calloc (f->art.width, sizeof (fx));
      /* Room for the tile turned any way, with its bend. */
      r = 0;
      while ((r + 1) * (r + 1) <= f->art.width * f->art.width + f->art.height * f->art.height)
        r++;
      r += f->art.height / 2 + 6;
      if (!f->columns || make_layer (&layers[i], r, r))
        goto fail_errno;
      koi_count++;
    }
  if (!load_art (&jelly_art, dir, "jelly.png"))
    {
      jelly_shift = grub_calloc (jelly_art.height, sizeof (fx));
      jelly_widen = grub_calloc (jelly_art.height, sizeof (fx));
      if (!jelly_shift || !jelly_widen
          || make_layer (&layers[MAX_KOI], jelly_art.width * 13 / 10 + 8, jelly_art.height * 11 / 10 + 8))
        goto fail_errno;
      have_jelly = 1;
    }
  grub_errno = GRUB_ERR_NONE;
  if (!load_art (&petal_art[0], dir, "petal-0.png") && !load_art (&petal_art[1], dir, "petal-1.png"))
    {
      for (i = 0; i < MAX_PETALS; i++)
        {
          const struct sprite_art *a = &petal_art[i & 1];
          int r = a->width + a->height + 4;
          if (make_layer (&layers[MAX_KOI + 1 + i], r, r))
            goto fail_errno;
        }
      petal_count = MAX_PETALS;
    }
  grub_errno = GRUB_ERR_NONE;
  art_w = w;
  art_h = h;
  art_ready = 1;
  return GRUB_ERR_NONE;
 fail_errno:
  err = grub_errno ? : GRUB_ERR_OUT_OF_MEMORY;
 fail:
  release_art ();
  return err;
}

static char *
theme_directory (const char *theme)
{
  char *dir = grub_strdup (theme), *slash;
  if (!dir)
    return 0;
  slash = grub_strrchr (dir, '/');
  if (slash)
    *slash = 0;
  return dir;
}

static grub_err_t
try_view (int entry, grub_menu_t menu, int nested)
{
  const char *theme = grub_env_get ("theme");
  struct grub_video_mode_info mode;
  struct grub_menu_viewer *viewer;
  grub_term_input_t term;
  struct input **tail = &inputs;
  char *dir;
  finish ();
  if (!theme || !active_theme || grub_strcmp (theme, active_theme))
    return previous_hook ? previous_hook (entry, menu, nested) : GRUB_ERR_BAD_ARGUMENT;
  if (grub_video_get_info (&mode))
    return grub_errno;
  viewer = grub_zalloc (sizeof (*viewer));
  if (!viewer)
    return grub_errno;
  /* A submenu may have replaced the global timeout notifications. Keep each
   * viewer's notifications with its own canvas, as Sidonia's viewer does. */
  previous_notifications = grub_gfxmenu_timeout_notifications;
  grub_gfxmenu_timeout_notifications = own_notifications;
  own_notifications = 0;
  if (view && (grub_strcmp (view->theme_path, theme)
               || view->screen.width != mode.width || view->screen.height != mode.height))
    {
      release_art ();
      if (view->canvas)
        view->canvas->component.ops = canvas_original;
      grub_gfxmenu_view_destroy (view);
      view = 0;
    }
  if (!view)
    {
      view = grub_gfxmenu_view_new (theme, mode.width, mode.height);
      if (view && view->canvas)
        {
          canvas_original = view->canvas->component.ops;
          canvas_ops = *canvas_original;
          canvas_ops.paint = paint_pond;
          view->canvas->component.ops = &canvas_ops;
        }
    }
  if (!view)
    {
      grub_gfxmenu_timeout_notifications = previous_notifications;
      grub_free (viewer);
      return grub_errno;
    }
  owns_notifications = 1;
  view->double_repaint = (mode.mode_type & GRUB_VIDEO_MODE_TYPE_DOUBLE_BUFFERED)
                         && !(mode.mode_type & GRUB_VIDEO_MODE_TYPE_UPDATING_SWAP);
  view->selected = entry;
  view->menu = menu;
  view->nested = nested;
  view->first_timeout = -1;

  dir = theme_directory (theme);
  if (!art_ready && dir && !load_pond (dir, mode.width, mode.height))
    {
      /* Swap in the bare water before the first draw, so GRUB never
       * scales the still picture it would only paint over. */
      if (view->scaled_desktop_image && view->scaled_desktop_image != water)
        grub_video_bitmap_destroy (view->scaled_desktop_image);
      view->scaled_desktop_image = water;
      started = grub_get_time_ms ();
      last_step = started;
      seed_pond ();
      clock = 0;
      render ();
    }
  grub_free (dir);
  grub_errno = GRUB_ERR_NONE;
  grub_env_set ("bsd_live", art_ready ? "live" : "still");

  grub_video_set_viewport (0, 0, mode.width, mode.height);
  if (view->double_repaint)
    {
      grub_video_swap_buffers ();
      grub_video_set_viewport (0, 0, mode.width, mode.height);
    }
  grub_gfxmenu_view_draw (view);

  if (art_ready)
    {
      FOR_ACTIVE_TERM_INPUTS (term)
        {
          struct input *in = grub_malloc (sizeof (*in));
          if (!in)
            {
              grub_errno = GRUB_ERR_NONE;
              break;
            }
          in->term = term;
          in->getkey = term->getkey;
          in->next = 0;
          *tail = in;
          tail = &in->next;
        }
      for (struct input *in = inputs; in; in = in->next)
        in->term->getkey = getkey;
      last_step = grub_get_time_ms ();
      next_frame = last_step;
      active = inputs != 0;
    }
  viewer->data = view;
  viewer->set_chosen_entry = grub_gfxmenu_set_chosen_entry;
  viewer->fini = close_view;
  viewer->print_timeout = grub_gfxmenu_print_timeout;
  viewer->clear_timeout = grub_gfxmenu_clear_timeout;
  grub_menu_register_viewer (viewer);
  return GRUB_ERR_NONE;
}

static grub_err_t
configure (grub_command_t cmd __attribute__ ((unused)), int argc, char **argv)
{
  const char *theme = grub_env_get ("theme");
  char *copy;
  if (argc == 1 && !grub_strcmp (argv[0], "status"))
    {
      grub_printf ("Blue Sea Dragon pond=%s koi=%d jelly=%d petals=%d frames=%u avg_ms=%u max_ms=%u"
                   " render_ms=%u paint_ms=%u swap_ms=%u double=%d\n",
                   grub_env_get ("bsd_live") ? : "inactive", koi_count, have_jelly, petal_count,
                   frames, frames ? frame_ms / frames : 0, max_frame_ms, render_ms, paint_ms, swap_ms,
                   view ? view->double_repaint : -1);
      return GRUB_ERR_NONE;
    }
  if (argc != 1 || grub_strcmp (argv[0], "enable"))
    return grub_error (GRUB_ERR_BAD_ARGUMENT, "usage: bsd_live enable|status");
  if (!theme)
    return grub_error (GRUB_ERR_BAD_ARGUMENT, "set theme first");
  copy = grub_strdup (theme);
  if (!copy)
    return grub_errno;
  grub_free (active_theme);
  active_theme = copy;
  grub_gfxmenu_try_hook = try_view;
  return GRUB_ERR_NONE;
}

GRUB_MOD_INIT (bsd_live)
{
  unsigned a;
  for (a = 1; a < 256; a++)
    recip[a] = (255U << 16) / a;
  previous_hook = grub_gfxmenu_try_hook;
  command = grub_register_command ("bsd_live", configure, "enable|status",
                                   "Bring the Blue Sea Dragon pond to life, or show its timings.");
  grub_dl_ref (mod);
}

GRUB_MOD_FINI (bsd_live)
{
  struct grub_gfxmenu_timeout_notify *saved;
  finish ();
  if (grub_gfxmenu_try_hook == try_view)
    grub_gfxmenu_try_hook = previous_hook;
  release_art ();
  if (view)
    {
      if (view->canvas)
        view->canvas->component.ops = canvas_original;
      saved = grub_gfxmenu_timeout_notifications;
      grub_gfxmenu_timeout_notifications = own_notifications;
      grub_gfxmenu_view_destroy (view);
      grub_gfxmenu_timeout_notifications = saved;
    }
  grub_free (active_theme);
  grub_unregister_command (command);
}
