-- 每个标签独立封口。按显示列分配空间，中文目录名和鼠标命中共用同一组边界。
local original = Tabs.redraw
local click = Tabs.click
-- Yazi 处理鼠标事件时会重新创建组件实例。
local pills

function Tabs:redraw()
  pills = nil
  local count = #cx.tabs
  if count < 2 then return original(self) end

  local width = math.floor((self._area.w + 1) / count) - 3
  if width < 2 then return original(self) end

  local style, spans, bounds = self:style(), {}, {}
  local x = self._area.x
  for i = 1, count do
    local colors = i == cx.tabs.idx and style.active or style.inactive
    local label = tostring(i)
    if width >= 5 then
      label = " " .. ui.truncate(label .. " " .. ui.printable(cx.tabs[i].name), { max = width - 2 }) .. " "
    end
    local pill = ui.Line {
      ui.Span(""):fg(colors:bg()):bg(App.bg()),
      ui.Span(label):style(colors),
      ui.Span(""):fg(colors:bg()):bg(App.bg()),
    }
    bounds[i] = { x, x + pill:width() }
    x = bounds[i][2] + 1
    spans[#spans + 1] = pill
    if i < count then spans[#spans + 1] = ui.Span(" ") end
  end
  pills = bounds
  return ui.Line(spans):area(self._area)
end

function Tabs:click(event, up)
  if not pills then return click(self, event, up) end
  if up or event.is_middle then return end
  for i, range in ipairs(pills) do
    if event.x >= range[1] and event.x < range[2] then
      ya.emit("tab_switch", { i - 1 })
      return
    end
  end
end
