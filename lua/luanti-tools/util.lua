local M = {}

---@param msg string
---@param level? integer
function M.notify(msg, level) vim.notify('Luanti: ' .. msg, level or vim.log.levels.INFO, { title = 'luanti-tools' }) end

function M.warn(msg) M.notify(msg, vim.log.levels.WARN) end

function M.err(msg) M.notify(msg, vim.log.levels.ERROR) end

---Whole file as a string, or nil when it cannot be read.
---@param path string
---@return string?
function M.read(path)
  local fd = vim.uv.fs_open(path, 'r', 420)
  if not fd then return nil end
  local stat = vim.uv.fs_fstat(fd)
  local data = stat and stat.type ~= 'directory' and vim.uv.fs_read(fd, stat.size, 0) or nil
  vim.uv.fs_close(fd)
  return data
end

---Write through a temporary file, so readers never see half a file.
---@param path string
---@param data string
---@return boolean ok
---@return string? err
function M.write(path, data)
  vim.fn.mkdir(vim.fs.dirname(path), 'p')
  local tmp = ('%s.%d.tmp'):format(path, vim.uv.hrtime())
  local fd, err = vim.uv.fs_open(tmp, 'w', 420)
  if not fd then return false, err end
  local written, werr = vim.uv.fs_write(fd, data, 0)
  vim.uv.fs_close(fd)
  if written ~= #data then
    vim.uv.fs_unlink(tmp)
    return false, werr or 'short write'
  end
  local ok, rerr = vim.uv.fs_rename(tmp, path)
  if not ok then
    vim.uv.fs_unlink(tmp)
    return false, rerr
  end
  return true
end

function M.is_file(path)
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and stat.type == 'file'
end

function M.is_dir(path)
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and stat.type == 'directory'
end

---@param path string
---@param base string
function M.is_under(path, base) return path == base or path:sub(1, #base + 1) == base .. '/' end

---`path` relative to `base`, or `path` itself when it is somewhere else.
function M.relative(path, base) return path ~= base and M.is_under(path, base) and path:sub(#base + 2) or path end

---The file of a buffer as an absolute path, or nil for buffers that are not files.
---@param buf? integer
---@return string?
function M.buf_path(buf)
  buf = (not buf or buf == 0) and vim.api.nvim_get_current_buf() or buf
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= '' then return nil end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' or name:match '^%w[%w+.-]+://' then return nil end
  return vim.fs.normalize(vim.fs.abspath(name))
end

---Files below `dir`, skipping hidden entries. `visit(path, name)` is called for
---each file; `enter(path, name)` may return false to skip a directory.
---@param dir string
---@param visit fun(path: string, name: string)
---@param enter? fun(path: string, name: string): boolean?
---@param depth? integer
function M.walk(dir, visit, enter, depth)
  depth = depth or 0
  if depth > 16 then return end
  local handle = vim.uv.fs_scandir(dir)
  if not handle then return end
  while true do
    local name, kind = vim.uv.fs_scandir_next(handle)
    if not name then break end
    if name:sub(1, 1) ~= '.' then
      local path = dir .. '/' .. name
      if kind == 'link' or kind == 'unknown' or not kind then
        local stat = vim.uv.fs_stat(path)
        kind = stat and stat.type
      end
      if kind == 'directory' then
        if not enter or enter(path, name) ~= false then M.walk(path, visit, enter, depth + 1) end
      elseif kind == 'file' then
        visit(path, name)
      end
    end
  end
end

---Call `fn` once, `ms` after the last call for the same `key`.
local timers = {}
function M.debounce(key, ms, fn)
  if timers[key] then timers[key]:stop() end
  local timer = timers[key] or assert(vim.uv.new_timer())
  timers[key] = timer
  timer:start(ms, 0, function()
    timer:stop()
    timer:close()
    if timers[key] == timer then timers[key] = nil end
    vim.schedule(fn)
  end)
end

---Run a command. `on_done` runs on the main loop, also when it cannot be started.
---@param cmd string[]
---@param opts vim.SystemOpts
---@param on_done fun(result: vim.SystemCompleted)
---@return vim.SystemObj?
function M.system(cmd, opts, on_done)
  local ok, proc = pcall(vim.system, cmd, opts, vim.schedule_wrap(on_done))
  if ok then return proc end
  vim.schedule(function() on_done { code = 127, signal = 0, stdout = '', stderr = tostring(proc) } end)
end

---Download `url` to `path`. Only a complete file ends up there.
---@param url string
---@param path string
---@param on_done fun(err?: string)
function M.download(url, path, on_done)
  vim.fn.mkdir(vim.fs.dirname(path), 'p')
  local tmp = ('%s.%d.part'):format(path, vim.uv.hrtime())
  M.system({ 'curl', '-fsSL', '--max-time', '120', '-A', 'luanti-tools.nvim', '-o', tmp, url }, { text = true }, function(res)
    if res.code ~= 0 then
      vim.uv.fs_unlink(tmp)
      return on_done(vim.trim(res.stderr or '') ~= '' and vim.trim(res.stderr) or ('curl exited with %d'):format(res.code))
    end
    local ok, err = vim.uv.fs_rename(tmp, path)
    on_done(not ok and err or nil)
  end)
end

function M.data_dir(...) return vim.fs.joinpath(vim.fn.stdpath 'data', 'luanti-tools', ...) end

---Settings that outlive a session, such as the docs version of each project.
local state_file = function() return vim.fs.joinpath(vim.fn.stdpath 'state', 'luanti-tools.json') end
function M.state()
  local data = M.read(state_file())
  local ok, decoded = pcall(vim.json.decode, data or '{}')
  return ok and type(decoded) == 'table' and decoded or {}
end

function M.save_state(change)
  local state = M.state()
  change(state)
  local ok, err = M.write(state_file(), vim.json.encode(state))
  if not ok then M.warn('cannot save ' .. state_file() .. ': ' .. tostring(err)) end
end

---Tell Neovim about files changed on disk. Buffers with unsaved changes are left alone.
function M.checktime() vim.cmd 'silent! checktime' end

---Compare versions such as `5.9` and `5.10.1`. Returns -1, 0 or 1.
function M.compare_versions(a, b)
  local function parts(v)
    local out = {}
    for n in tostring(v):gmatch '%d+' do
      out[#out + 1] = tonumber(n)
    end
    return out
  end
  local x, y = parts(a), parts(b)
  for i = 1, math.max(#x, #y) do
    local p, q = x[i] or 0, y[i] or 0
    if p ~= q then return p < q and -1 or 1 end
  end
  return 0
end

return M
