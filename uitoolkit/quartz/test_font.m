/* -*- c-basic-offset:2; tab-width:2; indent-tabs-mode:nil -*- */

/* Include the renderer to test drawUnistr() without opening a window. */
#include "cocoa.m"

#include <assert.h>
#include <stdio.h>

#define BITMAP_WIDTH 2048
#define BITMAP_HEIGHT 256
#define BITMAP_BYTES (BITMAP_WIDTH * BITMAP_HEIGHT * 4)

static CGContextRef bitmap_context(void) {
  CGColorSpaceRef colors = CGColorSpaceCreateDeviceRGB();
  CGContextRef ctx = CGBitmapContextCreate(NULL, BITMAP_WIDTH, BITMAP_HEIGHT, 8,
                                          BITMAP_WIDTH * 4, colors,
                                          (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
  CGColorSpaceRelease(colors);
  assert(ctx);
  CGContextSetRGBFillColor(ctx, 1, 1, 1, 1);

  return ctx;
}

static u_int char_width(ui_font_t *font, unichar ch) {
  return ui_calculate_char_width(font, ch, ISO10646_UCS4_1, 0, NULL);
}

static void test_font(const char *name, ui_font_present_t present, int size_attr,
                      int proportional) {
  ui_font_t *font = ui_font_new(NULL, (vt_font_t)ISO10646_UCS4_1, size_attr, TYPE_XCORE,
                               present, name, 40, 0, 0, 0);
  assert(font);

  if (present & FONT_VAR_WIDTH) {
    assert(font->is_var_col_width);
    if (proportional) {
      assert(char_width(font, 'i') < char_width(font, 'W'));
    } else {
      assert(char_width(font, 'i') == char_width(font, 'W'));
    }
  } else {
    assert(char_width(font, 'i') == char_width(font, 'W'));
  }

  /* Color changes and cursor redraws split a run at measured positions. */
  unichar text[] = {'W', 'i', ' ', 'l', 'm', 'i', 'W', 'i'};
  CGContextRef run = bitmap_context();
  CGContextRef split = bitmap_context();
  int x = 20;
  u_int i;

  drawUnistr(run, font, text, BL_ARRAY_SIZE(text), x, 60);
  for (i = 0; i < BL_ARRAY_SIZE(text); i++) {
    drawUnistr(split, font, &text[i], 1, x, 60);
    x += char_width(font, text[i]);
  }

  assert(memcmp(CGBitmapContextGetData(run), CGBitmapContextGetData(split), BITMAP_BYTES) == 0);
  CGContextRelease(run);
  CGContextRelease(split);
  ui_font_destroy(font);

  printf("PASS: %s, %s, size attribute %d\n", name,
         present & FONT_VAR_WIDTH ? "variable columns" : "fixed columns", size_attr);
}

static void test_bold(const char *name) {
  ui_font_t *font = ui_font_new(NULL, (vt_font_t)ISO10646_UCS4_1, 0, TYPE_XCORE,
                               FONT_VAR_WIDTH, name, 40, 0, 0, 0);
  assert(font);

  unichar text[] = {'W', 'i', 'm'};
  CGContextRef bold = bitmap_context();
  CGContextRef expected = bitmap_context();

  font->double_draw_gap = 1;
  drawUnistr(bold, font, text, BL_ARRAY_SIZE(text), 20, 60);
  assert(font->double_draw_gap == 1);
  font->double_draw_gap = 0;
  drawUnistr(expected, font, text, BL_ARRAY_SIZE(text), 20, 60);
  drawUnistr(expected, font, text, BL_ARRAY_SIZE(text), 21, 60);

  assert(memcmp(CGBitmapContextGetData(bold), CGBitmapContextGetData(expected), BITMAP_BYTES) == 0);
  CGContextRelease(bold);
  CGContextRelease(expected);
  ui_font_destroy(font);

  printf("PASS: %s, simulated bold\n", name);
}

int main(int argc, char **argv) {
  NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];
  const char *name = argc > 1 ? argv[1] : "Helvetica";
  int size_attr;
  CGFontRef requested = cocoa_create_font(name);

  if (!requested) {
    fprintf(stderr, "Font not found: %s\n", name);
    [pool release];
    return 1;
  }
  cocoa_release_font(requested);

  for (size_attr = 0; size_attr <= DOUBLE_HEIGHT_BOTTOM; size_attr++) {
    test_font(name, 0, size_attr, 1);
    test_font(name, FONT_VAR_WIDTH, size_attr, 1);
    test_font("Menlo", 0, size_attr, 0);
    test_font("Menlo", FONT_VAR_WIDTH, size_attr, 0);
  }
  test_bold(name);
  [pool release];

  return 0;
}
