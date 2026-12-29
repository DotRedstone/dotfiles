#include "render.c"
#include <assert.h>
#include <float.h>
#include <stdio.h>
#include <time.h>
typedef struct {
  float red, green, blue, alpha;
} GdkRGBA;
typedef struct {
  struct {
    GdkRGBA light, dark;
    bool hue, adjust_lightness;
  } recolor;
} ZathuraRendererPrivate;
#include "rows.h"
static double now(void) { return g_get_monotonic_time() / 1000.; }
int main(int argc, char **argv) {
  fz_context *ctx = fz_new_context(NULL, NULL, FZ_STORE_DEFAULT);
  fz_register_document_handlers(ctx);
  mupdf_document_t doc = {.ctx = ctx};
  g_mutex_init(&doc.mutex);
  for (int i = 1; i < argc; i++) {
    doc.document = fz_open_document(ctx, argv[i]);
    mupdf_page_t page = {.ctx = ctx, .page = fz_load_page(ctx, doc.document, 0)};
    page.bbox = fz_bound_page(ctx, page.page);
    page.text = fz_new_stext_page(ctx, page.bbox);
    double ms = 0, repeat = 0;
    // 重建显示列表，以便单独测量首次识别和重复缩放的开销。
    fz_display_list *list = fz_new_display_list_from_page(ctx, page.page);
    mupdf_page_extract_text(&doc, &page);
    double mark = now();
    find_charts(&doc, &page, list, 1, 1);
    ms = now() - mark;
    unsigned count = page.chart_count;
    assert(count == (unsigned)atoi(argv[i]));
    printf("%s %d", argv[i], count);
    for (int j = 0; j < count; j++) {
      fz_rect r = page.charts[j];
      printf(" %.1f %.1f %.1f %.1f", r.x0, r.y0, r.x1, r.y1);
    }

    mark = now();
    for (int iter = 0; iter < 1000; iter++) {
      cairo_region_t *region = cairo_region_create();
      protect_charts(&doc, &page, NULL, 2, 2, region);
      cairo_region_destroy(region);
    }
    repeat = now() - mark;
    printf(" %.3fms %.3fus\n", ms, repeat);
    fflush(stdout);
    fz_drop_display_list(ctx, list);
    // 从非整数缩放首次渲染，后续使用同一页面缓存。
    g_free(page.charts);
    page.charts = NULL;
    page.chart_count = 0;
    page.charts_scanned = false;
    fz_rect *cache = NULL;
    for (int k = 0; k < 3; k++) {
      double scale = (double[]){1.5, 1, 2}[k];
      int w = 612 * scale, h = 792 * scale;
      cairo_region_t *region = cairo_region_create();
      cairo_surface_t *surf = cairo_image_surface_create(CAIRO_FORMAT_ARGB32, w, h);
      unsigned char *raw = cairo_image_surface_get_data(surf);
      if (k == 0) {
        assert(pdf_page_render_to_buffer(&doc, &page, raw, w * 4, 4, w, h, scale, scale, NULL) ==
               ZATHURA_ERROR_OK);
        assert(!page.charts_scanned);
      }
      assert(pdf_page_render_to_buffer(&doc, &page, raw, w * 4, 4, w, h, scale, scale, region) ==
             ZATHURA_ERROR_OK);
      if (k == 0) cache = page.charts;
      assert(page.charts_scanned && page.charts == cache && page.chart_count == count);
      if (strstr(argv[i], "-rotated.pdf")) {
        assert(cairo_region_contains_point(region, 120 * scale, 350 * scale));
        assert(cairo_region_contains_point(region, 200 * scale, 450 * scale));
      } else if (count == 1) {
        assert(cairo_region_contains_point(region, 60 * scale, 295 * scale));
        assert(cairo_region_contains_point(region, 275 * scale, 308 * scale));
        assert(cairo_region_contains_point(region, 201 * scale, 485 * scale));
      }
      assert(!cairo_region_contains_point(region, 75 * scale, 90 * scale));
      // 加入重叠、相邻和靠右边的保护框，检查扫描线不会跳过间隙。
      cairo_region_union_rectangle(region, &(cairo_rectangle_int_t){w - 60, 80, 60, 22});
      cairo_region_union_rectangle(region, &(cairo_rectangle_int_t){w - 120, 84, 86, 43});
      cairo_region_union_rectangle(region, &(cairo_rectangle_int_t){w - 155, 103, 9, 23});
      size_t len = w * h * 4;
      unsigned char *base = g_memdup2(raw, len);
      GdkRGBA ink = {.92, .89, .94, 1}, paper = {.06, .05, .07, 1};
      ZathuraRendererPrivate palettes[] = {
          {.recolor = {.dark = ink, .light = paper, .hue = true}},
          {.recolor = {.dark = paper, .light = ink, .hue = true}},
          {.recolor = {.dark = {1, 1, 1, 1}, .light = {0, 0, 0, 1}, .hue = true}},
      };
      for (size_t i = 0; i < G_N_ELEMENTS(palettes); i++) {
        ZathuraRendererPrivate priv = palettes[i];
        bool fast = i == 2;
        memcpy(raw, base, len);
        (fast ? recolor_fast : recolor_slow)(&priv, w, h, surf, NULL);
        unsigned char *expected = g_memdup2(raw, len);
        memcpy(raw, base, len);
        (fast ? recolor_fast : recolor_slow)(&priv, w, h, surf, region);
        for (int j = 0; j < cairo_region_num_rectangles(region); j++) {
          cairo_rectangle_int_t r;
          cairo_region_get_rectangle(region, j, &r);
          assert(r.x >= 0 && r.y >= 0 && r.x + r.width <= w && r.y + r.height <= h);
          for (int y = r.y; y < r.y + r.height; y++) {
            int pos = 4 * (y * w + r.x);
            memcpy(expected + pos, base + pos, r.width * 4);
          }
        }
        assert(memcmp(expected, raw, len) == 0 && memcmp(raw, base, 4) != 0);
        for (size_t p = 3; p < len; p += 4) {
          assert(raw[p] == 255);
        }
        g_free(expected);
      }
      g_free(base);
      cairo_surface_destroy(surf);
      cairo_region_destroy(region);
    }
    g_free(page.charts);
    fz_drop_stext_page(ctx, page.text);
    fz_drop_page(ctx, page.page);
    fz_drop_document(ctx, doc.document);
  }
  fz_drop_context(ctx);
}
