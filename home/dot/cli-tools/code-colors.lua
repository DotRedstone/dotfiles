-- 与 NixVim 共用经过校验的 DMS 色值和调色函数。只在渲染时运行。
local p = read_dms_palette(arg[1])
local c = semantic_palette(p)
local dir = assert(arg[2])
local function write(name, content)
  local path = dir .. "/" .. name
  local tmp = path .. "." .. vim.fn.getpid()
  local file = assert(io.open(tmp, "w"))
  assert(file:write(content, "\n"))
  assert(file:close())
  assert(os.rename(tmp, path))
end

-- TextMate 主题同时供 Bat、Delta 和 Yazi 的 syntect 使用。
local xml = { [[<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>name</key><string>Warden</string><key>settings</key><array>]] }
local function rule(scope, fg, style)
  local item = "<dict>"
  if scope then item = item .. "<key>scope</key><string>" .. scope .. "</string>" end
  item = item .. "<key>settings</key><dict><key>foreground</key><string>" .. fg .. "</string>"
  if style then item = item .. "<key>fontStyle</key><string>" .. style .. "</string>" end
  if not scope then
    item = item .. "<key>background</key><string>" .. (p.surface2 or c.canvas) .. "</string>"
      .. "<key>gutterForeground</key><string>" .. c.subtle .. "</string>"
      .. "<key>lineHighlight</key><string>" .. (p.primary_container or c.canvas) .. "</string>"
  end
  xml[#xml + 1] = item .. "</dict></dict>"
end
rule(nil, c.text)
rule("comment, punctuation.definition.comment", c.muted, "italic")
rule("keyword, storage, storage.modifier, storage.type.function", c.hint, "bold")
rule("keyword.operator, punctuation.separator, punctuation.section", c.muted)
rule("entity.name.function, support.function, variable.function, meta.function-call.function", c.info)
rule("entity.name.type, support.type, support.class, storage.type, entity.name.class", c.teal)
rule("constant, constant.numeric, variable.other.constant", c.peach)
rule("constant.language, constant.language.boolean, keyword.control.import", c.pink, "bold")
rule("string, string.quoted, markup.inserted", c.ok)
rule("entity.other.attribute-name, variable.other.member, variable.other.property, support.type.property-name, meta.mapping.key string, meta.object-literal.key, constant.character.escape, markup.changed", c.warn)
rule("markup.deleted, invalid", c.error)
rule("markup.heading", c.primary, "bold")
rule("markup.inline.raw, markup.raw", c.teal)
rule("markup.underline.link", c.info)
xml[#xml + 1] = "</array></dict></plist>"
write("Warden.tmTheme", table.concat(xml, "\n"))

local base = p.surface2 or c.canvas
local line = c.light and 0.12 or 0.17
local word = c.light and 0.27 or 0.37
local added, removed = blend(base, c.ok, line), blend(base, c.error, line)
local plus, minus = blend(base, c.ok, word), blend(base, c.error, word)
-- 保留行首符号，修改块可独立于红绿色相识别。
write("delta.gitconfig", table.concat({
  "[delta]", "syntax-theme = Warden", "keep-plus-minus-markers = true",
  "file-decoration-style = none", "hunk-header-decoration-style = none",
  'file-style = "bold ' .. c.primary .. '"',
  'hunk-header-style = "line-number syntax ' .. (p.surface1 or c.canvas) .. '"',
  'line-numbers-zero-style = "' .. c.subtle .. '"',
  'minus-style = "syntax ' .. removed .. '"', 'minus-emph-style = "bold ' .. c.text .. ' ' .. minus .. '"',
  'plus-style = "syntax ' .. added .. '"', 'plus-emph-style = "bold ' .. c.text .. ' ' .. plus .. '"',
}, "\n"))

local function rgb(hex)
  return ("%d,%d,%d"):format(tonumber(hex:sub(2,3),16), tonumber(hex:sub(4,5),16), tonumber(hex:sub(6,7),16))
end
write("ripgreprc", table.concat({
  "--colors=path:fg:" .. rgb(c.info), "--colors=line:fg:" .. rgb(c.muted),
  "--colors=column:fg:" .. rgb(c.muted), "--colors=match:fg:" .. rgb(c.warn), "--colors=match:style:bold",
}, "\n"))
write("fzf", "--color=fg:" .. c.text .. ",border:" .. c.subtle .. ",preview-border:" .. c.subtle
  .. ",hl:" .. c.warn .. ":bold,hl+:" .. c.warn .. ":bold:underline,pointer:" .. c.primary
  .. ",fg+:" .. (p.on_primary_container or c.text) .. ",bg+:" .. (p.primary_container or base)
  .. ",prompt:" .. c.primary .. ",info:" .. c.muted .. ",marker:" .. c.ok)

-- 保留原有 Noctalia 主题，单独输出 OpenCode 可选的语义主题。
write("warden.json", vim.json.encode({ theme = {
  primary = c.primary, secondary = p.secondary or c.teal, accent = p.tertiary or c.pink,
  error = c.error, warning = c.warn, success = c.ok, info = c.info,
  text = c.text, textMuted = c.muted, background = c.canvas, backgroundPanel = p.surface0 or base,
  backgroundElement = base, border = c.subtle, borderActive = c.primary, borderSubtle = p.outline_variant or c.subtle,
  syntaxComment = c.muted, syntaxKeyword = c.hint, syntaxFunction = c.info, syntaxString = c.ok,
  syntaxNumber = c.peach, syntaxVariable = c.text, syntaxType = c.teal, syntaxOperator = c.muted, syntaxPunctuation = c.muted,
  diffAdded = c.ok, diffRemoved = c.error, diffContext = c.text, diffHunkHeader = c.info, diffLineNumber = c.subtle,
  diffAddedBg = added, diffRemovedBg = removed, diffAddedHighlight = plus, diffRemovedHighlight = minus,
  diffContextBg = c.canvas, diffAddedLineNumberBg = added, diffRemovedLineNumberBg = removed,
  markdownText = c.text, markdownHeading = c.primary, markdownLink = c.info, markdownLinkText = c.info,
  markdownCode = c.teal, markdownCodeBlock = c.text, markdownBlockQuote = c.muted, markdownEmph = c.pink,
  markdownStrong = c.primary, markdownHorizontalRule = c.subtle, markdownListItem = c.warn,
  markdownListEnumeration = c.peach, markdownImage = c.info, markdownImageText = c.teal,
} }))
