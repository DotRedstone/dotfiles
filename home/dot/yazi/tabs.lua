-- 每个标签独立封口。按显示列分配空间，中文目录名和鼠标命中共用同一组边界。
local original = Tabs.redraw
local click = Tabs.click
-- Yazi 处理鼠标事件时会重新创建组件实例。
local pills
local root, host = os.getenv("WARDEN_REMOTE_ROOT"), os.getenv("WARDEN_REMOTE_HOST")

-- 标签可以切换目录和重排，按当前路径判断，不能把第二个标签永久视作远程。
local function remote(tab)
  if not root or not host then return false end
  local path = tostring(tab.current.cwd)
  return path == root or path:sub(1, #root + 1) == root .. "/"
end

if root and host then
  local height = Tabs.height
  function Tabs.height() return remote(cx.active) and 1 or height() end

  -- 隐藏本地临时目录，但保留远程起点和过滤器等状态。
  local cwd = Header.cwd
  local start = os.getenv("WARDEN_REMOTE_PATH")
  function Header:cwd()
    if not remote(self._tab) then return cwd(self) end
    local dir = start and start ~= "" and start or "~"
    local path = dir:gsub("/$", "") .. tostring(self._current.cwd):sub(#root + 1)
    local label = "SSH " .. host .. ":" .. ui.printable(path == "" and "/" or path) .. self:flags()
    local width = self._area.w - self._right_width
    if width <= 0 then return "" end
    return ui.Span(ui.truncate(label, { max = width, rtl = true })):style(th.mgr.cwd)
  end
end

function Tabs:redraw()
  pills = nil
  local count = #cx.tabs
  if count < 2 and not remote(cx.active) then return original(self) end

  local width = math.floor((self._area.w + 1) / count) - 3
  if width < 2 then return original(self) end

  local style, spans, bounds = self:style(), {}, {}
  local x = self._area.x
  for i = 1, count do
    local tab = cx.tabs[i]
    local colors = i == cx.tabs.idx and style.active or style.inactive
    local name = ui.printable(tab.name)
    if remote(tab) then
      if i == cx.tabs.idx then colors = ui.Style():patch(th.mode.select_main) end
      name = "SSH " .. host
      if tostring(tab.current.cwd) ~= root then name = name .. "/" .. ui.printable(tab.name) end
    end
    local label = tostring(i)
    if width >= 5 then
      label = " " .. ui.truncate(label .. " " .. name, { max = width - 2 }) .. " "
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
