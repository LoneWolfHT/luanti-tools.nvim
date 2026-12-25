-- Gives lua_ls the type definitions of the project's Luanti version, and the code
-- of mods it depends on. Projects with a .luarc.json are left alone.
local config = require 'luanti-tools.config'
local docs = require 'luanti-tools.docs'
local projects = require 'luanti-tools.project'
local util = require 'luanti-tools.util'

local M = {}

---@type table<integer, {project: luanti-tools.Project, added: string[]}> by client id
local clients = {}

---Folders of mods that the project depends on, but that lua_ls does not see.
---@param project luanti-tools.Project
---@param root? string root of the client
---@return string[]
local function dependencies(project, root)
  local own, all = projects.mods(project)
  local out, seen = {}, {}
  for _, mod in pairs(own) do
    local conf = mod.conf and projects.parse_conf(util.read(mod.conf)) or {}
    local names = projects.split_list((conf.depends or '') .. ',' .. (conf.optional_depends or ''))
    for _, name in ipairs(names) do
      local found = all[name]
      if found and not own[name] and not seen[name] and not (root and util.is_under(found.root, root)) then
        seen[name] = true
        out[#out + 1] = found.root
      end
    end
  end
  table.sort(out)
  return out
end

---@param client vim.lsp.Client
---@param project luanti-tools.Project
---@param types string
local function apply(client, project, types)
  local settings = client.config.settings or {}
  client.config.settings = settings
  client.settings = settings
  local lua = settings.Lua or {}
  local workspace = lua.workspace or {}

  -- Neovim's own Lua files are for writing plugins: here they only cost time and
  -- offer `vim`. Folders others have added stay.
  local drop = {}
  for _, dir in ipairs(vim.api.nvim_get_runtime_file('', true)) do
    drop[dir] = true
  end
  for _, dir in ipairs((clients[client.id] or {}).added or {}) do
    drop[dir] = true
  end
  local library = {}
  for _, dir in ipairs(vim.islist(workspace.library or {}) and workspace.library or {}) do
    if not drop[dir] then library[#library + 1] = dir end
  end
  local added = { types }
  vim.list_extend(added, dependencies(project, client.root_dir))
  vim.list_extend(library, added)

  local before = vim.deepcopy(settings)
  settings.Lua = vim.tbl_deep_extend('force', lua, {
    runtime = { version = 'LuaJIT' },
    workspace = { checkThirdParty = false },
  }, config.options.lua_ls.settings or {})
  settings.Lua.workspace.library = library
  clients[client.id] = { project = project, added = added }
  if not vim.deep_equal(before, settings) then client:notify('workspace/didChangeConfiguration', { settings = settings }) end
end

local function has_luarc(dir) return dir and (util.is_file(dir .. '/.luarc.json') or util.is_file(dir .. '/.luarc.jsonc')) end

---@param client vim.lsp.Client
---@param project luanti-tools.Project
local function update(client, project)
  if has_luarc(client.root_dir) then return end
  docs.ensure(project, function(version, err)
    if client:is_stopped() then return end
    if not version then
      if config.options.docs.auto_download then util.warn(err or 'no docs') end
      return
    end
    local text = util.read(docs.path(version, 'lua_api.md'))
    if not text then return util.warn('cannot read the docs of ' .. version) end
    local types, terr = require('luanti-tools.types').ensure(version, text)
    if not types then return util.warn('cannot write type definitions: ' .. tostring(terr)) end
    apply(client, project, types)
  end)
end

---Folder with the type definitions a client uses, for `:checkhealth`.
function M.active()
  local out = {}
  for id, entry in pairs(clients) do
    if vim.lsp.get_client_by_id(id) then out[entry.project.root] = entry.added end
  end
  return out
end

---Update all clients, after the docs version of a project changed.
function M.refresh()
  if not config.options.lua_ls.enable then return end
  for id, entry in pairs(clients) do
    local client = vim.lsp.get_client_by_id(id)
    if client then
      update(client, entry.project)
    else
      clients[id] = nil
    end
  end
end

function M.setup()
  if not config.options.lua_ls.enable then return end
  -- Without this, a mod that is not in a git repository has no root, and lua_ls
  -- only knows its open files.
  local ok, existing = pcall(function() return vim.lsp.config.lua_ls end)
  local markers = ok and existing and existing.root_markers
  if markers and not vim.tbl_contains(markers, 'mod.conf') then
    vim.lsp.config('lua_ls', { root_markers = vim.list_extend(vim.deepcopy(markers), { 'game.conf', 'modpack.conf', 'mod.conf' }) })
  end

  vim.api.nvim_create_autocmd('LspAttach', {
    group = vim.api.nvim_create_augroup('luanti-tools-lua_ls', { clear = true }),
    callback = function(args)
      local client = vim.lsp.get_client_by_id(args.data.client_id)
      if not client or client.name ~= 'lua_ls' or clients[client.id] then return end
      local project = projects.of_buf(args.buf)
      if project then update(client, project) end
    end,
  })
end

return M
