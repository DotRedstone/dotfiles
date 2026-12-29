-- 由 Nix 嵌入完整编辑器和 nview。只解析 DMS 模板色值，不执行缓存里的 Lua。
local function read_dms_palette(path)
  local palette_path = path or vim.fn.expand("~/.cache/nvim_colors.lua")
  local palette = {}
  if vim.fn.filereadable(palette_path) == 1 then
    for _, line in ipairs(vim.fn.readfile(palette_path, "", 80)) do
      local key, hex = line:match('^%s*([%w_]+)%s*=%s*"(#%x%x%x%x%x%x)"')
      if key then palette[key] = hex end
    end
  end
  if palette.base and palette.text and palette.primary then return palette end
  return {}
end

-- DMS 会更新这份调色板，背景色与高亮必须来自同一次渲染。
local function background_for(base)
  if not base then
    return "dark"
  end
  local r = tonumber(base:sub(2, 3), 16)
  local g = tonumber(base:sub(4, 5), 16)
  local b = tonumber(base:sub(6, 7), 16)
  return (r * 299 + g * 587 + b * 114) > 128000 and "light" or "dark"
end

local function blend(base, color, amount)
  local function channel(i)
    local a = tonumber(base:sub(i, i + 1), 16)
    local b = tonumber(color:sub(i, i + 1), 16)
    return math.floor(a + (b - a) * amount + 0.5)
  end
  return string.format("#%02x%02x%02x", channel(2), channel(4), channel(6))
end

-- 壁纸只轻微影响功能色，避免单色壁纸把不同含义映射到同一色相。
local function semantic_palette(p)
  local canvas = p.crust or p.base or "#11111b"
  local light = background_for(canvas) == "light"
  local text = p.text or "#cdd6f4"
  local primary = p.primary or "#cba6f7"
  local function tone(dark, day, tint)
    return blend(light and day or dark, tint or primary, 0.08)
  end
  return {
    light = light, canvas = canvas, text = text, primary = primary,
    muted = p.subtext0 or blend(canvas, text, 0.73),
    subtle = blend(canvas, text, light and 0.75 or 0.56),
    -- 浅色容器比白纸更暗，减少底色混入量以保留文字对比度。
    emphasis = light and 0.07 or 0.16,
    ok = tone("#6bdbac", "#006343"),
    error = tone("#ff8396", "#aa173d", p.error),
    warn = tone("#ffca70", "#854b00"),
    info = tone("#80c7ff", "#005ca5"),
    hint = tone("#c7a3ff", "#7034ac"),
    teal = tone("#6ed7df", "#00616c"),
    peach = tone("#ffa67d", "#9c3800"),
    pink = tone("#f399d6", "#952567"),
  }
end

-- 经典语法、Tree-sitter 和 LSP 指向同一组，避免语言服务接入后改变同一符号的含义。
local function editor_highlights(c)
  local groups = {
    LineNr = { fg = c.subtle },
    Comment = { fg = c.muted, italic = true },
    Identifier = { fg = c.text },
    Keyword = { fg = c.hint, bold = true },
    Statement = { fg = c.hint },
    PreProc = { fg = c.pink },
    Operator = { fg = c.muted },
    Delimiter = { fg = c.muted },
    Function = { fg = c.info },
    Type = { fg = c.teal },
    String = { fg = c.ok },
    Special = { fg = c.warn },
    Constant = { fg = c.peach },
    Boolean = { fg = c.pink, bold = true },
    Md3eField = { fg = c.warn },
    ["@markup.heading"] = { fg = c.primary, bold = true },
    ["@markup.link.url"] = { fg = c.info, underline = true },
    ["@markup.raw"] = { fg = c.teal },
    WarningMsg = { fg = c.warn },
    ErrorMsg = { fg = c.error, bold = true },
    Search = { fg = c.warn, bg = blend(c.canvas, c.warn, c.emphasis), bold = true },
    CurSearch = { fg = c.canvas, bg = c.warn, bold = true },
    IncSearch = { link = "CurSearch" },
  }
  local function link(target, names)
    for name in names:gmatch("%S+") do groups[name] = { link = target } end
  end
  link("Keyword", "Conditional Repeat Exception @keyword @keyword.function @keyword.return @keyword.conditional @keyword.repeat @keyword.exception")
  link("PreProc", "Include @keyword.import @attribute @function.macro @lsp.type.macro @lsp.type.decorator")
  link("Function", "@function @function.builtin @function.call @function.method @function.method.call @constructor @lsp.type.method @lsp.type.function")
  link("Type", "@type @type.builtin @module @lsp.type.type @lsp.type.class @lsp.type.struct @lsp.type.enum @lsp.type.interface @lsp.type.namespace")
  link("Md3eField", "@property @variable.member @lsp.type.property @lsp.type.field @tag.attribute")
  link("Identifier", "@variable @variable.parameter @lsp.type.parameter @lsp.type.variable")
  link("String", "Character @string @character")
  link("Constant", "Number Float @number @number.float @constant @constant.builtin @lsp.type.enumMember @lsp.type.number")
  link("Boolean", "@boolean")
  link("Special", "@string.escape @string.special")
  link("Operator", "@operator @keyword.operator")
  link("Delimiter", "@punctuation.bracket @punctuation.delimiter")
  link("Comment", "@comment @comment.documentation")
  for level = 1, 6 do
    link("@markup.heading", "@markup.heading." .. level .. " markdownH" .. level)
  end
  return groups
end
