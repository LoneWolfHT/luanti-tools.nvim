-- Starts Luanti with the current project in a world of its own, and collects its
-- Lua errors in the quickfix list.
local config = require 'luanti-tools.config'
local projects = require 'luanti-tools.project'
local util = require 'luanti-tools.util'

local M = {}

---@return string?
function M.find_bin()
  local bin = config.options.run.bin
  if bin then
    bin = vim.fs.normalize(bin)
    return vim.fn.executable(bin) == 1 and vim.fn.exepath(bin) or nil
  end
  for _, name in ipairs { 'luanti', 'minetest' } do
    if vim.fn.executable(name) == 1 then return vim.fn.exepath(name) end
  end
end

---Folders where Luanti keeps games, mods and its configuration.
---@return string[]
function M.user_dirs()
  local out = {}
  local bin = M.find_bin()
  local function add(dir)
    if dir and util.is_dir(dir) then out[#out + 1] = vim.fs.normalize(dir) end
  end
  if bin then
    local prefix = vim.fs.dirname(vim.fs.dirname(vim.uv.fs_realpath(bin) or bin))
    if util.is_dir(prefix .. '/builtin') then add(prefix) end
  end
  local home = vim.uv.os_homedir()
  add(vim.env.LUANTI_USER_PATH or vim.env.MINETEST_USER_PATH)
  add(home .. '/.luanti')
  add(home .. '/.minetest')
  add(home .. '/Library/Application Support/minetest')
  return out
end

---@param name string
---@return string? path
local function find_game(name)
  for _, dir in ipairs(M.user_dirs()) do
    for _, suffix in ipairs { '', '_game' } do
      if util.is_file(('%s/games/%s%s/game.conf'):format(dir, name, suffix)) then return ('%s/games/%s%s'):format(dir, name, suffix) end
    end
  end
end

---The game a project is tested in.
---@param project luanti-tools.Project
---@return string? path
---@return string? err
local function game_for(project)
  if project.kind == 'game' then return project.root end
  local chosen = config.options.run.game
  if chosen then
    local path = util.is_file(chosen .. '/game.conf') and vim.fs.normalize(chosen) or find_game(chosen)
    return path, not path and ('there is no game `%s`'):format(chosen) or nil
  end
  local path = find_game 'devtest' or find_game 'minetest'
  return path, not path and 'no game to test in: set `run.game`' or nil
end

---Names of the mods a project needs, that come with neither it nor the game.
---@return luanti-tools.Package[] found
---@return string[] missing
local function needed(project, game)
  local own, all = projects.mods(project)
  local in_game = projects.mods_in(game)
  local found, missing, seen = {}, {}, {}
  local function visit(mod)
    local conf = mod.conf and projects.parse_conf(util.read(mod.conf)) or {}
    for _, name in ipairs(projects.split_list(conf.depends)) do
      if not seen[name] and not own[name] and not in_game[name] then
        seen[name] = true
        if all[name] then
          found[#found + 1] = all[name]
          visit(all[name])
        else
          missing[#missing + 1] = name
        end
      end
    end
  end
  for _, mod in vim.spairs(own) do
    visit(mod)
  end
  return found, missing
end

---Make the world a project is tested in, or bring it up to date.
---@param project luanti-tools.Project
---@param game string
---@return string world
---@return string[] missing
function M.prepare_world(project, game)
  local id = ('%s-%s'):format(project.name:gsub('[^%w_-]', '_'), vim.fn.sha256(project.root):sub(1, 8))
  local world = util.data_dir('worlds', id)
  local worldmods = world .. '/worldmods'
  vim.fn.mkdir(worldmods, 'p')
  if not util.is_file(world .. '/world.mt') then
    assert(util.write(
      world .. '/world.mt',
      ('gameid = %s\nworld_name = %s\nbackend = sqlite3\nplayer_backend = sqlite3\nauth_backend = sqlite3\nmod_storage_backend = sqlite3\ncreative_mode = true\nenable_damage = true\nserver_announce = false\n'):format(
        vim.fs.basename(game),
        project.name:gsub('[\r\n]', '')
      )
    ))
  end
  -- Only links made here are removed.
  for name, kind in vim.fs.dir(worldmods) do
    if kind == 'link' then vim.uv.fs_unlink(worldmods .. '/' .. name) end
  end
  local missing = {}
  if project.kind == 'mod' or project.kind == 'modpack' then
    local found
    found, missing = needed(project, game)
    assert(vim.uv.fs_symlink(project.root, worldmods .. '/' .. project.name))
    for _, mod in ipairs(found) do
      -- A mod in the project's own modpack is already there.
      if mod.name ~= project.name then assert(vim.uv.fs_symlink(mod.root, worldmods .. '/' .. mod.name)) end
    end
  end
  return world, missing
end

---Lua errors in a log, as quickfix items: each error with its stack trace.
---@param lines string[]
---@param resolve fun(name: string): string?
---@return table[]
function M.parse_errors(lines, resolve)
  local log = require 'luanti-tools.log'
  local out, seen = {}, {}
  local error_open = false
  local function place(text)
    -- Without spaces first; paths with spaces are rare.
    for name, number, rest in text:gmatch '([%w_./~%-+]+%.lua):(%d+):?%s*([^\n]*)' do
      local path = resolve(name)
      if path then return path, tonumber(number), rest end
    end
  end
  for _, line in ipairs(lines) do
    local level = log.level(line)
    local text = line:gsub('^[%d%-]+ [%d:]+: ', '')
    local body = text:gsub('^%u+%[[^%]]*%]: ?', '')
    if level == 1 then
      if body:match '^%-%-%-+' or body == '' or body:match '^stack traceback:' or body:match '^%s*%.%.%.%s*%(' then
        error_open = error_open
      elseif body:match '^%s+%S' or body:match '^\t' or body:match '^%[C%]' then
        local path, number, rest = place(body)
        if error_open and path then out[#out + 1] = { filename = path, lnum = number, col = 1, type = 'I', text = '  ' .. rest } end
      else
        local path, number, rest = place(body)
        local is_error = body:match 'Error' or body:match 'error' or body:match 'ailed' or path
        error_open = false
        if is_error and not body:match '^AsyncErr: Lua: finished' then
          local message = rest and rest ~= '' and rest or body
          local key = ('%s:%s:%s'):format(path or '', number or '', message)
          if not seen[key] then
            seen[key], error_open = true, true
            out[#out + 1] = { filename = path, lnum = number or 0, col = path and 1 or 0, type = 'E', text = message }
          end
        end
      end
    elseif level then
      error_open = false
    elseif error_open and line:match '^%s' then
      local path, number, rest = place(line)
      if path then out[#out + 1] = { filename = path, lnum = number, col = 1, type = 'I', text = '  ' .. rest } end
    end
  end
  return out
end

-- Running --------------------------------------------------------------------------

---@type {proc: vim.SystemObj, log: string, project: luanti-tools.Project, server: boolean, stopped?: boolean, done?: boolean}?
local current

function M.last_log() return current and util.is_file(current.log) and current.log or nil end

function M.is_running() return current ~= nil and not current.done end

---@param run table
local function show_errors(run)
  local log = require 'luanti-tools.log'
  local roots = log.roots(run.project)
  local known = {}
  local function resolve(name)
    if known[name] == nil then known[name] = log.resolve(name, roots) or false end
    return known[name] or nil
  end
  local items = M.parse_errors(vim.split(util.read(run.log) or '', '\r?\n'), resolve)
  vim.fn.setqflist({}, ' ', { title = 'luanti ' .. run.project.name, items = items })
  local count = #vim.tbl_filter(function(item) return item.type == 'E' end, items)
  if count > 0 and config.options.run.open_quickfix then
    local win = vim.api.nvim_get_current_win()
    vim.cmd 'botright copen'
    if vim.api.nvim_win_is_valid(win) then vim.api.nvim_set_current_win(win) end
  end
  return count
end

---Copy the user's configuration for a texture pack, with the pack turned on.
local function config_for(project, world)
  local text = ''
  for _, dir in ipairs(M.user_dirs()) do
    if util.is_file(dir .. '/minetest.conf') then
      text = assert(util.read(dir .. '/minetest.conf'))
      break
    end
  end
  text = ('\n' .. text):gsub('\n%s*texture_path%s*=[^\n]*', ''):sub(2)
  if text ~= '' and not text:match '\n$' then text = text .. '\n' end
  local path = world .. '/minetest.conf'
  assert(util.write(path, text .. 'texture_path = ' .. project.root .. '\n'))
  vim.uv.fs_chmod(path, 384) -- it may contain passwords
  return path
end

---@param opts? {server?: boolean, project?: luanti-tools.Project}
---@param on_exit? fun(code: integer, errors: integer)
function M.start(opts, on_exit)
  opts = opts or {}
  if M.is_running() then return util.warn 'Luanti is already running: `:Luanti restart` or `:Luanti stop`' end
  local bin = M.find_bin()
  if not bin then return util.warn 'cannot find Luanti: set `run.bin`' end
  local project = opts.project or projects.current()
  if not project then return util.warn 'not in a Luanti project' end
  if opts.server and project.kind == 'texture_pack' then return util.warn 'a texture pack needs a client: `:Luanti run`' end
  local game, err = game_for(project)
  if not game then return util.warn(err) end
  local ok, world, missing = pcall(M.prepare_world, project, game)
  if not ok then return util.err('cannot make a world: ' .. tostring(world)) end
  if #missing > 0 then util.warn('missing dependencies: ' .. table.concat(missing, ', ')) end

  local log = world .. '/debug.txt'
  util.write(log, '')
  local cmd = { bin, '--world', world, '--gameid', vim.fs.basename(game), '--logfile', log, '--color', 'never' }
  if opts.server then
    table.insert(cmd, 2, '--server')
  else
    vim.list_extend(cmd, { '--go', '--name', 'singleplayer' })
    if project.kind == 'texture_pack' then vim.list_extend(cmd, { '--config', config_for(project, world) }) end
  end
  vim.list_extend(cmd, config.options.run.args)
  local paths = { vim.fs.dirname(game) }
  for _, name in ipairs { 'LUANTI_GAME_PATH', 'MINETEST_GAME_PATH' } do
    if vim.env[name] and vim.env[name] ~= '' then paths[#paths + 1] = vim.env[name] end
  end
  local path = table.concat(paths, ':')

  local run = { log = log, project = project, server = opts.server or false }
  current = run
  local proc = util.system(cmd, { cwd = world, text = true, env = { LUANTI_GAME_PATH = path, MINETEST_GAME_PATH = path } }, function(res)
    run.done = true
    local count = show_errors(run)
    if run.stopped then
      util.notify 'Luanti stopped'
    elseif count > 0 then
      util.warn(('Luanti ended with %d Lua error%s, see the quickfix list'):format(count, count == 1 and '' or 's'))
    elseif res.code ~= 0 then
      local message = vim.trim(res.stderr or ''):match '[^\n]*$' or ''
      util.err(('Luanti ended with %s %d %s'):format(res.signal ~= 0 and 'signal' or 'code', res.signal ~= 0 and res.signal or res.code, message))
    end
    if on_exit then on_exit(res.code, count) end
  end)
  if not proc then return end
  run.proc = proc
  util.notify(('started %s%s'):format(project.name, project.kind ~= 'game' and ' in ' .. vim.fs.basename(game) or ''))
end

---@param on_stopped? fun()
function M.stop(on_stopped)
  if not M.is_running() then
    if on_stopped then return on_stopped() end
    return util.notify 'Luanti is not running'
  end
  local run = assert(current)
  -- The last wish counts: a stop during a restart really stops.
  run.on_stopped = on_stopped
  if run.stopped then return end
  run.stopped = true
  if run.proc then run.proc:kill 'sigint' end -- saves the world
  local tries, timer = 0, assert(vim.uv.new_timer())
  timer:start(
    50,
    50,
    vim.schedule_wrap(function()
      if timer:is_closing() then return end
      tries = tries + 1
      if run.done then
        timer:stop()
        timer:close()
        if run.on_stopped then run.on_stopped() end
      elseif tries == 200 and run.proc then
        run.proc:kill 'sigkill'
      end
    end)
  )
end

function M.restart()
  local run = current
  M.stop(function() M.start(run and { server = run.server, project = run.project } or nil) end)
end

---Put the errors of the current or last run into the quickfix list.
function M.errors()
  if not current then return util.warn 'nothing was run yet' end
  if show_errors(current) == 0 then util.notify 'no Lua errors in the log' end
end

function M.setup()
  vim.api.nvim_create_autocmd('VimLeavePre', {
    group = vim.api.nvim_create_augroup('luanti-tools-run', { clear = true }),
    callback = function()
      -- A server without a window would stay behind unseen.
      if M.is_running() and current.server and current.proc then current.proc:kill 'sigint' end
    end,
  })
end

return M
