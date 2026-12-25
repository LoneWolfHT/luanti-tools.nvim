-- Edits .mts schematics as the Lua text that Flint converts them to and from.
local config = require 'luanti-tools.config'
local flint = require 'luanti-tools.flint'
local util = require 'luanti-tools.util'

local M = {}
M.max_size = 2000000

local function temporary() return util.data_dir('tmp', 'schematic-' .. vim.uv.hrtime()) end

---Convert and wait, as reading and writing a buffer have to be finished on return.
---@return string? err
local function convert(input, output)
  local done, err = false, nil
  flint.convert(input, output, {}, function(e)
    done, err = true, e
  end)
  if not vim.wait(30000, function() return done end, 10) then return 'flint takes too long' end
  return err
end

local function save(buf, path)
  if not path:match '%.mts$' then
    if vim.uv.fs_stat(path) and vim.v.cmdbang == 0 then return util.err 'not saved: the file exists (:w! replaces it)' end
    local ok, err = util.write(path, table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n') .. '\n')
    return ok and util.notify('wrote ' .. vim.fn.fnamemodify(path, ':~:.')) or util.err('not saved: ' .. tostring(err))
  end
  local dir = temporary()
  local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n') .. '\n'
  local stat = vim.uv.fs_stat(path)
  local before = vim.b[buf].luanti_schematic_stat
  local same_file = path == util.buf_path(buf) or vim.api.nvim_buf_get_name(buf) == path
  local changed = same_file and before and stat and (stat.mtime.sec ~= before[1] or stat.mtime.nsec ~= before[2])
  if changed and vim.v.cmdbang == 0 then return util.err 'not saved: the file changed on disk since it was read (:w! saves anyway)' end
  if not same_file and stat and vim.v.cmdbang == 0 then return util.err 'not saved: the file exists (:w! replaces it)' end
  local ok, err = util.write(dir .. '/s.lua', text)
  err = not ok and err or convert(dir .. '/s.lua', dir .. '/s.mts')
  if not err then
    local target = vim.uv.fs_realpath(path) or path
    ok, err = util.write(target, assert(util.read(dir .. '/s.mts')))
    if ok then
      err = nil
      if stat then vim.uv.fs_chmod(target, stat.mode % 4096) end
    end
  end
  vim.fn.delete(dir, 'rf')
  if err then return util.err('not saved: ' .. vim.trim(err)) end
  if same_file then
    stat = assert(vim.uv.fs_stat(path))
    vim.b[buf].luanti_schematic_stat = { stat.mtime.sec, stat.mtime.nsec }
    vim.bo[buf].modified = false
  end
  util.notify('wrote ' .. vim.fn.fnamemodify(path, ':~:.'))
end

local function load(buf)
  local path = vim.fs.normalize(vim.fs.abspath(vim.api.nvim_buf_get_name(buf)))
  -- `.mts` is also a kind of video.
  if (util.read(path) or ''):sub(1, 4) ~= 'MTSM' then return end
  if not flint.find_bin() then return util.notify 'with flint, schematics can be edited as text: `:Luanti install-flint`' end
  local stat = assert(vim.uv.fs_stat(path))
  local dir = temporary()
  vim.fn.mkdir(dir, 'p')
  local err = convert(path, dir .. '/s.lua')
  local text = not err and util.read(dir .. '/s.lua') or nil
  vim.fn.delete(dir, 'rf')
  if not text then return util.warn('cannot show this schematic as text: ' .. vim.trim(err or ''):gsub('^error: ', ''):gsub(vim.pesc(path) .. ': ', '')) end
  -- Whole maps become so much text that Neovim is no fun any more.
  if #text > M.max_size then return util.notify(('this schematic is too big to edit as text (%.0f MB); `:Luanti convert .lua` writes it to a file'):format(#text / 1e6)) end

  local undolevels = vim.bo[buf].undolevels
  vim.bo[buf].undolevels = -1
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(text:gsub('\n$', ''), '\n', { plain = true }))
  vim.bo[buf].undolevels = undolevels
  vim.bo[buf].fileencoding = 'utf-8'
  vim.bo[buf].fileformat = 'unix'
  vim.bo[buf].buftype = 'acwrite'
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = 'lua'
  vim.bo[buf].modified = false
  vim.b[buf].luanti_schematic_stat = { stat.mtime.sec, stat.mtime.nsec }
  -- Only for this buffer: other .mts files are not ours to write.
  local group = vim.api.nvim_create_augroup('luanti-tools-schematic-write', { clear = false })
  vim.api.nvim_clear_autocmds { group = group, buffer = buf }
  vim.api.nvim_create_autocmd('BufWriteCmd', {
    group = group,
    buffer = buf,
    callback = function(args) save(buf, vim.fs.normalize(vim.fs.abspath(args.match))) end,
  })
end

function M.setup()
  if not config.options.schematics then return end
  local group = vim.api.nvim_create_augroup('luanti-tools-schematic', { clear = true })
  vim.api.nvim_create_autocmd('BufReadPost', { group = group, pattern = '*.mts', callback = function(args) load(args.buf) end })
end

return M
