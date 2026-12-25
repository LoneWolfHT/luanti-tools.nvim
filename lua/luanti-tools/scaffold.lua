-- New mods, modpacks, games and texture packs.
local projects = require 'luanti-tools.project'
local util = require 'luanti-tools.util'

local M = {}
M.kinds = { 'mod', 'modpack', 'game', 'texture_pack' }

local function title(name) return (name:gsub('_', ' '):gsub('^%l', string.upper)) end

---@return table<string, string> files
---@return string first the one to open
local function files_for(kind, name)
  local info = ('title = %s\ndescription = \n'):format(title(name))
  if kind == 'mod' then
    return {
      ['mod.conf'] = ('name = %s\n%sdepends = \noptional_depends = \n'):format(name, info),
      ['init.lua'] = ('%s = {}\n\nlocal S = core.get_translator("%s")\n'):format(name, name),
      ['textures/.gitkeep'] = '',
    }, 'init.lua'
  elseif kind == 'modpack' then
    return { ['modpack.conf'] = ('name = %s\n%s'):format(name, info) }, 'modpack.conf'
  elseif kind == 'game' then
    return { ['game.conf'] = info, ['mods/.gitkeep'] = '', ['menu/.gitkeep'] = '' }, 'game.conf'
  end
  return { ['texture_pack.conf'] = ('name = %s\n%s'):format(name, info) }, 'texture_pack.conf'
end

---Where a new package belongs: with the others of its kind.
local function parent_for(kind)
  local project = projects.current()
  local cwd = vim.fs.normalize(assert(vim.uv.cwd()))
  if not project then return cwd end
  if kind == 'mod' then
    for _, package in ipairs(project.packages) do
      if package.kind == 'modpack' then return package.root end
      if package.kind == 'game' then return package.root .. '/mods' end
    end
  elseif kind == 'modpack' and project.kind == 'game' then
    return project.root .. '/mods'
  end
  return vim.fs.dirname(project.root)
end

---@param kind string
---@param dir string
---@return string? path of the first file
---@return string? err
function M.create(kind, dir)
  dir = vim.fs.normalize(vim.fs.abspath(dir))
  local name = vim.fs.basename(dir)
  if not name:match '^[%l%d_]+$' then return nil, 'names consist of a-z, 0-9 and _' end
  if (kind == 'mod' or kind == 'modpack') and name:match '^%d' then return nil, 'names of mods start with a letter' end
  if vim.uv.fs_stat(dir) then return nil, dir .. ' exists' end
  local files, first = files_for(kind, name)
  for file, text in pairs(files) do
    local ok, err = util.write(dir .. '/' .. file, text)
    if not ok then return nil, err end
  end
  projects.clear_cache()
  return dir .. '/' .. first
end

---@param kind? string
---@param dir? string
function M.new(kind, dir)
  if not kind then
    return vim.ui.select(M.kinds, { prompt = 'New', format_item = function(item) return (item:gsub('_', ' ')) end }, function(choice)
      if choice then M.new(choice) end
    end)
  end
  if not vim.list_contains(M.kinds, kind) then return util.warn('there is no template for `' .. kind .. '`: ' .. table.concat(M.kinds, ', ')) end
  local function create(path)
    if not path or path == '' or path:match '/$' then return end
    local first, err = M.create(kind, path)
    if not first then return util.err('cannot create it: ' .. err) end
    vim.cmd('edit ' .. vim.fn.fnameescape(first))
  end
  if dir then return create(dir) end
  vim.ui.input({ prompt = ('Folder of the new %s: '):format(kind:gsub('_', ' ')), default = parent_for(kind) .. '/', completion = 'dir' }, create)
end

return M
