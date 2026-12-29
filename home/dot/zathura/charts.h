/* 在页面坐标中识别图表。缓存由 MuPDF 页面持有，读写均在文档锁内。 */
#include <math.h>
#include "utils.h"

enum { MAX_GROUPS = 64, MAX_CHARTS = 16 };

typedef struct {
  fz_rect box;
  unsigned paths, fills, rules;
  bool curve, axes, series;
} chart_group;

typedef struct {
  fz_device super;
  fz_rect page;
  chart_group groups[MAX_GROUPS];
  unsigned count;
  bool overflow;
} chart_device;

/* 单条折线必须有足够的线段和标注。只有一个拐角的坐标轴不构成数据系列。 */
typedef struct {
  unsigned segments;
  bool closed;
} series_info;

static void series_move(fz_context* ctx, void* arg, float x, float y) {}
static void series_line(fz_context* ctx, void* arg, float x, float y) {
  ((series_info*)arg)->segments++;
}
static void series_curve(fz_context* ctx, void* arg, float x1, float y1, float x2, float y2, float x3, float y3) {
  ((series_info*)arg)->segments += 3;
}
static void series_close(fz_context* ctx, void* arg) {
  ((series_info*)arg)->closed = true;
}

static bool nearby(fz_rect a, fz_rect b, float gap) {
  return a.x0 <= b.x1 + gap && b.x0 <= a.x1 + gap && a.y0 <= b.y1 + gap && b.y0 <= a.y1 + gap;
}

static void join_group(chart_group* dst, const chart_group* src) {
  dst->box = fz_union_rect(dst->box, src->box);
  dst->paths += src->paths;
  dst->fills += src->fills;
  dst->rules += src->rules;
  dst->curve |= src->curve;
  dst->axes |= src->axes;
}

static void collect_path(fz_context* ctx, fz_device* dev, const fz_path* path,
                         const fz_stroke_state* stroke, fz_matrix ctm, float alpha) {
  chart_device* scan = (chart_device*)dev;
  if (scan->overflow || alpha <= 0) return;

  fz_rect box;
  const bool rect = fz_path_is_rect_with_bounds(ctx, path, ctm, &box);
  if (!rect) box = fz_bound_path(ctx, path, NULL, ctm);
  const float w = box.x1 - box.x0, h = box.y1 - box.y0;
  if (!(w >= 0 && h >= 0) || w * h > 0.75f * fz_rect_area(scan->page)) return;
  /* 按线宽留边，避免尖角的最大斜接长度把邻近正文包进来。 */
  const float pad = stroke ? fminf(6, 0.5f * stroke->linewidth * fz_matrix_expansion(ctm)) : 0;
  box = fz_expand_rect(box, fmaxf(pad, 0.25f));
  box = fz_intersect_rect(box, fz_device_current_scissor(ctx, dev));
  box = fz_intersect_rect(box, scan->page);
  if (fz_is_empty_rect(box)) return;

  const bool rule = (w < 1.5f && h > 20) || (h < 1.5f && w > 20);
  chart_group item = {.box = box, .paths = 1, .fills = !stroke && !rule, .rules = rule,
                      .curve = !rect && w > 4 && h > 4, .axes = stroke && w > 36 && h > 28};
  /* 连续点通常属于同一组。先并入最近使用的组，最后再合并被连通的组。 */
  for (unsigned i = scan->count; i > 0; --i) {
    chart_group* g = &scan->groups[i - 1];
    if (!nearby(g->box, box, 22)) continue;
    join_group(g, &item);
    chart_group merged = *g;
    *g = scan->groups[scan->count - 1];
    scan->groups[scan->count - 1] = merged;
    return;
  }
  if (scan->count == MAX_GROUPS) {
    scan->overflow = true;
    return;
  }
  if (stroke && !rect && w >= 60 && h >= 36) {
    static const fz_path_walker walker = {.moveto = series_move, .lineto = series_line,
                                          .curveto = series_curve, .closepath = series_close};
    series_info info = {0};
    fz_walk_path(ctx, path, &walker, &info);
    item.series = !info.closed && info.segments >= 3;
  }
  scan->groups[scan->count++] = item;
}

static void chart_fill(fz_context* ctx, fz_device* dev, const fz_path* path, int GIRARA_UNUSED(even_odd),
                       fz_matrix ctm, fz_colorspace* GIRARA_UNUSED(cs),
                         const float* GIRARA_UNUSED(color), float alpha, fz_color_params GIRARA_UNUSED(params)) {
  collect_path(ctx, dev, path, NULL, ctm, alpha);
}

static void chart_stroke(fz_context* ctx, fz_device* dev, const fz_path* path, const fz_stroke_state* stroke,
                         fz_matrix ctm, fz_colorspace* GIRARA_UNUSED(cs),
                         const float* GIRARA_UNUSED(color), float alpha, fz_color_params GIRARA_UNUSED(params)) {
  collect_path(ctx, dev, path, stroke, ctm, alpha);
}

static bool chart_bounds(chart_group g, fz_stext_page* text, fz_rect* result) {
  const float w = g.box.x1 - g.box.x0, h = g.box.y1 - g.box.y0;
  if (w < 60 || h < 36 || (g.paths < 2 && !g.series)) return false;
  /* 单纯的表格线、分数线、背景色块不能作为图表依据。 */
  if (!g.curve && !g.axes && (g.fills < 3 || g.rules >= 5)) return false;
  if (w * h > 0.75f * fz_rect_area(text->mediabox)) return false;

  /* 无坐标轴的柱图可能在最高的柱子上方留白。仅向外寻找短刻度和图例。 */
  const bool bars = !g.axes && !g.curve && g.fills >= 3 && g.fills == g.paths && g.fills < 128;

  fz_rect box = g.box;
  unsigned labels = 0;
  for (fz_stext_block* b = text->first_block; b; b = b->next) {
    if (b->type != FZ_STEXT_BLOCK_TEXT) continue;
    for (fz_stext_line* l = b->u.t.first_line; l; l = l->next) {
      fz_rect t = l->bbox;
      const float width = t.x1 - t.x0, height = t.y1 - t.y0;
      /* 长图例只允许落在绘制框内部，避免把图外正文纳入保护区。 */
      if ((width > 110 || height > 110) && !fz_contains_rect(g.box, t)) continue;
      if (!nearby(g.box, t, 24)) {
        if (!bars || width > 60 || height > 18 || !nearby(g.box, t, fminf(80, w * 0.75f))) continue;
        if (t.x1 < g.box.x0 && width > 25) continue;
        if (t.y0 > g.box.y1 + 24) continue;
      }
      box = fz_union_rect(box, t);
      ++labels;
    }
  }
  if (g.paths == 1 && labels < 3) return false;
  if (!labels && g.fills < 8 && !g.axes) return false;

  /* 标签只从原图向外扩展一次。遇到跨边界的正文时放弃这一块。 */
  for (fz_stext_block* b = text->first_block; b; b = b->next) {
    if (b->type != FZ_STEXT_BLOCK_TEXT) continue;
    for (fz_stext_line* l = b->u.t.first_line; l; l = l->next) {
      if (!nearby(box, l->bbox, 2)) continue;
      if (!fz_contains_rect(box, l->bbox)) return false;
      if ((l->bbox.x1 - l->bbox.x0 > 110 || l->bbox.y1 - l->bbox.y0 > 110) &&
          !fz_contains_rect(g.box, l->bbox)) return false;
    }
  }
  *result = fz_expand_rect(box, 1.5f);
  return true;
}

static void find_charts(mupdf_document_t* doc, mupdf_page_t* page, fz_display_list* list,
                        double sx, double sy) {
  fz_context* ctx = page->ctx;
  chart_device* scan = NULL;
  fz_var(scan);
  page->charts_scanned = true;
  fz_try(ctx) {
    scan = fz_new_derived_device(ctx, chart_device);
    scan->super.fill_path = chart_fill;
    scan->super.stroke_path = chart_stroke;
    scan->page = page->bbox;
    fz_run_display_list(ctx, list, &scan->super, fz_scale(1 / sx, 1 / sy), page->bbox, NULL);
    fz_close_device(ctx, &scan->super);
    if (!scan->overflow && scan->count) {
      if (!page->extracted_text) mupdf_page_extract_text(doc, page);
      fz_rect boxes[MAX_CHARTS];
      unsigned n = 0;
      for (unsigned i = 0; i < scan->count && n < MAX_CHARTS; ++i) {
        chart_group* g = &scan->groups[i];
        for (unsigned j = i + 1; j < scan->count;) {
          if (!nearby(g->box, scan->groups[j].box, 22)) {
            ++j;
            continue;
          }
          join_group(g, &scan->groups[j]);
          scan->groups[j] = scan->groups[--scan->count];
          j = i + 1;
        }
        if (chart_bounds(*g, page->text, &boxes[n])) ++n;
      }
      if (n) {
        page->charts = g_memdup2(boxes, n * sizeof(*boxes));
        page->chart_count = n;
      }
    }
  }
  fz_always(ctx) { fz_drop_device(ctx, (fz_device*)scan); }
  fz_catch(ctx) { fz_report_error(ctx); }
}

static void protect_charts(mupdf_document_t* doc, mupdf_page_t* page, fz_display_list* list,
                           double sx, double sy, cairo_region_t* region) {
  if (!region || !(sx > 0 && sy > 0)) return;
  if (!page->charts_scanned) find_charts(doc, page, list, sx, sy);
  for (unsigned i = 0; i < page->chart_count; ++i) {
    fz_irect r = fz_irect_from_rect(fz_transform_rect(page->charts[i], fz_scale(sx, sy)));
    cairo_rectangle_int_t rect = {r.x0, r.y0, r.x1 - r.x0, r.y1 - r.y0};
    cairo_region_union_rectangle(region, &rect);
  }
}
