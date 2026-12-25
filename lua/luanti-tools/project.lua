-- Finds out which game, modpack, mod or texture pack a file belongs to.
local util = require 'luanti-tools.util'

local M = {}

---@class luanti-tools.Package
---@field kind 'game'|'modpack'|'mod'|'texture_pack'
---@field root string
---@field name string
---@field conf string? path of its .conf file

---@class luanti-tools.Project
---@field root string root of the outermost package
---@field kind string kind of the outermost package
---@field name string
---@field packages luanti-tools.Package[] innermost first
---@field mod luanti-tools.Package? the mod the file is in
---@field world string? world the package is in

local conf_files = { { 'game', 'game.conf' }, { 'modpack', 'modpack.conf' }, { 'mod', 'mod.conf' }, { 'texture_pack', 'texture_pack.conf' } }
M.conf_of = { game = 'game.conf', modpack = 'modpack.conf', mod = 'mod.conf', texture_pack = 'texture_pack.conf' }

---Keys of a .conf file: `key = value`, `#` comments and `key = """` blocks.
---@param text string?
---@return table<string, string>
function M.parse_conf(text)
  local out, block = {}, nil
  for line in ((text or '') .. '\n'):gmatch '(.-)\r?\n' do
    if block then
      if vim.trim(line) == '"""' then
        block = nil
      else
        out[block] = out[block] == '' and line or out[block] .. '\n' .. line
      end
    elseif not line:match '^%s*#' then
      local key, value = line:match '^%s*([^=]-)%s*=%s*(.-)%s*$'
      if key and value == '"""' then
        block, out[key] = key, ''
      elseif key then
        out[key] = value
      end
    end
  end
  return out
end

---@param text string?
---@return string[]
function M.split_list(text)
  local out = {}
  for item in (text or ''):gmatch '[^,%s]+' do
    out[#out + 1] = item
  end
  return out
end

---What `dir` is, or nil. A bare init.lua only makes a mod where mods are kept:
---plenty of other Lua projects have one as well.
---@param dir string
---@return string? kind
---@return string? conf
local function kind_of(dir)
  for _, entry in ipairs(conf_files) do
    if util.is_file(dir .. '/' .. entry[2]) then return entry[1], dir .. '/' .. entry[2] end
  end
  if util.is_file(dir .. '/modpack.txt') then return 'modpack' end
  if util.is_file(dir .. '/init.lua') then
    if util.is_file(dir .. '/depends.txt') then return 'mod' end
    local parent = vim.fs.dirname(dir)
    local base = vim.fs.basename(parent)
    if base == 'worldmods' or util.is_file(parent .. '/modpack.conf') or util.is_file(parent .. '/modpack.txt') then return 'mod' end
    if base == 'mods' then
      local above = vim.fs.dirname(parent)
      if util.is_file(above .. '/game.conf') or util.is_dir(above .. '/games') then return 'mod' end
    end
  end
end

---@return luanti-tools.Package?
local function package_at(dir)
  local kind, conf = kind_of(dir)
  if not kind then return nil end
  local name = vim.fs.basename(dir)
  -- A game's `name` is its deprecated title; games are known by their folder.
  if conf and kind ~= 'game' then name = M.parse_conf(util.read(conf)).name or name end
  return { kind = kind, root = dir, name = name, conf = conf }
end

local cache = {}
function M.clear_cache() cache = {} end

---@param path string file or folder
---@return luanti-tools.Project?
function M.find(path)
  local dir = util.is_dir(path) and path or vim.fs.dirname(path)
  if cache[dir] ~= nil then return cache[dir] or nil end
  local packages, world = {}, nil
  local home = vim.uv.os_homedir()
  local at = dir
  while at and at ~= home do
    local package = package_at(at)
    if package then packages[#packages + 1] = package end
    if not world and util.is_file(at .. '/world.mt') then world = at end
    local parent = vim.fs.dirname(at)
    if parent == at then break end
    at = parent
  end
  local project = false
  if #packages > 0 then
    local outer = packages[#packages]
    local mod
    for _, package in ipairs(packages) do
      mod = mod or (package.kind == 'mod' and package or nil)
    end
    project = { root = outer.root, kind = outer.kind, name = outer.name, packages = packages, mod = mod, world = world }
  end
  cache[dir] = project
  return project or nil
end

---@param buf? integer
---@return luanti-tools.Project?
function M.of_buf(buf)
  local path = util.buf_path(buf)
  return path and M.find(path) or nil
end

---The project of the current buffer, or else of the working directory.
---@return luanti-tools.Project?
function M.current() return M.of_buf(0) or M.find(vim.fs.normalize(vim.uv.cwd() or '.')) end

---Mods in a folder: in it, its modpacks and, for a game, its `mods` folder.
---@param dir string
---@param out? table<string, luanti-tools.Package>
---@return table<string, luanti-tools.Package> by name
function M.mods_in(dir, out, depth)
  out, depth = out or {}, depth or 0
  local package = package_at(dir)
  if package and package.kind == 'mod' then
    out[package.name] = out[package.name] or package
    return out
  end
  if depth > 6 then return out end
  local handle = vim.uv.fs_scandir(dir)
  while handle do
    local name, kind = vim.uv.fs_scandir_next(handle)
    if not name then break end
    if name:sub(1, 1) ~= '.' and (kind == 'directory' or (kind ~= 'file' and util.is_dir(dir .. '/' .. name))) then
      local skip = package and package.kind == 'game' and name ~= 'mods'
      if not skip then M.mods_in(dir .. '/' .. name, out, depth + 1) end
    end
  end
  return out
end

---The mods of a project, and those it could depend on: beside it and in `mod_paths`.
---@param project luanti-tools.Project
---@return table<string, luanti-tools.Package> own
---@return table<string, luanti-tools.Package> all
function M.mods(project)
  local own = project.kind ~= 'texture_pack' and M.mods_in(project.root) or {}
  local all = vim.tbl_extend('force', {}, own)
  local function add(dir)
    for name, package in pairs(util.is_dir(dir) and M.mods_in(dir) or {}) do
      all[name] = all[name] or package
    end
  end
  if project.kind == 'mod' or project.kind == 'modpack' then
    local parent = vim.fs.dirname(project.root)
    local base = vim.fs.basename(parent)
    if base == 'mods' or base == 'worldmods' then add(parent) end
  end
  for _, dir in ipairs(require('luanti-tools.config').options.mod_paths) do
    add(vim.fs.normalize(dir))
  end
  return own, all
end

---The highest `min_minetest_version` of a mod and the packages around it.
---@param project luanti-tools.Project
---@return string?
function M.min_version(project)
  local best
  for _, package in ipairs(project.packages) do
    local version = package.conf and M.parse_conf(util.read(package.conf)).min_minetest_version
    if version and version:match '^%d+%.%d+' and (not best or util.compare_versions(version, best) > 0) then best = version end
  end
  return best
end

return M
