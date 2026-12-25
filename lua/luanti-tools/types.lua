-- Writes LuaCATS definitions for one version of the Lua API. What exists, its
-- parameters and its docs come from that version's lua_api.md; types come from
-- data/signatures.lua and data/classes.lua.
local apidoc = require 'luanti-tools.apidoc'
local classes = require 'luanti-tools.data.classes'
local util = require 'luanti-tools.util'

local M = {}

-- Raise when the output changes, so files made before are written again.
M.FORMAT = 1

---@class luanti-tools.Signature
---@field name string
---@field generic? string
---@field params {name: string, type: string, optional: boolean}[]
---@field returns string[]

---Split at commas (or the first colon) outside of brackets, quotes and arrows.
local function split_top(text, sep)
  local out, depth, current, quote = {}, 0, '', false
  for char in text:gmatch '.' do
    if char == '"' then quote = not quote end
    if not quote then
      if char:match '[%(%{<%[]' then
        depth = depth + 1
      elseif char:match '[%)%}>%]]' then
        depth = depth - 1
      end
    end
    if not quote and depth == 0 and char == sep then
      out[#out + 1] = vim.trim(current)
      current = ''
    else
      current = current .. char
    end
  end
  if vim.trim(current) ~= '' then out[#out + 1] = vim.trim(current) end
  return out
end

---Give types from classes.lua their `luanti.` prefix, except inside of strings.
local function qualify(text)
  local out = {}
  for plain, quoted in (text .. '""'):gmatch '([^"]*)("[^"]*")' do
    plain = plain:gsub('%f[%w_.]%u[%w_]*', function(name)
      if #name == 1 or classes.engine[name] or classes.vectors[name] or name == 'VoxelArea' then return name end
      return 'luanti.' .. name
    end)
    out[#out + 1] = plain .. quoted
  end
  return (table.concat(out):gsub('""$', ''))
end

---@param line string
---@return luanti-tools.Signature?
function M.parse_signature(line)
  local name, generic, rest = line:match '^([%w_.:]+)<(%w+)>(%(.*)$'
  if not name then
    name, rest = line:match '^([%w_.:]+)(%(.*)$'
  end
  if not name then return nil end
  local inner, after = rest:match '^(%b())(.*)$'
  local signature = { name = name, generic = generic, params = {}, returns = {} }
  for _, param in ipairs(split_top(inner:sub(2, -2), ',')) do
    local id, optional, kind = param:match '^([%w_.]+)(%??):%s*(.+)$'
    signature.params[#signature.params + 1] = { name = id, optional = optional == '?', type = qualify(kind) }
  end
  local returns = after:match '^:%s*(.+)$'
  for _, kind in ipairs(returns and split_top(returns, ',') or {}) do
    signature.returns[#signature.returns + 1] = qualify(kind)
  end
  return signature
end

local signatures
---@return table<string, luanti-tools.Signature[]>
function M.signatures()
  if signatures then return signatures end
  signatures = {}
  for line in require('luanti-tools.data.signatures'):gmatch '[^\n]+' do
    local signature = assert(M.parse_signature(line), line)
    signatures[signature.name] = signatures[signature.name] or {}
    table.insert(signatures[signature.name], signature)
  end
  return signatures
end

---A signature made from the docs alone, for functions added after signatures.lua.
local function guess(entry)
  local signature = { name = entry.name, params = {}, returns = {} }
  for _, param in ipairs(apidoc.params(entry.sig)) do
    signature.params[#signature.params + 1] = {
      name = param.name,
      optional = param.optional or false,
      type = classes.param_types[param.name] or 'any',
    }
  end
  if entry.text:lower():match 'returns' then signature.returns[1] = 'any' end
  return { signature }
end

local function fun_type(signature, self)
  local params = self and { 'self: ' .. self } or {}
  for _, param in ipairs(signature.params) do
    params[#params + 1] = param.name .. (param.optional and '?' or '') .. ': ' .. param.type
  end
  local text = 'fun(' .. table.concat(params, ', ') .. ')'
  return #signature.returns > 0 and text .. ': ' .. table.concat(signature.returns, ', ') or text
end

local lua_keywords = { ['end'] = true, ['function'] = true, ['repeat'] = true }

function M.link(version, line)
  return ('https://github.com/luanti-org/luanti/blob/%s/doc/lua_api.%s#L%d'):format(
    version,
    version:match '^%d' and util.compare_versions(version, '5.8') < 0 and 'txt' or 'md',
    line
  )
end

---@param doc luanti-tools.ApiDoc
---@param version string
---@return table<string, string> files
function M.generate(doc, version)
  local since = require 'luanti-tools.data.since'
  local known = M.signatures()

  local function comment(out, text)
    for line in (text .. '\n'):gmatch '(.-)\n' do
      -- A space keeps `@1 Wool` from being read as an annotation.
      out[#out + 1] = (line:match '^%s*@' and '--- ' or '---') .. (line:gsub('^%s*@', '\\@'))
    end
  end

  local function describe(out, name, entry)
    if entry.text ~= '' then comment(out, entry.text) end
    local notes = {}
    if since[name] then notes[#notes + 1] = 'Since ' .. since[name] end
    notes[#notes + 1] = ('[Docs](%s)'):format(version == 'local' and M.link('master', 1) or M.link(version, entry.line))
    comment(out, '\n' .. table.concat(notes, ' · '))
    if apidoc.is_deprecated(entry) then out[#out + 1] = '---@deprecated' end
  end

  ---@param target string how the function is written, e.g. `core.get_node`
  local function write_function(out, name, entry, list, target, self)
    describe(out, name, entry)
    local main = list[1]
    if main.generic then out[#out + 1] = '---@generic ' .. main.generic end
    local names = {}
    for _, param in ipairs(main.params) do
      local id = lua_keywords[param.name] and param.name .. '_' or param.name
      names[#names + 1] = id
      out[#out + 1] = ('---@param %s%s %s'):format(id, param.optional and '?' or '', param.type)
    end
    for _, kind in ipairs(main.returns) do
      out[#out + 1] = '---@return ' .. kind
    end
    for i = 2, #list do
      out[#out + 1] = '---@overload ' .. fun_type(list[i], self)
    end
    out[#out + 1] = ('function %s(%s) end\n'):format(target, table.concat(names, ', '))
  end

  -- Plain functions.
  local core = { '---@meta _', '', '---@class core', 'core = {}', '---@class core', 'minetest = core', '' }
  local helpers = { '---@meta _', '' }
  for _, name in ipairs { 'vector', 'vector2', 'Rotation', 'Matrix4' } do
    local present = name == 'vector'
    for entry_name in pairs(doc.by_name) do
      present = present or vim.startswith(entry_name, name .. '.')
    end
    if present then vim.list_extend(helpers, { classes.vectors[name], '' }) end
  end
  local names = vim.tbl_keys(doc.by_name)
  table.sort(names)
  for _, name in ipairs(names) do
    local entry = doc.by_name[name]
    local prefix = name:match '^([%w_]+)%.'
    local list = known[name]
    if entry.kind == 'function' and (list or prefix == 'core') then
      write_function(prefix == 'core' and core or helpers, name, entry, list or guess(entry), name)
    end
  end
  -- What the docs say about both kinds of vectors is written for `vector` only.
  if doc.by_name['vector2.new'] then
    for name, list in pairs(known) do
      local plain = name:match '^vector%.(.+)$'
      local entry = doc.by_name[name]
      if entry and entry.section == 'Common functions' and not doc.by_name['vector2.' .. plain] then
        local copy = vim.deepcopy(list)
        for _, signature in ipairs(copy) do
          for _, param in ipairs(signature.params) do
            param.type = param.type:gsub('luanti%.Pos', 'luanti.Pos2')
          end
          for i, kind in ipairs(signature.returns) do
            signature.returns[i] = kind:gsub('^vector', 'vector2')
          end
        end
        write_function(helpers, 'vector2.' .. plain, entry, copy, 'vector2.' .. plain)
      end
    end
  end

  -- Values and constants.
  local value_names = vim.tbl_keys(classes.core_values)
  table.sort(value_names)
  for _, name in ipairs(value_names) do
    local entry = doc.by_name[name]
    if entry then
      describe(core, name, entry)
      vim.list_extend(core, { '---@type ' .. classes.core_values[name], name .. ' = nil', '' })
    end
  end
  for _, name in ipairs(classes.constants) do
    vim.list_extend(core, { '---@type integer', 'core.' .. name .. ' = nil', '' })
  end
  vim.list_extend(helpers, { '---Separates folders in paths: `/`, or `\\` on Windows.', '---@type string', 'DIR_DELIM = nil', '' })

  -- Methods. The noise classes were called Perlin... before 5.12.
  local engine = { '---@meta _', '' }
  local old_name = { ValueNoise = 'PerlinNoise', ValueNoiseMap = 'PerlinNoiseMap' }
  local class_names = vim.tbl_keys(classes.engine)
  table.sort(class_names)
  local has_class, methods = {}, {}
  for _, name in ipairs(names) do
    local class, method = name:match '^(%u%w+):(.+)$'
    if class then
      has_class[class] = true
      methods[class] = methods[class] or {}
      table.insert(methods[class], method)
    end
  end
  has_class.VoxelManip = true
  for _, class in ipairs(class_names) do
    local source = has_class[class] and class or old_name[class] or class
    local extra = classes.engine[class]
    local section = doc.by_name['`' .. source .. '`']
    if section and section.text ~= '' then comment(engine, vim.trim(section.text)) end
    engine[#engine + 1] = '---@class ' .. class .. extra
    engine[#engine + 1] = ('local %s = {}\n'):format(class)
    for _, method in ipairs(methods[source] or {}) do
      local name = class .. ':' .. method
      local entry = doc.by_name[source .. ':' .. method]
      write_function(engine, name, entry, known[name] or guess(entry), name, class)
    end
  end
  -- `VoxelManip` and `VoxelArea` list their methods in a chapter of their own.
  for _, class in ipairs { 'VoxelManip', 'VoxelArea' } do
    for name, list in vim.spairs(known) do
      local method = name:match('^' .. class .. ':(.+)$')
      local entry = method and (doc.by_name[name] or doc.by_name[method])
      if entry and not (class == 'VoxelManip' and doc.by_name[name]) then write_function(engine, name, entry, list, name, class) end
    end
  end

  local kinds = { '---@meta _', '', classes.prelude }
  for _, constructor in ipairs(classes.constructors) do
    local class = constructor[1]
    local new_only = class == 'ValueNoise' or class == 'ValueNoiseMap' or class == 'SecureRandom'
    if not new_only or has_class[class] then vim.list_extend(kinds, { constructor[2], '' }) end
  end

  -- Definition tables.
  for _, spec in ipairs(classes.tables) do
    local title, class = spec[1], spec[2]
    local fields = doc.tables[title] or {}
    local types = classes.fields[class] or {}
    kinds[#kinds + 1] = ('---@class luanti.%s%s'):format(class, spec.parent and ': luanti.' .. spec.parent or '')
    local seen = {}
    local function field(name, kind, text)
      seen[name] = true
      kinds[#kinds + 1] = ('---@field %s%s %s'):format(name, spec.required and '' or '?', kind)
      if text ~= '' then
        -- LuaLS shows comment lines above a field as its description.
        local lines = {}
        comment(lines, text)
        local at = #kinds
        for i, line in ipairs(lines) do
          table.insert(kinds, at + i - 1, line)
        end
      end
    end
    for _, item in ipairs(fields) do
      if item.name ~= '_custom_field' then
        local text = item.text
        local added = since[title .. '.' .. item.name]
        if item.value ~= '' and not item.value:match '[{(]$' and title ~= 'core.features' then text = vim.trim(text .. '\n\nIn the docs: `' .. item.value .. '`') end
        if added then text = vim.trim(text .. '\n\nSince ' .. added) end
        field(item.name, types[item.name] or M.infer(item.value), text)
      end
    end
    -- Fields the docs explain elsewhere, such as those of a damage reason.
    for name, kind in vim.spairs(#fields == 0 and types or {}) do
      field(name, kind, '')
    end
    if spec.open then kinds[#kinds + 1] = '---@field [string] any' end
    kinds[#kinds + 1] = ''
  end

  return {
    ['core.lua'] = table.concat(core, '\n'),
    ['classes.lua'] = table.concat(engine, '\n'),
    ['helpers.lua'] = table.concat(helpers, '\n'),
    ['definitions.lua'] = table.concat(kinds, '\n'),
  }
end

---The type of a field, judging by its default in the docs.
---@param value string
function M.infer(value)
  if value == 'true' or value == 'false' then return 'boolean' end
  if value:match '^["\']' then return 'string' end
  if value:match '^%-?%d+%.%d' then return 'number' end
  if value:match '^%-?%d+$' then return 'integer' end
  if value:match '^{%s*x%s*=.*z%s*=' then return 'luanti.Pos' end
  if value:match '^{%s*x%s*=' then return 'luanti.Pos2' end
  if value:match '^{%s*offset' or value == '{' then return 'table' end
  if value:match '^{%s*["\']' then return 'string[]' end
  if value:match '^{' then return 'table' end
  local params = value:match '^function(%b())'
  if params then
    local out = {}
    for _, param in ipairs(apidoc.params(params)) do
      out[#out + 1] = param.name .. ': ' .. (classes.param_types[param.name] or 'any')
    end
    return 'fun(' .. table.concat(out, ', ') .. '): any'
  end
  return 'any'
end

---Folder with the definitions of a version. They are written when missing.
---@param version string
---@param text string lua_api.md
---@return string? dir
---@return string? err
function M.ensure(version, text)
  local dir = util.data_dir('types', version)
  local stamp = ('%d %s'):format(M.FORMAT, vim.fn.sha256(text))
  if util.read(dir .. '/.stamp') == stamp then return dir end
  for name, content in pairs(M.generate(require('luanti-tools.apidoc').parse(text), version)) do
    local ok, err = util.write(dir .. '/' .. name, content)
    if not ok then return nil, err end
  end
  local ok, err = util.write(dir .. '/.stamp', stamp)
  return ok and dir or nil, err
end

return M
