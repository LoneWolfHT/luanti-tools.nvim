-- Runs Flint, Luanti's developer tool: https://docs.luanti.org/for-creators/flint/
local config = require 'luanti-tools.config'
local projects = require 'luanti-tools.project'
local util = require 'luanti-tools.util'

local M = {}

M.ns = vim.api.nvim_create_namespace 'luanti-tools-flint'

local release = 'https://github.com/luanti-org/flint/releases/download/dev/'

-- Finding and installing -----------------------------------------------------

---@return string?
function M.find_bin()
  local bin = config.options.flint.bin
  if bin then
    bin = vim.fs.normalize(bin)
    return vim.fn.executable(bin) == 1 and bin or nil
  end
  if vim.fn.executable 'flint' == 1 then return vim.fn.exepath 'flint' end
  local own = util.data_dir('bin', 'flint')
  return vim.fn.executable(own) == 1 and own or nil
end

local function platform()
  local uname = vim.uv.os_uname()
  local arch = ({ x86_64 = 'x86_64', aarch64 = 'aarch64', arm64 = 'aarch64' })[uname.machine]
  local system = ({ Linux = 'unknown-linux-musl', Darwin = 'apple-darwin' })[uname.sysname]
  return arch and system and ('flint-%s-%s'):format(arch, system) or nil
end

---Download Flint's current build, check it and put it in the plugin's data folder.
---@param on_done? fun(err?: string)
function M.install(on_done)
  local function finish(err)
    if err then
      util.err('cannot install flint: ' .. err)
    else
      util.notify('installed flint in ' .. util.data_dir('bin', 'flint'))
      M.lint_open_buffers()
    end
    if on_done then on_done(err) end
  end
  local name = platform()
  if not name then return finish 'there is no build for this system, put one on your PATH' end
  local hasher = vim.fn.executable 'sha256sum' == 1 and { 'sha256sum' } or { 'shasum', '-a', '256' }
  local dir = util.data_dir('tmp', 'flint-' .. vim.uv.hrtime())
  local archive = dir .. '/' .. name .. '.tar.xz'
  local function cleanup(err)
    vim.fn.delete(dir, 'rf')
    finish(err)
  end
  util.notify 'downloading flint'
  util.download(release .. 'SHA256SUMS', dir .. '/SHA256SUMS', function(err)
    if err then return cleanup(err) end
    util.download(release .. name .. '.tar.xz', archive, function(derr)
      if derr then return cleanup(derr) end
      util.system(vim.list_extend(hasher, { archive }), { text = true }, function(res)
        local actual = res.code == 0 and res.stdout:match '^\\?(%x+)' or nil
        local expected
        for line in (util.read(dir .. '/SHA256SUMS') or ''):gmatch '[^\n]+' do
          local sum, file = line:match '^(%x+)%s+%*?(.-)%s*$'
          if file and vim.fs.basename(file) == name .. '.tar.xz' then expected = sum end
        end
        if not actual or not expected or #expected ~= 64 or actual:lower() ~= expected:lower() then return cleanup 'the checksum is wrong' end
        util.system({ 'tar', '-xJf', archive, '-C', dir }, { text = true }, function(tar)
          local binary = ('%s/%s/flint'):format(dir, name)
          if tar.code ~= 0 or not util.is_file(binary) then return cleanup('cannot unpack it: ' .. vim.trim(tar.stderr or '')) end
          vim.fn.mkdir(util.data_dir 'bin', 'p')
          vim.uv.fs_chmod(binary, 493)
          -- A rename works while an older build is still running.
          local ok, rerr = vim.uv.fs_rename(binary, util.data_dir('bin', 'flint'))
          cleanup(not ok and rerr or nil)
        end)
      end)
    end)
  end)
end

-- Running --------------------------------------------------------------------

---@param args string[]
---@param opts {path?: string, env?: table<string, string>}
---@param on_done fun(result: vim.SystemCompleted)
---@return boolean started
function M.run(args, opts, on_done)
  local bin = M.find_bin()
  if not bin then
    util.warn 'flint is not installed: `:Luanti install-flint` downloads it'
    return false
  end
  local cmd = { bin }
  if opts.path then vim.list_extend(cmd, { '--path', opts.path }) end
  vim.list_extend(cmd, args)
  util.system(cmd, { text = true, env = opts.env, cwd = opts.path, timeout = 120000 }, on_done)
  return true
end

---The folder to run Flint in for a file: the nearest package with a flint.toml,
---as Flint reads no other; or else the mod, which also finds missing dependencies.
---@param project luanti-tools.Project
---@return string
function M.root_for(project)
  for _, package in ipairs(project.packages) do
    if util.is_file(package.root .. '/flint.toml') then return package.root end
  end
  return project.mod and project.mod.root or project.packages[1].root
end

-- Linting --------------------------------------------------------------------

---@class luanti-tools.Lint
---@field path string
---@field line integer 1-based
---@field end_line integer 1-based
---@field col? integer 1-based, in characters
---@field end_col? integer 1-based, in characters, exclusive
---@field level 'error'|'warning'|'notice'
---@field code string
---@field message string
---@field fixable boolean

local function unescape(text) return (text:gsub('%%(%x%x)', function(hex) return string.char(tonumber(hex, 16)) end)) end

---Read the lines Flint prints for GitHub Actions; it has no other output for programs.
---@param output string
---@param root string the folder Flint ran in
---@return luanti-tools.Lint[]
function M.parse(output, root)
  local out = {}
  for line in (output .. '\n'):gmatch '(.-)\r?\n' do
    local level, properties, message = line:match '^::(%l+) (.-)::(.*)$'
    if level then
      local at = {}
      for key, value in (properties .. ','):gmatch '(%w+)=(.-),' do
        at[key] = unescape(value)
      end
      message = unescape(message)
      local fixed, count = message:gsub('\n?fixable with `flint lint %-%-write`', '')
      if at.file then
        out[#out + 1] = {
          path = vim.fs.normalize(at.file:sub(1, 1) == '/' and at.file or root .. '/' .. at.file),
          line = tonumber(at.line) or 1,
          end_line = tonumber(at.endLine) or tonumber(at.line) or 1,
          col = tonumber(at.col),
          end_col = tonumber(at.endColumn),
          level = level,
          code = at.title or '',
          message = vim.trim(fixed),
          fixable = count > 0,
        }
      end
    end
  end
  return out
end

local levels = { error = vim.diagnostic.severity.ERROR, warning = vim.diagnostic.severity.WARN, notice = vim.diagnostic.severity.INFO }

---@return vim.diagnostic.Severity|false
local function severity(lint)
  local chosen = config.options.flint.severity[lint.code]
  if chosen ~= nil then return chosen end
  return levels[lint.level] or levels.warning
end

---@type table<string, luanti-tools.Lint[]> by path, also for files that are not open
local results = {}
---@type table<string, true|'again'>
local running = {}
local linted = {}

---Show the results for a buffer.
---@param buf integer
---@param path string
local function show(buf, path)
  local diagnostics = {}
  local count = vim.api.nvim_buf_line_count(buf)
  local function byte(line, col)
    local text = vim.api.nvim_buf_get_lines(buf, line, line + 1, false)[1] or ''
    return vim.str_byteindex(text, 'utf-32', math.max(0, col - 1), false)
  end
  for _, lint in ipairs(results[path] or {}) do
    local level = severity(lint)
    if level then
      local lnum = math.min(lint.line, count) - 1
      local end_lnum = math.min(lint.end_line, count) - 1
      diagnostics[#diagnostics + 1] = {
        lnum = lnum,
        end_lnum = end_lnum,
        col = lint.col and byte(lnum, lint.col) or 0,
        end_col = lint.end_col and byte(end_lnum, lint.end_col) or nil,
        severity = level,
        message = lint.message,
        code = lint.code,
        source = 'flint',
      }
    end
  end
  vim.diagnostic.set(M.ns, buf, diagnostics)
end

local function buffers_under(root)
  local out = {}
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then
      local path = util.buf_path(buf)
      if path and util.is_under(path, root) then out[buf] = path end
    end
  end
  return out
end

---@param root string
---@param on_done? fun(lints: luanti-tools.Lint[]?)
function M.lint(root, on_done)
  if running[root] and not on_done then
    running[root] = 'again'
    return
  end
  running[root] = true
  linted[root] = true
  -- GITHUB_WORKSPACE would change what the paths are relative to.
  local started = M.run({ 'lint' }, { path = root, env = { GITHUB_ACTIONS = 'true', GITHUB_WORKSPACE = root } }, function(res)
    local again = running[root] == 'again'
    running[root] = nil
    local lints = M.parse(res.stdout or '', root)
    if #lints == 0 and res.code ~= 0 then
      util.warn('flint: ' .. vim.trim(res.stderr ~= '' and res.stderr or res.stdout or ''))
      if on_done then on_done(nil) end
      return
    end
    for path in pairs(results) do
      if util.is_under(path, root) then results[path] = nil end
    end
    for _, lint in ipairs(lints) do
      results[lint.path] = results[lint.path] or {}
      table.insert(results[lint.path], lint)
    end
    for buf, path in pairs(buffers_under(root)) do
      show(buf, path)
    end
    if on_done then on_done(lints) end
    if again then M.lint(root) end
  end)
  if not started then running[root] = nil end
end

---@param buf integer
---@param force boolean lint again when it was done before
function M.lint_buffer(buf, force)
  if not config.options.flint.lint or not M.find_bin() then return end
  local path = util.buf_path(buf)
  local project = path and projects.find(path)
  if not path or not project then return end
  local root = M.root_for(project)
  if force or not linted[root] then return M.lint(root) end
  show(buf, path)
end

function M.lint_open_buffers()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) then M.lint_buffer(buf, false) end
  end
end

---Lint the whole project into the quickfix list.
function M.lint_project()
  local project = projects.current()
  if not project then return util.warn 'not in a Luanti project' end
  M.lint(project.root, function(lints)
    if not lints then return end
    local items = {}
    for _, lint in ipairs(lints) do
      local level = severity(lint)
      if level then
        items[#items + 1] = {
          filename = lint.path,
          lnum = lint.line,
          end_lnum = lint.end_line,
          col = lint.col or 1,
          end_col = lint.end_col,
          type = ({ 'E', 'W', 'I', 'N' })[level],
          text = ('%s [%s]'):format(lint.message:gsub('\n', ' '), lint.code),
          level = level,
        }
      end
    end
    -- Errors first, otherwise in Flint's order.
    for i, item in ipairs(items) do
      item.user_data = i
    end
    table.sort(items, function(a, b)
      if a.level ~= b.level then return a.level < b.level end
      return a.user_data < b.user_data
    end)
    for _, item in ipairs(items) do
      item.level, item.user_data = nil, nil
    end
    vim.fn.setqflist({}, ' ', { title = 'flint lint ' .. project.name, items = items })
    if #items == 0 then return util.notify 'flint found nothing' end
    vim.cmd 'botright copen'
  end)
end

-- Formatting -----------------------------------------------------------------

---Format Lua code the way `flint format` would in its project. Flint only formats
---folders, so this gives it one with this file in it.
---@param path string where the code belongs
---@param text string
---@param on_done fun(err?: string, formatted?: string)
function M.format(path, text, on_done)
  local project = projects.find(path)
  local base = project and M.root_for(project) or vim.fs.dirname(path)
  local dir = util.data_dir('tmp', 'format-' .. vim.uv.hrtime())
  local file = dir .. '/' .. util.relative(path, base)
  local ok, err = util.write(file, text)
  if ok and util.is_file(base .. '/flint.toml') then ok, err = vim.uv.fs_copyfile(base .. '/flint.toml', dir .. '/flint.toml') end
  local function finish(...)
    vim.fn.delete(dir, 'rf')
    on_done(...)
  end
  if not ok then return finish(tostring(err)) end
  local started = M.run({ 'format' }, { path = dir }, function(res)
    if res.code ~= 0 then
      local message = vim.trim(res.stderr ~= '' and res.stderr or res.stdout or '')
      return finish(message ~= '' and message:gsub(vim.pesc(dir) .. '/', '') or 'flint format failed')
    end
    finish(nil, util.read(file))
  end)
  if not started then finish 'flint is not installed' end
end

---Whether Flint should format this file.
---@param buf integer
function M.can_format(buf)
  local path = util.buf_path(buf)
  return path ~= nil and path:match '%.lua$' ~= nil and M.find_bin() ~= nil and projects.find(path) ~= nil
end

---A formatter for conform.nvim: `formatters = { flint = require('luanti-tools.flint').conform }`.
M.conform = {
  meta = { url = 'https://docs.luanti.org/for-creators/flint/', description = 'Luanti developer tool' },
  condition = function(_, ctx) return M.can_format(ctx.buf) end,
  format = function(_, ctx, lines, callback)
    M.format(vim.fs.normalize(ctx.filename), table.concat(lines, '\n') .. '\n', function(err, text)
      if not text then return callback(err or 'flint format failed') end
      callback(nil, vim.split(text:gsub('\n$', ''), '\n', { plain = true }))
    end)
  end,
}

---Format the current buffer, for those without conform.nvim.
function M.format_buffer()
  local buf = vim.api.nvim_get_current_buf()
  if not M.find_bin() then return util.warn 'flint is not installed: `:Luanti install-flint` downloads it' end
  if not M.can_format(buf) then return util.warn 'not a Lua file in a Luanti project' end
  if not vim.bo[buf].modifiable then return util.warn 'this buffer is not modifiable' end
  local tick = vim.b[buf].changedtick
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  M.format(assert(util.buf_path(buf)), table.concat(lines, '\n') .. '\n', function(err, text)
    if not text then return util.err(err or 'flint format failed') end
    if not vim.api.nvim_buf_is_valid(buf) then return end
    if vim.b[buf].changedtick ~= tick then return util.warn 'not formatted: the buffer changed meanwhile' end
    -- Replace only what differs, which keeps marks and folds elsewhere.
    local new = vim.split(text:gsub('\n$', ''), '\n', { plain = true })
    local hunks = vim.text.diff(table.concat(lines, '\n') .. '\n', text, { result_type = 'indices' }) --[[@as integer[][] ]]
    for i = #hunks, 1, -1 do
      local from, count, new_from, new_count = unpack(hunks[i])
      local first = count == 0 and from or from - 1
      vim.api.nvim_buf_set_lines(buf, first, first + count, false, vim.list_slice(new, new_from, new_from + new_count - 1))
    end
  end)
end

-- Converting -----------------------------------------------------------------

---@param input string
---@param output string its extension picks the format
---@param opts? {scale?: string}
---@param on_done fun(err?: string)
function M.convert(input, output, opts, on_done)
  local args = { 'convert', input, output }
  if opts and opts.scale then vim.list_extend(args, { '--scale', opts.scale }) end
  local started = M.run(args, {}, function(res)
    if res.code ~= 0 then
      local message = vim.trim((res.stderr or '') ~= '' and res.stderr or res.stdout or '')
      return on_done(message ~= '' and message or 'flint convert failed')
    end
    on_done(not util.is_file(output) and 'flint wrote nothing' or nil)
  end)
  if not started then on_done 'flint is not installed' end
end

---`:Luanti convert [input] <output or .extension> [scale=n]`
---@param args string[]
function M.convert_command(args)
  local scale, files = nil, {}
  for _, arg in ipairs(args) do
    if arg:match '^scale=' then
      scale = arg:sub(7)
    else
      files[#files + 1] = arg
    end
  end
  if #files == 0 or #files > 2 then return util.warn 'usage: :Luanti convert [input] <output or .extension> [scale=n]' end
  local input = #files == 2 and vim.fs.normalize(vim.fs.abspath(files[1])) or vim.fs.normalize(vim.fs.abspath(vim.api.nvim_buf_get_name(0)))
  local output = files[#files]
  if output:match '^%.%w+$' then
    output = input:gsub('%.%w+$', '') .. output
  else
    output = vim.fs.normalize(vim.fs.abspath(output))
  end
  if not util.is_file(input) then return util.warn('no such file: ' .. input) end
  if input == output then return util.warn 'the input and the output are the same file' end
  if vim.uv.fs_stat(output) and vim.fn.confirm(output .. ' exists. Replace it?', '&Replace\n&Cancel', 2) ~= 1 then return end
  M.convert(input, output, { scale = scale }, function(err)
    if err then return util.err('cannot convert: ' .. err) end
    util.notify('wrote ' .. vim.fn.fnamemodify(output, ':~:.'))
    util.checktime()
  end)
end

function M.setup()
  local group = vim.api.nvim_create_augroup('luanti-tools-flint', { clear = true })
  vim.api.nvim_create_autocmd('BufReadPost', { group = group, callback = function(args) M.lint_buffer(args.buf, false) end })
  vim.api.nvim_create_autocmd('BufWritePost', { group = group, callback = function(args) M.lint_buffer(args.buf, true) end })
end

return M
