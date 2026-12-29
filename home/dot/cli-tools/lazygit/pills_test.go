package gocui

import (
	"testing"

	"github.com/stretchr/testify/assert"
)

func TestTitlePills(t *testing.T) {
	g := newTestGui(t)
	v := setFramedView(t, g, "tabs", 0, 38)
	v.TitlePrefix = "[2]"
	v.Tabs = []string{"Files", "分支", "e\u0301"}
	v.TabIndex = 1
	assert.Nil(t, v.titlePills())
	v.SelBgColor, v.SelTextColor, v.InactiveViewSelBgColor = ColorBlue, ColorWhite, ColorBlack
	t.Setenv("NO_COLOR", "1")
	assert.Nil(t, v.titlePills())
	t.Setenv("NO_COLOR", "")
	assert.NoError(t, g.flush())
	assert.Equal(t, " Files ", screenRow(0, 6, 14))
	assert.Equal(t, -1, v.clickedPill(15))
	assert.Equal(t, 1, v.clickedPill(16))
	assert.Equal(t, 1, v.clickedPill(23))
	assert.Equal(t, 2, v.clickedPill(25))
	assert.Equal(t, -1, v.clickedPill(30))

	v.x1 = 12
	assert.Equal(t, []titlePill{{1, 6, 11, "分…"}}, v.titlePills())
	assert.Equal(t, 1, v.clickedPill(7))
	assert.Equal(t, -1, v.clickedPill(12))
	v.x1 = 10
	assert.Equal(t, []titlePill{{1, 6, 9, "…"}}, v.titlePills())
	v.EdgeHighlight = &EdgeHighlight{Edge: EdgeTop}
	assert.Nil(t, v.titlePills())
}
