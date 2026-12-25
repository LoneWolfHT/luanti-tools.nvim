-- What the mods of a project register and which media they have. Found by reading
-- the code, not by running it: names put together at runtime are missing.
local projects = require 'luanti-tools.project'
local settings = require 'luanti-tools.settings'
local util = require 'luanti-tools.util'

local M = {}

---@class luanti-tools.Location
---@field path string
---@field line integer
---@field kind string

---@class luanti-tools.Index
---@field items table<string, luanti-tools.Location>
---@field textures table<string, string> path by file name
---@field sounds table<string, string> path by name without variant and extension
---@field models table<string, string>
---@field settings table<string, luanti-tools.Setting>
---@field groups table<string, true>
---@field mods table<string, luanti-tools.Package>
---@field own table<string, luanti-tools.Package>

local texture_ext = { png = true, jpg = true, tga = true }
local model_ext = { b3d = true, obj = true, x = true, gltf = true, glb = true }

---@return {items: table, groups: table}
function M.scan(text, mod)
  local out, line, at = { items = {}, groups = {} }, 1, 1
  local modname_vars = { modname = true, mod_name = true, MODNAME = true, MOD_NAME = true }
  for var in text:gmatch '([%w_]+)%s*=%s*[%w_]+%.get_current_modname%s*%(' do
    modname_vars[var] = true
  end
  local function add(position, kind, name)
    name = name:gsub('^:', '')
    if not name:match '^[%w_]+:[%w_]+$' or out.items[name] then return end
    while true do
      local newline = text:find('\n', at, true)
      if not newline or newline >= position then break end
      line, at = line + 1, newline + 1
    end
    out.items[name] = { line = line, kind = kind }
  end
  for position, kind, after in text:gmatch '()register_([%w_]+)%s*%(?%s*()' do
    local rest = text:sub(after, after + 160)
    local name = rest:match '^"([^"\n]*)"' or rest:match "^'([^'\n]*)'"
    if name and rest:match '^["\'][^"\'\n]*["\']%s*%.%.' then name = nil end
    if not name then
      local var, tail = rest:match '^([%w_]+)%s*%.%.%s*["\'](:[%w_]+)["\']%s*,'
      if var and modname_vars[var] then name = mod .. tail end
      tail = rest:match '^[%w_]+%.get_current_modname%s*%(%s*%)%s*%.%.%s*["\'](:[%w_]+)["\']'
      if tail then name = mod .. tail end
    end
    if name then add(position, kind, name) end
  end
  for groups in text:gmatch 'groups%s*=%s*(%b{})' do
    for name in groups:gmatch '([%a_][%w_]*)%s*=' do
      out.groups[name] = true
    end
  end
  return out
end

local scans = {} -- by path
local function scan_file(path, mod)
  local stat = vim.uv.fs_stat(path)
  if not stat or stat.size > 2000000 then return { items = {}, groups = {} } end
  local known = scans[path]
  if known and known.sec == stat.mtime.sec and known.nsec == stat.mtime.nsec and known.mod == mod then return known.scan end
  local scan = M.scan(util.read(path) or '', mod)
  scans[path] = { sec = stat.mtime.sec, nsec = stat.mtime.nsec, mod = mod, scan = scan }
  return scan
end

local function media(index, path, name)
  local base, ext = name:match '^(.*)%.(%w+)$'
  ext = ext and ext:lower()
  if texture_ext[ext] then
    index.textures[name] = index.textures[name] or path
  elseif model_ext[ext] then
    index.models[name] = index.models[name] or path
  elseif ext == 'ogg' then
    base = base:gsub('%.%d$', '')
    index.sounds[base] = index.sounds[base] or path
  end
end

---@param project luanti-tools.Project
---@return luanti-tools.Index
function M.build(project)
  local own, all = projects.mods(project)
  local index = { items = {}, textures = {}, sounds = {}, models = {}, settings = {}, groups = {}, mods = all, own = own }
  local function add_settings(path)
    for _, setting in ipairs(settings.read(path)) do
      index.settings[setting.name] = index.settings[setting.name] or setting
    end
  end
  local function add_mod(mod)
    util.walk(mod.root, function(path, name)
      if name:match '%.lua$' then
        local scan = scan_file(path, mod.name)
        for item, location in pairs(scan.items) do
          index.items[item] = index.items[item] or { path = path, line = location.line, kind = location.kind }
        end
        for group in pairs(scan.groups) do
          index.groups[group] = true
        end
      else
        media(index, path, name)
      end
    end)
    add_settings(mod.root .. '/settingtypes.txt')
  end
  -- The project's own things win over those of other mods.
  for _, mod in vim.spairs(own) do
    add_mod(mod)
  end
  for name, mod in vim.spairs(all) do
    if not own[name] then add_mod(mod) end
  end
  if project.kind == 'texture_pack' then util.walk(project.root, function(path, name) media(index, path, name) end) end
  if project.kind == 'game' then add_settings(project.root .. '/settingtypes.txt') end
  return index
end

local cache = {}

---The index of a project, at most a few seconds old.
---@param project luanti-tools.Project
---@param fresh? boolean
---@return luanti-tools.Index
function M.get(project, fresh)
  local known = cache[project.root]
  if known and not fresh and vim.uv.now() - known.at < 5000 then return known.index end
  local index = M.build(project)
  cache[project.root] = { index = index, at = vim.uv.now() }
  return index
end

function M.invalidate() cache = {} end

---@param project luanti-tools.Project
---@return luanti-tools.PickItem[]
function M.items_for_picker(project)
  local out = {}
  for name, item in vim.spairs(M.get(project, true).items) do
    out[#out + 1] = { text = name, note = item.kind, path = item.path, line = item.line }
  end
  return out
end

return M
