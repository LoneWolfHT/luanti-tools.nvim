-- The Lua API docs of several Luanti versions, kept in the plugin's data folder.
local config = require 'luanti-tools.config'
local util = require 'luanti-tools.util'

local M = {}

local raw = 'https://raw.githubusercontent.com/luanti-org/luanti/%s/%s'
local tags = 'https://api.github.com/repos/luanti-org/luanti/tags?per_page=100'
local week = 7 * 24 * 3600

---Files of a version: what we call them, and where they are in Luanti's repository.
---@return {name: string, path: string}[]
local function files_of(version)
  local ext = version:match '^%d' and util.compare_versions(version, '5.8') < 0 and 'txt' or 'md'
  return {
    { name = 'lua_api.md', path = 'doc/lua_api.' .. ext },
    { name = 'texture_packs.md', path = 'doc/texture_packs.' .. ext },
    { name = 'settingtypes.txt', path = 'builtin/settingtypes.txt' },
  }
end

local function age(path)
  local stat = vim.uv.fs_stat(path)
  return stat and os.time() - stat.mtime.sec or math.huge
end

-- Releases -------------------------------------------------------------------

---Known releases since 5.0, newest first, without asking GitHub.
---@return string[]
function M.releases()
  local ok, list = pcall(vim.json.decode, util.read(util.data_dir('docs', 'releases.json')) or '')
  local out, seen = {}, {}
  local function add(name)
    if name:match '^[5-9]%.%d+%.%d+$' and not seen[name] then
      seen[name] = true
      out[#out + 1] = name
    end
  end
  for _, name in ipairs(ok and type(list) == 'table' and list or {}) do
    add(tostring(name))
  end
  for name in vim.fs.dir(util.data_dir 'docs') do
    add(name)
  end
  table.sort(out, function(a, b) return util.compare_versions(a, b) > 0 end)
  return out
end

---Ask GitHub for the releases.
---@param on_done fun(err?: string)
function M.fetch_releases(on_done)
  local tmp = util.data_dir('docs', 'tags.json')
  util.download(tags, tmp, function(err)
    if err then return on_done(err) end
    local ok, list = pcall(vim.json.decode, util.read(tmp) or '')
    vim.uv.fs_unlink(tmp)
    if not ok or type(list) ~= 'table' or #list == 0 then return on_done 'GitHub sent something else than a list of releases' end
    local names = vim.tbl_map(function(tag) return tag.name end, list)
    local wrote, werr = util.write(util.data_dir('docs', 'releases.json'), vim.json.encode(names))
    on_done(not wrote and werr or nil)
  end)
end

-- Which version --------------------------------------------------------------

---What the user asked for: their choice for this project, or the option.
---@param project? luanti-tools.Project
---@return string
function M.wanted(project)
  local chosen = project and (M.state().docs or {})[project.root]
  return chosen or config.options.docs.version
end

local state
function M.state()
  state = state or util.state()
  return state
end

---@param project luanti-tools.Project
---@param version string? nil goes back to the option
function M.choose(project, version)
  util.save_state(function(saved)
    saved.docs = saved.docs or {}
    saved.docs[project.root] = version
  end)
  state = nil
end

---Folder with the docs that belong to the Luanti in `run.bin`.
---@return string?
function M.local_root()
  local bin = require('luanti-tools.run').find_bin()
  if not bin then return nil end
  local prefix = vim.fs.dirname(vim.fs.dirname(vim.uv.fs_realpath(bin) or bin))
  return util.is_file(prefix .. '/doc/lua_api.md') and prefix or nil
end

---The version to use, where 'latest' becomes the newest release that is known.
---@param project? luanti-tools.Project
---@return string? version nil when 'latest' is not known yet
function M.version(project)
  local wanted = M.wanted(project)
  if wanted ~= 'latest' then return wanted end
  return M.releases()[1]
end

---@param version string
---@param name string `lua_api.md`, `texture_packs.md` or `settingtypes.txt`
---@return string
function M.path(version, name)
  if version == 'local' then
    local root = M.local_root() or '/nonexistent'
    return root .. (name == 'settingtypes.txt' and '/builtin/' or '/doc/') .. name
  end
  return util.data_dir('docs', version, name)
end

function M.has(version) return util.is_file(M.path(version, 'lua_api.md')) end

-- Downloading ----------------------------------------------------------------

local waiting = {}

---@param version string
---@param on_done fun(err?: string)
function M.download(version, on_done)
  if version == 'local' then
    return on_done(not M.has 'local' and 'no docs next to `run.bin`' or nil)
  end
  if waiting[version] then
    table.insert(waiting[version], on_done)
    return
  end
  waiting[version] = { on_done }
  local files = files_of(version)
  local left, failed = #files, nil
  for _, file in ipairs(files) do
    util.download(raw:format(version, file.path), util.data_dir('docs', version, file.name), function(err)
      -- Only the API docs are essential.
      if err and file.name == 'lua_api.md' then failed = err end
      left = left - 1
      if left > 0 then return end
      local callbacks = waiting[version]
      waiting[version] = nil
      for _, callback in ipairs(callbacks) do
        callback(failed)
      end
    end)
  end
end

---Make sure the docs of a project's version are there, then call `on_done`.
---Runs it right away when they are. Without `force`, downloads only if allowed.
---@param project? luanti-tools.Project
---@param on_done fun(version?: string, err?: string)
---@param force? boolean
function M.ensure(project, on_done, force)
  local allowed = force or config.options.docs.auto_download
  local wanted = M.wanted(project)

  local function fetch(version)
    if not version then return on_done(nil, 'no known release') end
    if M.has(version) then return on_done(version) end
    if not allowed or version == 'local' then return on_done(nil, ('no docs for %s'):format(version)) end
    if not waiting[version] then util.notify(('downloading the docs of %s'):format(version)) end
    M.download(version, function(err) on_done(not err and version or nil, err and ('cannot download the docs of %s: %s'):format(version, err)) end)
  end

  if wanted == 'latest' and allowed and age(util.data_dir('docs', 'releases.json')) > week then
    local known = M.releases()[1]
    -- Go on with what is there, and use a new release the next time.
    if known and M.has(known) then
      M.fetch_releases(function() end)
      return on_done(known)
    end
    return M.fetch_releases(function(err)
      local version = M.releases()[1]
      if not version then return on_done(nil, 'cannot get the list of releases: ' .. tostring(err)) end
      fetch(version)
    end)
  end
  fetch(M.version(project))
end

-- Reading --------------------------------------------------------------------

local parsed = {}

---The parsed docs of a version that is on disk.
---@param version? string
---@return luanti-tools.ApiDoc?
function M.get(version)
  if not version then return nil end
  local path = M.path(version, 'lua_api.md')
  local stat = vim.uv.fs_stat(path)
  if not stat then return nil end
  local known = parsed[version]
  if known and known.mtime == stat.mtime.sec and known.size == stat.size then return known.doc end
  local text = util.read(path)
  if not text then return nil end
  local doc = require('luanti-tools.apidoc').parse(text)
  local packs = util.read(M.path(version, 'texture_packs.md'))
  for _, entry in ipairs(packs and require('luanti-tools.apidoc').parse(packs).entries or {}) do
    if entry.kind == 'section' then
      entry.file = 'texture_packs.md'
      entry.section = 'Texture packs'
      doc.entries[#doc.entries + 1] = entry
    end
  end
  parsed[version] = { doc = doc, mtime = stat.mtime.sec, size = stat.size }
  return doc
end

---The docs for a project if they are there; newer or older ones are better than none.
---@param project? luanti-tools.Project
---@return luanti-tools.ApiDoc? doc
---@return string? version
function M.peek(project)
  local version = M.version(project)
  if version and M.has(version) then return M.get(version), version end
  for _, release in ipairs(M.releases()) do
    if M.has(release) then return M.get(release), release end
  end
end

-- Showing --------------------------------------------------------------------

---Open the docs at an entry, in the window that shows docs if there is one.
---@param version string
---@param entry luanti-tools.DocEntry
function M.open(version, entry)
  local path = M.path(version, entry.file or 'lua_api.md')
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.w[win].luanti_docs then
      vim.api.nvim_set_current_win(win)
      break
    end
  end
  if vim.w.luanti_docs then
    vim.cmd('keepalt view ' .. vim.fn.fnameescape(path))
  else
    vim.cmd('keepalt sview ' .. vim.fn.fnameescape(path))
    vim.w.luanti_docs = true
  end
  vim.bo.modifiable = false
  vim.bo.bufhidden = 'hide'
  vim.bo.filetype = 'markdown'
  vim.wo[0][0].conceallevel = 0
  vim.wo[0][0].winbar = (' Luanti %s docs'):format(version)
  vim.api.nvim_win_set_cursor(0, { math.min(entry.line, vim.api.nvim_buf_line_count(0)), 0 })
  vim.cmd 'normal! zt'
end

local function label(entry)
  if entry.kind == 'section' then return '§ ' .. entry.name:gsub('`', '') end
  if entry.kind == 'method' then return entry.name:match '^(.-):' .. ':' .. entry.sig end
  return entry.sig
end

---Entries for a name as it stands in code: `minetest.get_node`, `player:get_pos`,
---`get_pos`, `label` in a formspec or `colorize` in a texture.
---@param doc luanti-tools.ApiDoc
---@param name string
---@return luanti-tools.DocEntry[]
function M.find(doc, name)
  name = name:gsub('^minetest%.', 'core.'):gsub('^[.:]+', ''):gsub('[.:]+$', '')
  if name == '' then return {} end
  if doc.all[name] then return doc.all[name] end
  local out = {}
  local method = name:match '[.:]([%w_]+)$' or name
  for _, entry in ipairs(doc.entries) do
    if entry.kind == 'method' and entry.name:match ':(.+)$' == method then out[#out + 1] = entry end
  end
  if #out == 0 and doc.all['core.' .. method] then return doc.all['core.' .. method] end
  if #out == 0 then
    -- Something like `NodeDef` or a callback: look for it in the definition tables.
    for _, entry in ipairs(doc.entries) do
      if entry.kind == 'section' and entry.text:match('\n%s+' .. vim.pesc(method) .. '%s*=') then out[#out + 1] = entry end
    end
  end
  return out
end

---The name around the cursor, with its dots and colons.
local function name_at_cursor()
  local line, col = vim.api.nvim_get_current_line(), vim.api.nvim_win_get_cursor(0)[2] + 1
  local from = 1
  while true do
    local s, e = line:find('[%w_][%w_.:]*', from)
    if not s then return nil end
    if s <= col and col <= e then
      -- `a.b.c` with the cursor on `b` means `a.b`.
      local rest = line:sub(col, e):match '^[%w_]*'
      return line:sub(s, col - 1) .. rest
    end
    from = e + 1
  end
end

---@param title string
---@param entries luanti-tools.DocEntry[]
local function pick(version, title, entries, query)
  require('luanti-tools.picker').pick({
    title = title,
    query = query,
    items = vim.tbl_map(function(entry)
      return { text = label(entry), note = entry.section, path = M.path(version, entry.file or 'lua_api.md'), line = entry.line, entry = entry }
    end, entries),
    filetype = 'markdown',
  }, function(item) M.open(version, item.entry) end)
end

local function with_docs(on_ready)
  local project = require('luanti-tools.project').current()
  M.ensure(project, function(version, err)
    if not version then return util.err(err or 'no docs') end
    on_ready(version, assert(M.get(version)))
  end, true)
end

---Search everything in the docs.
---@param query? string
function M.search(query)
  with_docs(function(version, doc) pick(version, 'Luanti ' .. version .. ' docs', doc.entries, query) end)
end

---Show the docs of a name, by default the one under the cursor.
---@param name? string
function M.lookup(name)
  name = name or name_at_cursor()
  if not name then return M.search() end
  with_docs(function(version, doc)
    local found = M.find(doc, name)
    if #found == 1 then return M.open(version, found[1]) end
    if #found > 1 then return pick(version, name .. ' in the Luanti ' .. version .. ' docs', found) end
    M.search(name:match '[%w_]+$')
  end)
end

---Choose the docs version of the current project.
---@param version? string
function M.select_version(version)
  local project = require('luanti-tools.project').current()
  if not project then return util.warn 'not in a Luanti project' end
  local function use(choice)
    local previous = (M.state().docs or {})[project.root]
    M.choose(project, choice ~= 'default' and choice or nil)
    M.ensure(project, function(found, err)
      if not found then
        M.choose(project, previous)
        return util.err(err or 'no docs')
      end
      util.notify(('%s uses the docs and types of %s'):format(project.name, found))
      require('luanti-tools.lua_ls').refresh()
    end, true)
  end
  if version then return use(version) end
  M.fetch_releases(function(err)
    if err then util.warn('showing the known releases only: ' .. err) end
    local choices = { 'default', 'latest', 'master' }
    if M.local_root() then choices[#choices + 1] = 'local' end
    vim.list_extend(choices, M.releases())
    local min = require('luanti-tools.project').min_version(project)
    vim.ui.select(choices, {
      prompt = ('Docs and types for %s%s'):format(project.name, min and (' (needs %s or newer)'):format(min) or ''),
      format_item = function(item)
        if item == 'default' then return ('default (%s)'):format(config.options.docs.version) end
        if item == 'local' then return 'local (next to run.bin)' end
        return item
      end,
    }, function(choice)
      if choice then use(choice) end
    end)
  end)
end

---Download the docs of the current version again.
function M.update()
  local project = require('luanti-tools.project').current()
  M.fetch_releases(function(err)
    if err then util.warn('cannot get the list of releases: ' .. err) end
    local version = M.version(project)
    if not version then return util.err 'no known release' end
    M.download(version, function(failed)
      if failed then return util.err(('cannot download the docs of %s: %s'):format(version, failed)) end
      util.notify(('the docs of %s are up to date'):format(version))
      require('luanti-tools.lua_ls').refresh()
    end)
  end)
end

return M
