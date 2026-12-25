-- Reads lua_api.md: functions, methods, definition tables, formspec elements and
-- texture modifiers, each with its text and line. The layout changed little since
-- 5.0, so one parser covers all versions.
local M = {}

---@class luanti-tools.DocEntry
---@field name string `core.get_node`, `ObjectRef:get_pos`, `label` ...
---@field kind 'function'|'value'|'method'|'section'|'element'|'modifier'
---@field sig string as written in the docs
---@field text string markdown
---@field line integer
---@field section? string

---@class luanti-tools.DocField
---@field name string
---@field value string default or example from the docs
---@field text string

---@class luanti-tools.ApiDoc
---@field entries luanti-tools.DocEntry[]
---@field by_name table<string, luanti-tools.DocEntry> first entry of each name
---@field all table<string, luanti-tools.DocEntry[]>
---@field tables table<string, luanti-tools.DocField[]> definition tables by section title

local function dedent(lines, indent)
  local out = {}
  for _, line in ipairs(lines) do
    out[#out + 1] = line:sub(1, indent):match '^%s*$' and line:sub(indent + 1) or line
  end
  while #out > 0 and out[#out]:match '^%s*$' do
    out[#out] = nil
  end
  return table.concat(out, '\n')
end

---Fields of the first level of a definition table. In these blocks the comments
---that explain a field come after it.
---@param lines string[] inside of the code block
---@return luanti-tools.DocField[]
function M.parse_table(lines)
  local fields, seen = {}, {}
  local indent, field
  for i, line in ipairs(lines) do
    local lead = #line:match '^%s*'
    if line:match '^%s*[%a_][%w_]*%s*=' and (not indent) then indent = lead end
    local name, value = line:match '^%s*([%a_][%w_]*)%s*=%s*(.*)$'
    local comment = line:match '^%s*%-%-%s?(.*)$'
    if indent and lead == indent and name then
      local code, trailing = value:match '^(.-)%s*%-%-%s*(.*)$'
      code = (code or value):gsub(',%s*$', '')
      if seen[name] then
        field = seen[name]
      else
        field = { name = name, value = code, text = '', lines = {}, at = i }
        seen[name] = field
        fields[#fields + 1] = field
      end
      if trailing and trailing ~= '' then field.lines[#field.lines + 1] = trailing end
      field.open = code:match '[{(]$' ~= nil
    elseif field and indent and lead == indent and line:match '^%s*[})]' then
      field.open = false
    elseif field and comment and not field.open and lead >= (indent or 0) then
      field.lines[#field.lines + 1] = comment
    elseif field and line:match '^%s*$' and #field.lines > 0 then
      field.lines[#field.lines + 1] = ''
    end
  end
  for _, f in ipairs(fields) do
    f.text = vim.trim(table.concat(f.lines, '\n'))
    f.lines, f.at, f.open = nil, nil, nil
  end
  return fields
end

---@param text string
---@return luanti-tools.ApiDoc
function M.parse(text)
  local lines = vim.split(text:gsub('\r\n', '\n'), '\n', { plain = true })
  local doc = { entries = {}, by_name = {}, all = {}, tables = {} }

  local function add(entry)
    doc.entries[#doc.entries + 1] = entry
    -- Names are also mentioned in lists; the entry with the explanation counts.
    local known = doc.by_name[entry.name]
    if not known or (known.kind == 'value' and entry.kind == 'function') or (known.kind == entry.kind and known.text == '' and entry.text ~= '') then
      doc.by_name[entry.name] = entry
    end
    doc.all[entry.name] = doc.all[entry.name] or {}
    table.insert(doc.all[entry.name], entry)
  end

  -- Headings, in both markdown styles, outside of code blocks.
  local heads, fenced = {}, false
  local in_code = {}
  for i, line in ipairs(lines) do
    if line:match '^[%s*]*```%w*%s*$' then
      fenced = not fenced
      in_code[i] = true
    elseif fenced then
      in_code[i] = true
    else
      local hashes, title = line:match '^(#+)%s+(.-)%s*$'
      if hashes then
        heads[#heads + 1] = { line = i, level = #hashes, title = title, body = i + 1 }
      elseif i > 1 and line:match '^===+%s*$' and lines[i - 1]:match '%S' then
        heads[#heads + 1] = { line = i - 1, level = 1, title = vim.trim(lines[i - 1]), body = i + 1 }
      elseif i > 1 and line:match '^%-%-%-+%s*$' and lines[i - 1]:match '%S' and not lines[i - 1]:match '^%s*[|*-]' then
        heads[#heads + 1] = { line = i - 1, level = 2, title = vim.trim(lines[i - 1]), body = i + 1 }
      end
    end
  end

  -- Where each heading's text ends: at the next heading.
  for h, head in ipairs(heads) do
    local last = heads[h + 1] and heads[h + 1].line - 1 or #lines
    head.last = last
    local body = {}
    for i = head.body, last do
      body[#body + 1] = lines[i]
    end
    head.text = dedent(body, 0)

    local element = head.title:match '^`([%l%d_]+)%[.*%]`'
    local modifier = head.title:match '^`%^?%[(%l+)[^%]]*`' or head.title:match '^`%[(%l+)`'
    if element then
      add { name = element, kind = 'element', sig = head.title:match '`(.-)`', text = head.text, line = head.line, section = 'Formspec' }
    elseif modifier then
      add { name = modifier, kind = 'modifier', sig = head.title:match '`(.-)`', text = head.text, line = head.line, section = 'Texture modifiers' }
    else
      add { name = head.title, kind = 'section', sig = head.title, text = head.text, line = head.line }
    end
  end

  -- The class a line belongs to, from a heading such as `InvRef`.
  local class_of, class, class_level, section_of, section = {}, nil, nil, {}, nil
  local h = 1
  for i = 1, #lines do
    if heads[h] and heads[h].line == i then
      local head = heads[h]
      section = head.title
      local name = head.title:match '^`(%u%w+)`$'
      if name then
        class, class_level = name, head.level
      elseif class and head.level <= class_level then
        class = nil
      end
      h = h + 1
    end
    class_of[i], section_of[i] = class, section
  end

  -- Bullets: "* `core.get_node(pos)`: ..." with their indented text below.
  for i, line in ipairs(lines) do
    local code, rest = line:match '^%* `([^`]+)`(.*)$'
    local first = i
    -- A few functions are introduced by a paragraph instead of a bullet.
    if not code then
      code, rest = line:match '^`(core%.[%w_]+%b())`(:.*)$'
    end
    -- A signature may go on in the next lines.
    if not code and line:match '^%* `[^`]+$' then
      local joined = line
      while first < i + 3 and not joined:match '^%* `[^`]+`' and lines[first + 1] do
        first = first + 1
        joined = joined .. ' ' .. vim.trim(lines[first])
      end
      code, rest = joined:match '^%* `([^`]+)`(.*)$'
    end
    if code and not in_code[i] then
      local last = first + 1
      while lines[last] and (lines[last]:match '^%s%s+%S' or (lines[last]:match '^%s*$' and (lines[last + 1] or ''):match '^%s%s+%S')) do
        last = last + 1
      end
      local body = { (rest:gsub('^%s*:%s*', '')) }
      for j = first + 1, last - 1 do
        body[#body + 1] = lines[j]
      end
      local text_body = vim.trim(body[1] .. '\n' .. dedent({ unpack(body, 2) }, 4))
      local prefix, name = code:match '^([%a_][%w_]*)[.:]([%a_][%w_.]*)'
      local bare = code:match '^([%a_][%w_]*)%s*%('
      if prefix == 'minetest' then
        prefix = 'core'
        code = code:gsub('^minetest', 'core')
      end
      if prefix and (prefix == prefix:lower() or prefix == 'Rotation' or prefix == 'Matrix4') then
        local is_function = code:match '^[%w_.:]+%s*%(' ~= nil
        name = name:gsub('%.$', '')
        add {
          name = prefix .. '.' .. name,
          kind = is_function and 'function' or 'value',
          sig = code,
          text = text_body,
          line = i,
          section = section_of[i],
        }
      elseif bare and class_of[i] and bare ~= class_of[i] then
        add { name = class_of[i] .. ':' .. bare, kind = 'method', sig = code, text = text_body, line = i, section = class_of[i] }
      elseif bare then
        add { name = bare, kind = 'function', sig = code, text = text_body, line = i, section = section_of[i] }
      end
    end
  end

  -- Definition tables: the first code block below their heading.
  for _, head in ipairs(heads) do
    local title = head.title:gsub('`', '')
    if title:match '[Dd]efinition' or title == 'Object properties' or title == 'Detached inventory callbacks' then
      local fields
      for i = head.body, head.last do
        if lines[i]:match '^%s*```' then
          local block = {}
          local j = i + 1
          while lines[j] and not lines[j]:match '^%s*```' do
            block[#block + 1] = lines[j]
            j = j + 1
          end
          fields = M.parse_table(block)
          break
        end
      end
      -- Before 5.5 the blocks were indented instead of fenced.
      if not fields then
        local block = {}
        for i = head.body, head.last do
          if lines[i]:match '^    ' then block[#block + 1] = lines[i] end
        end
        fields = M.parse_table(block)
      end
      if #fields > 0 then doc.tables[title] = fields end
    end
  end

  -- `core.features = { ... }` lists what each flag means.
  local features = doc.by_name['core.features']
  if features then
    local block, inside = {}, false
    for line in (features.text .. '\n'):gmatch '(.-)\n' do
      if line:match '^%s*}' then inside = false end
      if inside then block[#block + 1] = line end
      if line:match '{%s*$' then inside = true end
    end
    -- Here the comments come before the flag they explain.
    local fields, pending = {}, {}
    for _, line in ipairs(block) do
      local comment = line:match '^%s*%-%-%s?(.*)$'
      local name = line:match '^%s*([%w_]+)%s*='
      if comment then
        pending[#pending + 1] = comment
      elseif name then
        fields[#fields + 1] = { name = name, value = 'true', text = table.concat(pending, '\n') }
        pending = {}
      end
    end
    doc.tables['core.features'] = fields
  end
  return doc
end

---Whether a function is deprecated as a whole, not just one way to call it.
---@param entry luanti-tools.DocEntry
function M.is_deprecated(entry)
  local text = entry.text:sub(1, 160):lower():gsub('%*%*', '')
  return text:match '^[%s*]*deprecated' ~= nil
    or entry.text:lower():gsub('%*%*', ''):match '\n%* deprecated:? use `[%w_]+` instead' ~= nil
    or text:match '[%-.] deprecated' ~= nil
    or text:match 'function is deprecated' ~= nil
end

---Names of the parameters in a signature: `f(pos[, up], ...)` gives
---`{ {name = 'pos'}, {name = 'up', optional = true}, {name = '...'} }`.
---@param sig string
---@return {name: string, optional?: boolean}[]
function M.params(sig)
  local inner = sig:match '%((.*)%)' or ''
  local out, depth, optional, current = {}, 0, 0, ''
  local function finish()
    local name = vim.trim(current)
    current = ''
    if name == '' then return end
    local id = name:match '^([%a_][%w_]*)'
    if name:match '^function' then id = 'func' end
    if name:match '^%.%.%.' then id = '...' end
    out[#out + 1] = { name = id or 'arg' .. #out + 1, optional = optional > 0 or name:match '=' ~= nil or nil, raw = name }
  end
  for char in inner:gmatch '.' do
    if char == '(' or char == '{' then
      depth = depth + 1
    elseif char == ')' or char == '}' then
      depth = depth - 1
    end
    if depth == 0 and char == '[' then
      finish()
      optional = optional + 1
    elseif depth == 0 and char == ']' then
      finish()
      optional = math.max(0, optional - 1)
    elseif depth == 0 and char == ',' then
      finish()
    else
      current = current .. char
    end
  end
  finish()
  return out
end

return M
