package matugen

import "github.com/duxlabs-dev/dux-shell/core/internal/dank16"

// 只改动态 2025 标准对比度的浅色层级。强调色和高对比度方案保留上游定义。
func wardenPaper(light map[string]string) {
	mix := func(key, tint string, weight float64) {
		if light[key] == "" || light[tint] == "" {
			return
		}
		a, b := dank16.HexToRGB(light[key]), dank16.HexToRGB(light[tint])
		light[key] = dank16.RGBToHex(dank16.RGB{
			R: a.R + (b.R-a.R)*weight,
			G: a.G + (b.G-a.G)*weight,
			B: a.B + (b.B-a.B)*weight,
		})
	}
	for _, key := range []string{"background", "surface", "surface_bright", "surface_container_lowest", "surface_container_low", "surface_container"} {
		mix(key, "on_surface", 0.07)
	}
	// 较深的面板少压一档，保证主色文字能与底色区分。
	mix("surface_container_high", "on_surface", 0.06)
	for _, key := range []string{"surface_dim", "surface_variant", "surface_container_highest"} {
		mix(key, "on_surface", 0.05)
	}
	light["on_surface_variant"] = dank16.EnsureContrast(light["on_surface_variant"], light["surface_dim"], 4.5, true)
	// 选中态原本接近调暗后的普通面板，需要独立的色差。
	mix("secondary_container", "primary", 0.18)
	light["on_secondary_container"] = dank16.EnsureContrast(light["on_secondary_container"], light["secondary_container"], 4.5, true)
}

// 只校正默认终端方案。编辑器沿用 dank16，ANSI 0 与终端底色保持一致。
func wardenTerminal(opts dank16.VariantOptions) string {
	p := dank16.GenerateVariantPalette(opts)
	for _, c := range []*dank16.VariantColorInfo{&p.Color1, &p.Color2, &p.Color3, &p.Color4, &p.Color5,
		&p.Color6, &p.Color7, &p.Color8, &p.Color9, &p.Color10, &p.Color11, &p.Color12, &p.Color13, &p.Color14, &p.Color15} {
		c.Dark = dank16.NewColorInfo(dank16.EnsureContrast(c.Dark.Hex, p.Color0.Dark.Hex, 4.5, false))
		c.Light = dank16.NewColorInfo(dank16.EnsureContrast(c.Light.Hex, p.Color0.Light.Hex, 4.5, true))
		c.Default = c.Dark
		if opts.IsLightMode {
			c.Default = c.Light
		}
	}
	return dank16.GenerateVariantJSON(p)
}
