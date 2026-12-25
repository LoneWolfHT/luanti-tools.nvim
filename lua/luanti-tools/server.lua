-- A small language server inside of Neovim, for what lua_ls cannot know: item and
-- file names, texture modifiers, formspecs and configuration files.
local docs = require 'luanti-tools.docs'
local formspec = require 'luanti-tools.formspec'
local indexes = require 'luanti-tools.index'
local projects = require 'luanti-tools.project'
local settings = require 'luanti-tools.settings'
local util = require 'luanti-tools.util'

local M = {}
M.name = 'luanti-tools'

local kinds = vim.lsp.protocol.CompletionItemKind

-- Keys of the packages' .conf files.
local conf_keys = {
  common = {
    title = 'Name shown to people',
    description = 'Short description shown in the content tab',
    author = "The author's ContentDB name",
    release = 'Set by ContentDB, leave it out',
    textdomain = 'Text domain used to translate the title and the description',
  },
  mod = {
    name = 'Name of the mod. It has to match the start of the names it registers.',
    depends = 'Mods that have to be loaded first, separated by commas',
    optional_depends = 'Mods that are loaded first if they are there, separated by commas',
    min_minetest_version = 'Oldest version of Luanti it works with, used by ContentDB',
    max_minetest_version = 'Newest version of Luanti it works with, used by ContentDB',
  },
  modpack = { name = 'Name of the modpack', min_minetest_version = 'Oldest version of Luanti it works with', max_minetest_version = 'Newest version of Luanti it works with' },
  texture_pack = { name = 'Name of the texture pack', min_minetest_version = 'Oldest version of Luanti it works with', max_minetest_version = 'Newest version of Luanti it works with' },
  game = {
    first_mod = 'Mod to load before all others',
    last_mod = 'Mod to load after all others',
    allowed_mapgens = 'Map generators that can be chosen, separated by commas',
    disallowed_mapgens = 'Map generators that cannot be chosen, separated by commas',
    disallowed_mapgen_settings = 'Map generator settings that are not shown, separated by commas',
    disabled_settings = 'Settings of the start tab that are hidden, such as `enable_damage`; `!` before a name turns it off',
    map_persistent = 'Whether the map is saved. Default: true',
    min_minetest_version = 'Oldest version of Luanti it works with, used by ContentDB',
    max_minetest_version = 'Newest version of Luanti it works with, used by ContentDB',
  },
}
local conf_kind = { ['mod.conf'] = 'mod', ['modpack.conf'] = 'modpack', ['game.conf'] = 'game', ['texture_pack.conf'] = 'texture_pack' }

-- Understanding the cursor's surroundings -------------------------------------

---The string literal around a column (1-based, before that character).
---@return {text: string, from: integer, before: string, head: string}?
---from is the column of its first character, before its text up to the column,
---head the code in front of it
function M.string_at(line, col)
  local at = 1
  while at <= #line do
    local char = line:sub(at, at)
    if line:sub(at, at + 1) == '--' and not line:sub(at):match '^%-%-%[=*%[' then return nil end
    local open = line:match('^%[=*%[', at)
    if char == '"' or char == "'" or open then
      local from = at + (open and #open or 1)
      local stop = from
      if open then
        stop = line:find(open:gsub('%[', ']'), from, true) or #line + 1
      else
        while stop <= #line and line:sub(stop, stop) ~= char do
          stop = stop + (line:sub(stop, stop) == '\\' and 2 or 1)
        end
      end
      if col >= from and col <= stop then
        return { text = line:sub(from, stop - 1), from = from, before = line:sub(from, col - 1), head = line:sub(1, at - 1) }
      end
      at = stop + (open and #open or 1)
    else
      at = at + 1
    end
  end
end

---The field or function a string belongs to, also when it opened some lines above.
local function key_of(head, buf, row)
  local depth = 0
  local text, up = head, row
  for _ = 1, 12 do
    for i = #text, 1, -1 do
      local char = text:sub(i, i)
      if char == '}' or char == ')' then
        depth = depth + 1
      elseif char == '{' or char == '(' then
        if depth > 0 then
          depth = depth - 1
        else
          local before = text:sub(1, i - 1)
          local key = char == '{' and before:match '([%w_]+)%s*=%s*$' or char == '(' and before:match '([%w_.:]+)%s*$'
          if key then return key end
        end
      elseif char == '=' and depth == 0 then
        local key = text:sub(1, i - 1):match '([%w_]+)%s*$'
        -- Only the entry the string is in counts, not one before it.
        if key and not text:sub(i + 1):find '[,;]' then return key end
      end
    end
    up = up - 1
    if up < 0 then return nil end
    text = vim.api.nvim_buf_get_lines(buf, up, up + 1, false)[1] or ''
    text = text:gsub('%-%-.*$', '')
  end
end

local texture_keys = {}
for key in ([[tiles overlay_tiles special_tiles inventory_image inventory_overlay wield_image wield_overlay textures texture
texpool image backface_texture default_sky]]):gmatch '%S+' do
  texture_keys[key] = true
end
local item_keys = {}
for key in ([[output recipe drop drops items replacements node nodenames neighbors place_on c_top c_filler wherein ore
source_node liquid_alternative_flowing liquid_alternative_source node_name type cooktime additional_wear]]):gmatch '%S+' do
  item_keys[key] = true
end

---@param buf integer
---@param row integer 0-based
---@param col integer 0-based byte
---@return {kind: string, prefix: string, from: integer, word: string, element?: string, arg?: integer}?
---from: 0-based column where `prefix` starts; word: the whole name around the cursor
function M.context(buf, row, col)
  local line = vim.api.nvim_buf_get_lines(buf, row, row + 1, false)[1] or ''
  local str = M.string_at(line, col + 1)
  if not str then return nil end
  local function context(kind, pattern, extra)
    local prefix = str.before:match(pattern .. '$') or ''
    local after = line:sub(col + 1, str.from + #str.text - 1):match('^' .. pattern) or ''
    return vim.tbl_extend('force', { kind = kind, prefix = prefix, from = col - #prefix, word = prefix .. after }, extra or {})
  end
  local key = key_of(str.head, buf, row) or ''
  local last = key:match '[%w_]+$' or ''

  -- Formspecs: in an element's arguments, or at the start of an element.
  local element, args = str.before:match '([%l][%l%d_]*)%[([^%]]*)$'
  if element and formspec.elements[element] then
    local _, count = args:gsub('\\\\;', ''):gsub(';', '')
    local value = args:match '[^;,]*$'
    local kind = (value:match '^[%w_.-]+%.' or element:match 'image' or element:match 'background') and not value:match '^%-?[%d.]*$' and 'texture' or 'argument'
    if value:match '%^%[%l*$' then kind = 'modifier' end
    if element:match '^item_image' then kind = 'item' end
    return context(kind, kind == 'item' and '[%w_:]*' or kind == 'modifier' and '%l*' or '[%w_.-]*', { element = element, arg = count + 1 })
  end
  if formspec.is_formspec(str.text) or last:match 'formspec' or last == 'fs' then return context('element', '[%l%d_]*') end

  if last == 'get_modpath' or last == 'path_exists' and not str.text:find '/' then return context('mod', '[%w_]*') end
  if key:match 'settings:%l+' or key:match 'settings%.%l+' then return context('setting', '[%w_.-]*') end
  if last == 'dofile' or last == 'loadfile' then return context('file', '[%w_./-]*') end
  if str.before:match '^group:[%w_,]*$' or last == 'get_item_group' or last == 'get_node_group' then return context('group', '[%w_]*') end
  if last == 'sound_play' or last == 'sounds' or key == 'sound' then return context('sound', '[%w_.-]*') end
  if last == 'mesh' then return context('model', '[%w_.-]*') end
  if str.before:match '%[%l*$' and (texture_keys[last] or str.text:find('^', 1, true) or str.text:match '%.png') then return context('modifier', '%l*') end
  if texture_keys[last] or str.text:match '%.png' then return context('texture', '[%w_.-]*') end
  if last == 'name' and str.text:match '%.%w*$' then return context('texture', '[%w_.-]*') end
  if str.text:match '^:?[%w_]+:[%w_]*' or item_keys[last] or last:match 'node' or last:match 'item' or last:match 'stack' or last:match 'Stack' then return context('item', '[%w_:]*') end
  return context('any', '[%w_:.-]*')
end

-- Completion -------------------------------------------------------------------

local function entry_doc(entry)
  return entry and { kind = 'markdown', value = ('`%s`\n\n%s'):format(entry.sig, entry.text) } or nil
end

---@param list table
---@param position lsp.Position
local function finish(list, context, position)
  for _, item in ipairs(list) do
    item.textEdit = {
      range = { start = { line = position.line, character = context.from }, ['end'] = position },
      newText = item.insertText or item.label,
    }
    item.filterText = item.filterText or item.label
    item.insertText = nil
  end
  return { isIncomplete = false, items = list }
end

local function names(map, kind, detail)
  local out = {}
  for name, value in vim.spairs(map) do
    out[#out + 1] = { label = name, kind = kind, detail = detail and detail(value, name) or nil }
  end
  return out
end

local function complete_lua(buf, project, position)
  local context = M.context(buf, position.line, position.character)
  if not context then return end
  local index = indexes.get(project)
  local list = {}
  local relative = function(path) return util.relative(path, project.root) end
  if context.kind == 'element' or context.kind == 'modifier' then
    local doc = docs.peek(project)
    local source = {}
    for _, entry in ipairs(doc and doc.entries or {}) do
      if entry.kind == context.kind then source[entry.name] = source[entry.name] or entry end
    end
    if context.kind == 'element' and not next(source) then source = vim.deepcopy(formspec.elements) end
    for name, entry in vim.spairs(source) do
      local known = type(entry) == 'table'
      list[#list + 1] = {
        label = name,
        insertText = context.kind == 'element' and name .. '[' or name,
        detail = known and entry.sig or nil,
        documentation = known and entry_doc(entry) or nil,
        kind = kinds.Function,
      }
    end
  elseif context.kind == 'item' or (context.kind == 'any' and (context.prefix:find(':', 1, true) or context.prefix ~= '' and index.mods[context.prefix])) then
    list = names(index.items, kinds.Value, function(item) return item.kind end)
  elseif context.kind == 'group' then
    list = names(index.groups, kinds.Property)
  elseif context.kind == 'mod' then
    list = names(index.mods, kinds.Module)
  elseif context.kind == 'texture' then
    list = names(index.textures, kinds.File, relative)
  elseif context.kind == 'sound' then
    list = names(index.sounds, kinds.File, relative)
  elseif context.kind == 'model' then
    list = names(index.models, kinds.File, relative)
  elseif context.kind == 'setting' then
    for name, setting in vim.spairs(index.settings) do
      list[#list + 1] = { label = name, kind = kinds.Property, detail = setting.type, documentation = { kind = 'markdown', value = settings.describe(setting) } }
    end
  end
  return finish(list, context, position)
end

---Settings for a minetest.conf: the engine's and those of the mods around it.
local function all_settings(project)
  local out = project and vim.deepcopy(indexes.get(project).settings) or {}
  local _, version = docs.peek(project)
  for _, setting in ipairs(version and settings.read(docs.path(version, 'settingtypes.txt')) or {}) do
    out[setting.name] = out[setting.name] or setting
  end
  return out
end

local function is_minetest_conf(path) return path:match '/minetest%.conf$' or path:match '/luanti%.conf$' end

local function complete_conf(buf, path, project, position)
  local line = (vim.api.nvim_buf_get_lines(buf, position.line, position.line + 1, false)[1] or ''):sub(1, position.character)
  if line:match '^%s*#' then return end
  local key, value = line:match '^%s*([%w_.-]+)%s*=%s*(.*)$'
  local prefix = (value or line):match '[%w_.:-]*$'
  local context = { from = position.character - #prefix }
  local list = {}
  local kind = conf_kind[vim.fs.basename(path)]
  if kind then
    if not key then
      for name, text in vim.spairs(vim.tbl_extend('force', {}, conf_keys.common, conf_keys[kind])) do
        list[#list + 1] = { label = name, insertText = name .. ' = ', kind = kinds.Property, documentation = text }
      end
    elseif (key == 'depends' or key == 'optional_depends' or key == 'first_mod' or key == 'last_mod') and project then
      list = names(indexes.get(project).mods, kinds.Module)
    end
  else
    local known = all_settings(project)
    if not key then
      for name, setting in vim.spairs(known) do
        list[#list + 1] = {
          label = name,
          insertText = name .. ' = ',
          kind = kinds.Property,
          detail = setting.type,
          documentation = { kind = 'markdown', value = settings.describe(setting) },
        }
      end
    elseif known[key] then
      for _, choice in ipairs(settings.values(known[key])) do
        list[#list + 1] = { label = choice, kind = kinds.EnumMember }
      end
    end
  end
  return finish(list, context, position)
end

local setting_types = {
  int = '`int default [min [max]]`',
  string = '`string [default]`',
  bool = '`bool default`',
  float = '`float default [min [max]]`',
  enum = '`enum default value1,value2,...`',
  path = '`path [default]`',
  filepath = '`filepath [default]`',
  key = '`key default`',
  flags = '`flags default possible_flags`',
  noise_params_2d = '`noise_params_2d offset, scale, (spreadX, spreadY, spreadZ), seed, octaves, persistence, lacunarity[, flags]`',
  noise_params_3d = '`noise_params_3d offset, scale, (spreadX, spreadY, spreadZ), seed, octaves, persistence, lacunarity[, flags]`',
  v3f = '`v3f (X, Y, Z)`',
}

local function complete_settingtypes(buf, position)
  local line = (vim.api.nvim_buf_get_lines(buf, position.line, position.line + 1, false)[1] or ''):sub(1, position.character)
  local prefix = line:match '^[%w_.-]+%s+%b()%s+([%w_]*)$'
  if not prefix then return end
  local list = {}
  for name, text in vim.spairs(setting_types) do
    list[#list + 1] = { label = name, kind = kinds.TypeParameter, documentation = { kind = 'markdown', value = text } }
  end
  return finish(list, { from = position.character - #prefix }, position)
end

-- Hover and definition -----------------------------------------------------------

local function location(path, line)
  local at = { line = (line or 1) - 1, character = 0 }
  return { uri = vim.uri_from_fname(path), range = { start = at, ['end'] = at } }
end

---What the name at a position stands for.
---@return {title: string, text?: string, path?: string, line?: integer}?
local function resolve(buf, project, position)
  local context = M.context(buf, position.line, position.character)
  if not context or context.word == '' then return end
  local index = indexes.get(project)
  local word = context.word
  local function file(path, title) return path and { title = title or word, path = path } or nil end
  local item = index.items[word:gsub('^:', '')]
  if item then return { title = word, text = item.kind, path = item.path, line = item.line } end
  if context.kind == 'element' or context.kind == 'modifier' then
    local doc = docs.peek(project)
    for _, entry in ipairs(doc and doc.all[word] or {}) do
      if entry.kind == context.kind then return { title = entry.sig, text = entry.text } end
    end
    return
  end
  if context.kind == 'setting' and index.settings[word] then
    local setting = index.settings[word]
    return { title = setting.name, text = settings.describe(setting), path = setting.path, line = setting.line }
  end
  if context.kind == 'mod' and index.mods[word] then
    local mod = index.mods[word]
    return file(util.is_file(mod.root .. '/init.lua') and mod.root .. '/init.lua' or mod.conf)
  end
  if context.kind == 'file' then
    local relative = word:gsub('^/', '')
    for _, base in ipairs { project.mod and project.mod.root or project.root, vim.fs.dirname(util.buf_path(buf) or '') } do
      if util.is_file(base .. '/' .. relative) then return file(base .. '/' .. relative) end
    end
  end
  local found = file(index.textures[word]) or file(index.models[word]) or file(index.sounds[word])
  if found and index.textures[word] then
    local size = require('luanti-tools.png').size(found.path)
    if size then found.text = ('%d×%d pixels'):format(size.width, size.height) end
  end
  return found
end

local function resolve_conf(buf, path, project, position)
  local line = vim.api.nvim_buf_get_lines(buf, position.line, position.line + 1, false)[1] or ''
  local key = line:match '^%s*([%w_.-]+)%s*='
  if not key then return end
  local col, word = position.character + 1, nil
  for from, name, to in line:gmatch '()([%w_.-]+)()' do
    if from <= col and col < to then word = name end
  end
  local kind = conf_kind[vim.fs.basename(path)]
  if kind then
    local mod = project and word and word ~= key and key:match 'depends$' and indexes.get(project).mods[word]
    if mod then return { title = word, path = mod.conf or mod.root .. '/init.lua' } end
    local text = conf_keys[kind][key] or conf_keys.common[key]
    return text and { title = key, text = text } or nil
  end
  local setting = all_settings(project)[key]
  return setting and { title = key, text = settings.describe(setting), path = setting.path, line = setting.line } or nil
end

-- Diagnostics --------------------------------------------------------------------

-- Flint checks settingtypes.txt and packages; the values in a minetest.conf are
-- nobody else's job.
local function check_conf(buf, project)
  local out, known = {}, all_settings(project)
  for i, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    local key, from, value = line:match '^%s*([%w_.-]+)%s*=%s*()(.-)%s*$'
    local problem = key and known[key] and settings.check(known[key], value)
    if problem then
      out[#out + 1] = {
        range = { start = { line = i - 1, character = from - 1 }, ['end'] = { line = i - 1, character = from - 1 + #value } },
        severity = vim.lsp.protocol.DiagnosticSeverity.Warning,
        message = ('`%s` %s'):format(key, problem),
        source = 'luanti-tools',
      }
    end
  end
  return out
end

-- The server ---------------------------------------------------------------------

local handlers = {}

handlers['initialize'] = function()
  return {
    capabilities = {
      positionEncoding = 'utf-8',
      textDocumentSync = { openClose = true, change = 1 },
      completionProvider = { triggerCharacters = { '"', "'", ':', '[', ']', '^', ';', '.', '=' } },
      hoverProvider = true,
      definitionProvider = true,
    },
    serverInfo = { name = M.name },
  }
end

local function document(params)
  local buf = vim.uri_to_bufnr(params.textDocument.uri)
  if not vim.api.nvim_buf_is_loaded(buf) then return end
  local path = util.buf_path(buf)
  if path then return buf, path, projects.find(path) end
end

handlers['textDocument/completion'] = function(params)
  local buf, path, project = document(params)
  if not buf then return end
  local filetype = vim.bo[buf].filetype
  if filetype == 'luanticonf' then return complete_conf(buf, path, project, params.position) end
  if filetype == 'luantisettings' then return complete_settingtypes(buf, params.position) end
  if project then return complete_lua(buf, project, params.position) end
end

local function lookup(params)
  local buf, path, project = document(params)
  if not buf then return end
  if vim.bo[buf].filetype == 'luanticonf' then return resolve_conf(buf, path, project, params.position), project end
  if vim.bo[buf].filetype == 'lua' and project then return resolve(buf, project, params.position), project end
end

handlers['textDocument/hover'] = function(params)
  local found, project = lookup(params)
  if not found then return end
  local lines = { '`' .. found.title .. '`' }
  if found.text then vim.list_extend(lines, { '', found.text }) end
  if found.path then vim.list_extend(lines, { '', project and util.relative(found.path, project.root) or found.path }) end
  return { contents = { kind = 'markdown', value = table.concat(lines, '\n') } }
end

handlers['textDocument/definition'] = function(params)
  local found = lookup(params)
  return found and found.path and location(found.path, found.line) or nil
end

---A `cmd` for vim.lsp.start.
local function start(dispatchers)
  local closing, id = false, 0
  local function check(params)
    local buf, path, project = document(params)
    if not buf or not is_minetest_conf(path) then return end
    util.debounce('conf' .. buf, 200, function()
      if closing or not vim.api.nvim_buf_is_loaded(buf) then return end
      dispatchers.notification('textDocument/publishDiagnostics', { uri = params.textDocument.uri, diagnostics = check_conf(buf, project) })
    end)
  end
  return {
    request = function(method, params, callback, notify_reply)
      id = id + 1
      local request = id
      vim.schedule(function()
        local result, err
        if method == 'shutdown' then
          result = nil
        elseif handlers[method] then
          local ok, value = xpcall(handlers[method], debug.traceback, params)
          if ok then
            result = value
          else
            err = { code = vim.lsp.protocol.ErrorCodes.InternalError, message = value }
          end
        else
          err = { code = vim.lsp.protocol.ErrorCodes.MethodNotFound, message = method }
        end
        if callback then callback(err, result) end
        if notify_reply then notify_reply(request) end
      end)
      return true, request
    end,
    notify = function(method, params)
      if method == 'exit' then
        closing = true
        dispatchers.on_exit(0, 15)
      elseif method == 'textDocument/didOpen' or method == 'textDocument/didChange' then
        vim.schedule(function() check(params) end)
      end
      return true
    end,
    is_closing = function() return closing end,
    terminate = function()
      if not closing then
        closing = true
        dispatchers.on_exit(0, 15)
      end
    end,
  }
end

---@param buf integer
function M.attach(buf)
  local path = util.buf_path(buf)
  local filetype = vim.bo[buf].filetype
  local project = path and projects.find(path)
  if not path or not (project or filetype == 'luanticonf' or filetype == 'luantisettings') then return end
  vim.lsp.start({ name = M.name, cmd = start, root_dir = project and project.root or vim.fs.dirname(path) }, { bufnr = buf })
end

function M.setup()
  local group = vim.api.nvim_create_augroup('luanti-tools-server', { clear = true })
  vim.api.nvim_create_autocmd('FileType', {
    group = group,
    pattern = { 'lua', 'luanticonf', 'luantisettings' },
    callback = function(args) M.attach(args.buf) end,
  })
  vim.api.nvim_create_autocmd({ 'BufWritePost', 'BufFilePost' }, {
    group = group,
    callback = function(args)
      local name = vim.fs.basename(args.file)
      if conf_kind[name] or name == 'init.lua' then projects.clear_cache() end
      indexes.invalidate()
    end,
  })
end

return M
