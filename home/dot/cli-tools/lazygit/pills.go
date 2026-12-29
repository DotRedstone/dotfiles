package gocui

import (
	"os"

	"github.com/rivo/uniseg"
)

// 坐标相对于面板左边框，end 不包含在内。绘制与鼠标命中必须使用相同的列宽。
type titlePill struct {
	index, start, end int
	label             string
}

func (v *View) titlePills() []titlePill {
	// 未加载完整色板时保留原生标题。高亮边缘包含方向提示，不能覆盖。
	if os.Getenv("NO_COLOR") != "" || !v.SelBgColor.IsValidColor() || !v.SelTextColor.IsValidColor() ||
		!v.InactiveViewSelBgColor.IsValidColor() || v.EdgeHighlight != nil {
		return nil
	}
	tabs, active := v.Tabs, v.TabIndex
	if len(tabs) == 0 {
		tabs, active = []string{v.Title}, 0
	}
	x := 2
	if v.TitlePrefix != "" {
		x += uniseg.StringWidth(v.TitlePrefix) + 1
	}
	limit := v.Width() - 2
	if v.Subtitle != "" {
		limit -= uniseg.StringWidth(v.Subtitle) + 5
	}
	available := limit - x
	if available < 3 || active < 0 || active >= len(tabs) {
		return nil
	}

	// 窄面板先去掉内边距，再只保留当前标签。按字素截断，始终留出右端帽。
	need := len(tabs)*3 - 1
	for _, label := range tabs {
		need += uniseg.StringWidth(label)
	}
	pad := ""
	if need+2*len(tabs) <= available {
		pad = " "
	}
	pills := make([]titlePill, 0, len(tabs))
	for i, label := range tabs {
		if need > available && i != active {
			continue
		}
		if uniseg.StringWidth(label) > available-2 {
			graphemes := uniseg.NewGraphemes(label)
			width, end := 0, 0
			for graphemes.Next() {
				width += graphemes.Width()
				if width > available-3 {
					break
				}
				_, end = graphemes.Positions()
			}
			label = label[:end] + "…"
		}
		label = pad + label + pad
		end := x + uniseg.StringWidth(label) + 2
		pills = append(pills, titlePill{i, x, end, label})
		x = end + 1
	}
	return pills
}

func (v *View) clickedPill(x int) int {
	pills := v.titlePills()
	if pills == nil {
		return v.GetClickedTabIndex(x)
	}
	for _, p := range pills {
		if x >= p.start && x < p.end {
			return p.index
		}
	}
	return -1
}

func (g *Gui) drawPillTitle(v *View, fg, bg Attribute) {
	pills := v.titlePills()
	if pills == nil || v.y0 < 0 || v.y0 >= g.maxY {
		g.drawTitle(v, fg, bg)
		return
	}
	x := v.x0 + 2
	for _, ch := range v.TitlePrefix {
		g.SetRune(x, v.y0, ch, fg, bg)
		x += uniseg.StringWidth(string(ch))
	}
	for _, p := range pills {
		text, fill := v.FgColor, v.InactiveViewSelBgColor
		if p.index == v.TabIndex || len(v.Tabs) == 0 {
			text |= AttrBold
			if g.hasFocus(v) && g.IsFocused() {
				text, fill = v.SelTextColor|AttrBold, v.SelBgColor
			}
		}
		x = v.x0 + p.start
		g.SetRune(x, v.y0, '', fill, bg)
		x++
		graphemes := uniseg.NewGraphemes(p.label)
		for graphemes.Next() {
			if x >= 0 && x < g.maxX {
				tcellSetCell(x, v.y0, graphemes.Str(), text, fill, g.outputMode)
			}
			x += graphemes.Width()
		}
		g.SetRune(x, v.y0, '', fill, bg)
	}
}
