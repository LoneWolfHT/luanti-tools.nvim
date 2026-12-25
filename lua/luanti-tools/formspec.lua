-- Highlights formspecs inside of Lua strings.
local config = require 'luanti-tools.config'
local projects = require 'luanti-tools.project'

local M = {}
M.ns = vim.api.nvim_create_namespace 'luanti-tools-formspec'

M.elements = {}
for name in ([[
allow_close anchor animated_image background background9 bgcolor box button button_exit button_url button_url_exit
checkbox container container_end dropdown field field_close_on_enter field_enter_after_edit formspec_version hypertext
hypertip image image_button image_button_exit item_image item_image_button label list listcolors listimages listring
model no_prepend padding position pwdfield real_coordinates scroll_container scroll_container_end scrollbar
scrollbaroptions set_focus size style style_type tabheader table tablecolumns tableoptions textarea textlist tooltip
vertlabel]]):gmatch '%S+' do
  M.elements[name] = true
end

local groups = {
  element = 'LuantiFormspecElement',
  unknown = 'LuantiFormspecUnknown',
  bracket = 'LuantiFormspecBracket',
  delimiter = 'LuantiFormspecDelimiter',
  number = 'LuantiFormspecNumber',
  property = 'LuantiFormspecProperty',
  text = 'LuantiFormspecText',
}

function M.define_highlights()
  local links = {
    element = 'Function',
    unknown = 'DiagnosticUnderlineWarn',
    bracket = 'Delimiter',
    delimiter = 'Operator',
    number = 'Number',
    property = 'Identifier',
    text = 'String',
  }
  for kind, link in pairs(links) do
    vim.api.nvim_set_hl(0, groups[kind], { link = link, default = true })
  end
end

---Whether text has at least one known element in it.
function M.is_formspec(text)
  for name in text:gmatch '%f[%w_]([%l][%l%d_]*)%[' do
    if M.elements[name] then return true end
  end
  return false
end

---Split a piece of a formspec. `inside` tells whether it starts within an element's
---arguments, as pieces that are joined with `..` often do.
---@param text string
---@param inside boolean
---@return {[1]: string, [2]: integer, [3]: integer}[] tokens kind, start (0-based) and end (exclusive)
---@return boolean inside
function M.lex(text, inside)
  local out, at = {}, 1
  local function push(kind, from, to)
    if to >= from then out[#out + 1] = { kind, from - 1, to } end
  end
  while at <= #text do
    if not inside then
      local from, to, name = text:find('([%l][%l%d_]*)%[', at)
      if not from then break end
      push(M.elements[name] and 'element' or 'unknown', from, to - 1)
      push('bracket', to, to)
      inside, at = true, to + 1
    else
      local char = text:sub(at, at)
      if char == '\\' then
        at = at + 2 -- `\\;` in Lua, `\;` in long strings
        if text:sub(at - 1, at - 1) == '\\' then at = at + 1 end
      elseif char == ']' then
        push('bracket', at, at)
        inside, at = false, at + 1
      elseif char == ';' or char == ',' then
        push('delimiter', at, at)
        at = at + 1
      else
        local to = (text:find('[%];,\\]', at) or #text + 1) - 1
        local part = text:sub(at, to)
        local key = part:match '^([%l_]+)='
        if part:match '^%s*%-?%d*%.?%d+%s*$' then
          push('number', at, to)
        elseif key then
          push('property', at, at + #key - 1)
          push('delimiter', at + #key, at + #key)
          push(part:sub(#key + 2):match '^%-?%d*%.?%d+$' and 'number' or 'text', at + #key + 1, to)
        else
          push('text', at, to)
        end
        at = to + 1
      end
    end
  end
  return out, inside
end

local joins = { binary_expression = true, parenthesized_expression = true, field = true, table_constructor = true }

local function node_text(node, buf) return vim.treesitter.get_node_text(node, buf) end

---Everything that is joined to one string: with `..`, or as entries of a list.
local function root_of(node)
  local root, parent = node, node:parent()
  while parent and joins[parent:type()] do
    -- `{ formspec = "..." }` is a setting of its own.
    if parent:type() == 'field' and parent:field('name')[1] then break end
    root, parent = parent, parent:parent()
  end
  return root
end

---@return TSNode[]
local function strings_in(root)
  local out = {}
  local function visit(node)
    if node:type() == 'string' then
      for child in node:iter_children() do
        if child:type() == 'string_content' then out[#out + 1] = child end
      end
      return
    end
    for child in node:iter_children() do
      if joins[child:type()] or child:type() == 'string' then
        if not (child:type() == 'field' and child:field('name')[1]) then visit(child) end
      end
    end
  end
  visit(root)
  return out
end

---Tokens of all formspecs in some lines.
---@param buf integer
---@param first integer 0-based
---@param last integer 0-based, exclusive
---@return {kind: string, row: integer, col: integer, end_row: integer, end_col: integer}[]
function M.tokens(buf, first, last)
  local ok, parser = pcall(vim.treesitter.get_parser, buf, 'lua', { error = false })
  if not ok or not parser then return {} end
  parser:parse(true)
  local out, done = {}, {}
  local query = vim.treesitter.query.parse('lua', '(string (string_content) @s)')
  for _, tree in ipairs(parser:trees()) do
    for _, node in query:iter_captures(tree:root(), buf, first, last) do
      local root = root_of(node:parent())
      if not done[root:id()] then
        done[root:id()] = true
        local parts = strings_in(root)
        local relevant = false
        for _, part in ipairs(parts) do
          relevant = relevant or M.is_formspec(node_text(part, buf))
        end
        local inside = false
        for _, part in ipairs(relevant and parts or {}) do
          local text = node_text(part, buf)
          -- A piece that closes an element it does not open continues one.
          local close, open = text:find ']', text:find '%['
          if close and (not open or close < open) then inside = true end
          local tokens
          tokens, inside = M.lex(text, inside)
          local row, col = part:start()
          local newlines = {}
          for position in text:gmatch '()\n' do
            newlines[#newlines + 1] = position
          end
          local function place(offset)
            local r, start = row, -col
            for i, position in ipairs(newlines) do
              if position > offset then break end
              r, start = row + i, position
            end
            return r, offset - start
          end
          for _, token in ipairs(tokens) do
            local r, c = place(token[2])
            local er, ec = place(token[3])
            if r < last and er >= first then out[#out + 1] = { kind = token[1], row = r, col = c, end_row = er, end_col = ec } end
          end
        end
      end
    end
  end
  return out
end

function M.setup()
  if not config.options.formspec.highlight then return end
  M.define_highlights()
  vim.api.nvim_create_autocmd('ColorScheme', { group = vim.api.nvim_create_augroup('luanti-tools-formspec', { clear = true }), callback = M.define_highlights })
  vim.api.nvim_set_decoration_provider(M.ns, {
    on_win = function(_, _, buf, top, bottom)
      if vim.bo[buf].filetype ~= 'lua' or not projects.of_buf(buf) then return false end
      for _, token in ipairs(M.tokens(buf, top, bottom + 1)) do
        pcall(vim.api.nvim_buf_set_extmark, buf, M.ns, token.row, token.col, {
          end_row = token.end_row,
          end_col = token.end_col,
          hl_group = groups[token.kind],
          ephemeral = true,
          -- Above treesitter (100) and lua_ls' semantic tokens (125).
          priority = 130,
        })
      end
      return false
    end,
  })
end

return M
