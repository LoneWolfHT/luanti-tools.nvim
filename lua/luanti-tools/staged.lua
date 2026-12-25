-- Runs Flint commands that change files on a copy of the project, shows what they
-- did as a diff, and changes the real files only when told to.
local flint = require 'luanti-tools.flint'
local projects = require 'luanti-tools.project'
local util = require 'luanti-tools.util'

local M = {}

---@class luanti-tools.Change
---@field path string relative to the project
---@field old? string
---@field new? string

local function same(a, b) return a and b and a.size == b.size and a.mtime.sec == b.mtime.sec and a.mtime.nsec == b.mtime.nsec end

---A repository without its history: enough for .gitignore and the address of `origin`.
local function copy_git(from, to)
  local git = from .. '/.git'
  local stat = vim.uv.fs_stat(git)
  if not stat then return end
  if stat.type == 'file' then
    local target = (util.read(git) or ''):match 'gitdir: ([^\n]+)'
    if not target then return end
    git = vim.fs.normalize(target:sub(1, 1) == '/' and target or from .. '/' .. target)
  end
  vim.fn.mkdir(to .. '/.git/objects', 'p')
  vim.fn.mkdir(to .. '/.git/refs', 'p')
  util.write(to .. '/.git/HEAD', 'ref: refs/heads/master\n')
  util.write(to .. '/.git/config', util.read(git .. '/config') or '')
end

---@param root string
---@param copy string
---@return table<string, {original: uv.fs_stat.result, copy: uv.fs_stat.result}>
local function copy_project(root, copy)
  local files, seen = {}, {}
  local function add(relative)
    local stat = vim.uv.fs_stat(root .. '/' .. relative)
    if not stat then return end
    assert(vim.uv.fs_copyfile(root .. '/' .. relative, copy .. '/' .. relative, { ficlone = true }))
    files[relative] = { original = stat, copy = assert(vim.uv.fs_stat(copy .. '/' .. relative)) }
  end
  local function visit(relative, depth)
    local dir = relative == '' and root or root .. '/' .. relative
    local real = vim.uv.fs_realpath(dir)
    if not real or seen[real] or depth > 16 then return end
    seen[real] = true
    vim.fn.mkdir(relative == '' and copy or copy .. '/' .. relative, 'p')
    copy_git(dir, relative == '' and copy or copy .. '/' .. relative)
    for name in vim.fs.dir(dir) do
      local path = relative == '' and name or relative .. '/' .. name
      local stat = vim.uv.fs_stat(root .. '/' .. path)
      if stat and stat.type == 'file' then
        add(path)
      elseif stat and stat.type == 'directory' and name:sub(1, 1) ~= '.' then
        visit(path, depth + 1)
      end
    end
  end
  visit('', 0)
  return files
end

---@return luanti-tools.Change[]
local function changes(root, copy, files)
  local out, present = {}, {}
  local function visit(relative)
    for name, kind in vim.fs.dir(relative == '' and copy or copy .. '/' .. relative) do
      local path = relative == '' and name or relative .. '/' .. name
      if kind == 'directory' then
        if name ~= '.git' then visit(path) end
      elseif kind == 'file' then
        present[path] = true
        if not files[path] or not same(files[path].copy, vim.uv.fs_stat(copy .. '/' .. path)) then
          local old, new = files[path] and util.read(root .. '/' .. path) or nil, util.read(copy .. '/' .. path)
          if old ~= new then out[#out + 1] = { path = path, old = old, new = new } end
        end
      end
    end
  end
  visit ''
  for path in pairs(files) do
    if not present[path] then out[#out + 1] = { path = path, old = util.read(root .. '/' .. path) } end
  end
  table.sort(out, function(a, b) return a.path < b.path end)
  return out
end

---@param change luanti-tools.Change
---@return string[]
local function render(change)
  local head = { ('diff --git a/%s b/%s'):format(change.path, change.path) }
  if not change.old then head[#head + 1] = 'new file' end
  if not change.new then head[#head + 1] = 'deleted file' end
  if (change.old or ''):find '%z' or (change.new or ''):find '%z' then
    head[#head + 1] = 'Binary files differ'
    return head
  end
  head[#head + 1] = '--- ' .. (change.old and 'a/' .. change.path or '/dev/null')
  head[#head + 1] = '+++ ' .. (change.new and 'b/' .. change.path or '/dev/null')
  local diff = vim.text.diff(change.old or '', change.new or '', { ctxlen = 3 }) --[[@as string]]
  return vim.list_extend(head, vim.split(diff:gsub('\n$', ''), '\n', { plain = true }))
end

---Make one change to the real files, unless they are not what they were.
---@return string? err
local function apply(root, change, files)
  local path = root .. '/' .. change.path
  local target = vim.uv.fs_realpath(path) or path
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].modified and util.buf_path(buf) == path then return 'it has unsaved changes' end
  end
  local stat = vim.uv.fs_stat(path)
  if change.old and not same(files[change.path].original, stat) then return 'it changed on disk meanwhile' end
  if not change.old and stat then return 'it exists now' end
  if not change.new then
    local ok, err = vim.uv.fs_unlink(path)
    return not ok and err or nil
  end
  local ok, err = util.write(target, change.new)
  if ok and stat then vim.uv.fs_chmod(target, stat.mode % 4096) end
  return not ok and err or nil
end

---@param title string
---@param root string
---@param list luanti-tools.Change[]
---@param files table
---@param cleanup fun()
local function preview(title, root, list, files, cleanup)
  vim.cmd 'botright new'
  local buf = vim.api.nvim_get_current_buf()
  vim.bo[buf].buftype = 'nofile'
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].swapfile = false
  vim.bo[buf].undolevels = -1
  pcall(vim.api.nvim_buf_set_name, buf, ('luanti-tools://%s'):format(title))
  vim.wo[0][0].winbar = (' %s: %s   a apply all · <CR> apply the file under the cursor · q close'):format(title, vim.fn.fnamemodify(root, ':~'))

  local starts = {}
  local function draw()
    local lines = {}
    starts = {}
    for _, change in ipairs(list) do
      starts[#starts + 1] = #lines + 1
      vim.list_extend(lines, render(change))
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
  end
  draw()
  vim.bo[buf].filetype = 'diff'

  local function apply_all(chosen)
    local failed, count = {}, 0
    for _, change in ipairs(chosen) do
      local err = apply(root, change, files)
      if err then
        failed[#failed + 1] = ('%s: %s'):format(change.path, err)
      else
        count = count + 1
        list = vim.tbl_filter(function(other) return other ~= change end, list)
      end
    end
    projects.clear_cache()
    if #failed > 0 then util.warn('not changed:\n' .. table.concat(failed, '\n')) end
    if count > 0 then util.notify(('changed %d file%s'):format(count, count == 1 and '' or 's')) end
    if #list == 0 then
      vim.api.nvim_buf_delete(buf, { force = true })
    else
      draw()
    end
    util.checktime()
    flint.lint_open_buffers()
  end
  local function at_cursor()
    local line, found = vim.api.nvim_win_get_cursor(0)[1], nil
    for i, start in ipairs(starts) do
      if start <= line then found = i end
    end
    return list[found]
  end
  vim.keymap.set('n', 'a', function() apply_all(vim.list_slice(list)) end, { buffer = buf, nowait = true, desc = 'Apply all changes' })
  vim.keymap.set('n', '<CR>', function() apply_all { at_cursor() } end, { buffer = buf, desc = 'Apply the changes to this file' })
  vim.keymap.set('n', 'q', function() vim.api.nvim_buf_delete(buf, { force = true }) end, { buffer = buf, nowait = true, desc = 'Close' })
  vim.api.nvim_create_autocmd('BufWipeout', { buffer = buf, once = true, callback = cleanup })
end

---@param args string[] Flint's arguments
---@param opts {whole?: boolean} the whole project instead of the mod of the current file
---@param on_preview? fun()
function M.run(args, opts, on_preview)
  local project = projects.current()
  if not project then return util.warn 'not in a Luanti project' end
  if not flint.find_bin() then return util.warn 'flint is not installed: `:Luanti install-flint` downloads it' end
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local path = vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].modified and util.buf_path(buf)
    if path and util.is_under(path, project.root) then return util.warn(('save %s first'):format(util.relative(path, project.root))) end
  end

  local root = project.root
  local scope = not opts.whole and project.mod and project.mod.root or root
  local copy = util.data_dir('tmp', 'staged-' .. vim.uv.hrtime())
  local leaving
  local function cleanup()
    vim.fn.delete(copy, 'rf')
    if leaving then pcall(vim.api.nvim_del_autocmd, leaving) end
    leaving = nil
  end
  leaving = vim.api.nvim_create_autocmd('VimLeavePre', { callback = function() vim.fn.delete(copy, 'rf') end })
  local ok, files = pcall(copy_project, root, copy)
  if not ok then
    cleanup()
    return util.err('cannot copy the project: ' .. tostring(files))
  end
  local where = scope == root and copy or copy .. '/' .. util.relative(scope, root)
  flint.run(args, { path = where }, function(res)
    local list = changes(root, copy, files)
    local message = vim.trim((res.stderr or '') .. '\n' .. (res.stdout or ''))
    if #list == 0 then
      cleanup()
      -- `lint --write` also exits with 1 when lints are left that it cannot fix.
      if res.code ~= 0 and args[1] ~= 'modernize' then return util.err(('flint %s: %s'):format(args[1], message:gsub(vim.pesc(copy) .. '/', ''))) end
      return util.notify(('flint %s has nothing to change'):format(args[1]))
    end
    preview('flint ' .. table.concat(args, ' '), root, list, files, cleanup)
    if on_preview then on_preview() end
  end)
end

return M
