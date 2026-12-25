-- Shows Luanti's logs: follows them, hides what is not wanted and leads to the code.
local projects = require 'luanti-tools.project'
local util = require 'luanti-tools.util'

local M = {}

local rank = { ERROR = 1, WARNING = 2, ACTION = 3, INFO = 4, VERBOSE = 5, TRACE = 6 }
local level_names = { 'errors', 'warnings', 'actions', 'everything' }

---@param line string
---@return integer? rank nil for lines that continue the one before
function M.level(line)
  local name = line:match '^[%d%-]+ [%d:]+: (%u+)%[' or line:match '^%s*(%u+)%[[%w%s_-]+%]:' or line:match '^%[?[%d.]+%]?:? (%u+)%['
  return name and rank[name] or nil
end

---Find the file that a log line means. Luanti shortens long paths from the left:
---`...mods/foo/init.lua`.
---@param name string
---@param roots string[]
---@return string?
function M.resolve(name, roots)
  if name:sub(1, 3) ~= '...' then
    if name:sub(1, 1) == '/' then return util.is_file(name) and vim.fs.normalize(name) or nil end
    for _, root in ipairs(roots) do
      if util.is_file(root .. '/' .. name) then return vim.fs.normalize(root .. '/' .. name) end
    end
    return nil
  end
  -- The cut may be in the middle of a folder's name; the rest has to match.
  local whole = name:sub(4):gsub('^[^/]*', '')
  while whole ~= '' do
    for _, root in ipairs(roots) do
      local base = vim.fs.basename(root)
      local rest = whole:match('^/' .. vim.pesc(base) .. '(/.*)$')
      if rest and util.is_file(root .. rest) then return root .. rest end
      if util.is_file(root .. whole) then return root .. whole end
    end
    whole = whole:match '^/[^/]*(/.*)$' or ''
  end
end

---Folders in which the files of a log can be.
---@param project? luanti-tools.Project
---@return string[]
function M.roots(project)
  local out = {}
  if project then
    out[1] = project.root
    local _, all = projects.mods(project)
    for _, mod in vim.spairs(all) do
      out[#out + 1] = mod.root
    end
  end
  local bin = require('luanti-tools.run').find_bin()
  local prefix = bin and vim.fs.dirname(vim.fs.dirname(vim.uv.fs_realpath(bin) or bin))
  for _, dir in ipairs { prefix, prefix and prefix .. '/share/luanti', prefix and prefix .. '/share/minetest' } do
    if util.is_dir(dir .. '/builtin') then out[#out + 1] = dir end
  end
  return out
end

---@class luanti-tools.LogView
---@field path string
---@field offset integer
---@field lines {text: string, level: integer}[]
---@field rest string
---@field level integer

---@type table<integer, luanti-tools.LogView>
local views = {}

local function filtered(view, from)
  local out = {}
  for i = from, #view.lines do
    if view.lines[i].level <= view.level then out[#out + 1] = view.lines[i].text end
  end
  return out
end

local function append(buf, lines)
  if #lines == 0 then return end
  local count = vim.api.nvim_buf_line_count(buf)
  local empty = count == 1 and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ''
  -- Windows at the end follow the log.
  local following = {}
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if vim.api.nvim_win_get_cursor(win)[1] >= count then following[#following + 1] = win end
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, empty and 0 or -1, -1, false, lines)
  vim.bo[buf].modifiable = false
  for _, win in ipairs(following) do
    vim.api.nvim_win_set_cursor(win, { vim.api.nvim_buf_line_count(buf), 0 })
  end
end

local function poll(buf)
  local view = views[buf]
  local stat = vim.uv.fs_stat(view.path)
  if not stat then return end
  if stat.size < view.offset then
    view.offset, view.rest = 0, '' -- it was started anew
  end
  if stat.size == view.offset then return end
  local fd = vim.uv.fs_open(view.path, 'r', 420)
  if not fd then return end
  local data = vim.uv.fs_read(fd, math.min(stat.size - view.offset, 4194304), view.offset) or ''
  vim.uv.fs_close(fd)
  view.offset = view.offset + #data
  data = view.rest .. data
  local first = #view.lines + 1
  local from = 1
  while true do
    local newline = data:find('\n', from, true)
    if not newline then break end
    local text = data:sub(from, newline - 1):gsub('\r$', ''):gsub('\27%[[%d;]*m', ''):gsub('%z', '')
    local last = view.lines[#view.lines]
    view.lines[#view.lines + 1] = { text = text, level = M.level(text) or last and last.level or 1 }
    from = newline + 1
  end
  view.rest = data:sub(from)
  append(buf, filtered(view, first))
end

---Go to the file named in the current line.
local function jump()
  local roots = M.roots(views[vim.api.nvim_get_current_buf()].project)
  for name, number in vim.api.nvim_get_current_line():gmatch '([%w_./~%-+ ]-[%w_./~%-+]+%.lua):(%d+)' do
    for _, candidate in ipairs { vim.trim(name), name:match '[^ ]+$' } do
      local path = M.resolve(candidate, roots)
      if path then
        vim.cmd.wincmd 'p'
        if vim.bo.filetype == 'luantilog' then vim.cmd 'aboveleft split' end
        vim.cmd('edit ' .. vim.fn.fnameescape(path))
        vim.api.nvim_win_set_cursor(0, { math.min(tonumber(number) --[[@as integer]], vim.api.nvim_buf_line_count(0)), 0 })
        return
      end
    end
  end
  util.notify 'no file in this line'
end

---@param path string
---@param project? luanti-tools.Project
function M.open(path, project)
  local buf
  for known, view in pairs(views) do
    if view.path == path and vim.api.nvim_buf_is_valid(known) then buf = known end
  end
  if buf then
    local win = vim.fn.win_findbuf(buf)[1]
    if win then return vim.api.nvim_set_current_win(win) end
    vim.cmd('botright sbuffer ' .. buf)
    return
  end
  vim.cmd 'botright 15new'
  buf = vim.api.nvim_get_current_buf()
  vim.bo[buf].buftype = 'nofile'
  vim.bo[buf].bufhidden = 'hide'
  vim.bo[buf].swapfile = false
  vim.bo[buf].undolevels = -1
  vim.bo[buf].modifiable = false
  pcall(vim.api.nvim_buf_set_name, buf, 'luanti-log://' .. path)
  vim.bo[buf].filetype = 'luantilog'
  local stat = vim.uv.fs_stat(path)
  -- debug.txt grows forever: only its end is interesting.
  local offset = stat and math.max(0, stat.size - 1048576) or 0
  local view = { path = path, project = project, offset = offset, lines = {}, rest = '', level = 4 }
  views[buf] = view

  local function bar()
    vim.wo[0][0].winbar = (' %s   showing %s · f filter · <CR> open the file · q close'):format(vim.fn.fnamemodify(path, ':~'):gsub('%%', '%%%%'), level_names[view.level])
  end
  local function filter()
    view.level = view.level == 4 and 1 or view.level + 1
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, filtered(view, 1))
    vim.bo[buf].modifiable = false
    vim.cmd 'normal! G'
    bar()
  end
  bar()
  vim.keymap.set('n', 'f', filter, { buffer = buf, nowait = true, desc = 'Choose which messages are shown' })
  vim.keymap.set('n', '<CR>', jump, { buffer = buf, desc = 'Open the file named in this line' })
  vim.keymap.set('n', 'q', '<cmd>close<cr>', { buffer = buf, nowait = true, desc = 'Close' })

  poll(buf)
  if offset > 0 and view.lines[1] then
    -- The first line is cut off.
    table.remove(view.lines, 1)
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, 1, false, {})
    vim.bo[buf].modifiable = false
  end
  vim.cmd 'normal! G'
  local timer = assert(vim.uv.new_timer())
  timer:start(
    250,
    250,
    vim.schedule_wrap(function()
      if not vim.api.nvim_buf_is_valid(buf) then
        if not timer:is_closing() then
          timer:stop()
          timer:close()
        end
        views[buf] = nil
      elseif views[buf] then
        poll(buf)
      end
    end)
  )
end

---The log of the last run, or that of the installed Luanti.
function M.show()
  local run = require 'luanti-tools.run'
  local path = run.last_log()
  if not path then
    for _, dir in ipairs(run.user_dirs()) do
      if util.is_file(dir .. '/debug.txt') then
        path = dir .. '/debug.txt'
        break
      end
    end
  end
  if not path then return util.warn 'there is no log yet' end
  M.open(path, projects.current())
end

return M
