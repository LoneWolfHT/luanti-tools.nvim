local log = require 'luanti-tools.log'
local run = require 'luanti-tools.run'
local scaffold = require 'luanti-tools.scaffold'
vim.env.LUANTI_USER_PATH = Work .. '/user'
require('luanti-tools').setup { flint = { lint = false }, docs = { auto_download = false }, run = { bin = Tool 'LUANTI', game = Work .. '/user/games/mini', args = { '--port', '39117' } } }

Files('user/games/mini', {
  ['game.conf'] = 'title = Mini\n',
  ['mods/base/mod.conf'] = 'name = base\n',
  ['mods/base/init.lua'] = 'core.register_node("base:stone", {})\ncore.register_alias("mapgen_stone", "base:stone")\ncore.register_alias("mapgen_water_source", "base:stone")\ncore.register_alias("mapgen_river_water_source", "base:stone")\n',
})

Test('creates packages that Luanti can use', function()
  local first = Ok(scaffold.create('mod', Work .. '/mods/made'))
  Eq(Work .. '/mods/made/init.lua', first)
  Has(Read(Work .. '/mods/made/mod.conf'), 'name = made')
  Eq('mod', require('luanti-tools.project').find(first).kind)
  local _, err = scaffold.create('mod', Work .. '/mods/made')
  Has(err, 'exists')
  _, err = scaffold.create('mod', Work .. '/mods/Not Good')
  Has(err, 'names consist of')
  for _, kind in ipairs { 'modpack', 'game', 'texture_pack' } do
    Eq(kind, require('luanti-tools.project').find(Ok(scaffold.create(kind, Work .. '/new/' .. kind))).kind)
  end
end)

local mod = Files('mods/broken', {
  ['mod.conf'] = 'name = broken\ndepends = helper, base\noptional_depends = nothing\n',
  ['init.lua'] = 'core.register_on_mods_loaded(function()\n  core.log("action", "hello from broken")\nend)\nlocal function inner()\n  helper.fail()\nend\ncore.after(0.1, function() inner() end)\n',
})
Files('mods/helper', { ['mod.conf'] = 'name = helper\n', ['init.lua'] = 'helper = {}\nfunction helper.fail()\n  local t = nil\n  return t.x\nend\n' })

Test('resolves shortened paths', function()
  Eq(mod .. '/init.lua', log.resolve('...me/thing/broken/init.lua', { Work, mod }))
  Eq(mod .. '/init.lua', log.resolve('.../mods/broken/init.lua', { Work, mod }))
  Eq(mod .. '/init.lua', log.resolve(mod .. '/init.lua', {}))
  Eq(nil, log.resolve('...x/none.lua', { Work, mod }))
end)

Test('reads errors with their stack traces', function()
  local items = run.parse_errors(vim.split([[
2026-12-24 20:00:00: ACTION[Main]: fine /a/b.lua:1:
2026-12-24 20:00:00: ERROR[Main]: ModError: Runtime error from mod 'x' in callback y(): /m/init.lua:4: attempt to index local 't' (a nil value)
2026-12-24 20:00:00: ERROR[Main]: stack traceback:
2026-12-24 20:00:00: ERROR[Main]: 	/m/init.lua:4: in function 'fail'
2026-12-24 20:00:00: ERROR[Main]: 	[C]: in function 'pcall'
2026-12-24 20:00:00: ERROR[Main]: 	/m/other.lua:9: in main chunk
2026-12-24 20:00:01: WARNING[Main]: careful /m/init.lua:1]], '\n'), function(name) return name end)
  Eq({ 'E', 'I', 'I' }, vim.tbl_map(function(item) return item.type end, items))
  Eq({ '/m/init.lua', 4, "attempt to index local 't' (a nil value)" }, { items[1].filename, items[1].lnum, items[1].text })
  Eq({ '/m/other.lua', 9 }, { items[3].filename, items[3].lnum })
end)

if not Tool 'LUANTI' then return Skip('starting Luanti', 'no luanti') end

Test('runs a mod with its dependencies and lists its errors', function()
  vim.cmd.edit(mod .. '/init.lua')
  local code, errors
  run.start({ server = true }, function(c, e) code, errors = c, e end)
  Wait(function() return run.last_log() and (Read(run.last_log()) or ''):find 'hello from broken' end, 'the server: ' .. vim.inspect(Notes), 30000)
  vim.cmd 'Luanti log'
  local view = vim.api.nvim_get_current_buf()
  Wait(function() return code end, 'the end', 30000)
  Ok(errors > 0, 'errors in\n' .. (Read(run.last_log()) or ''))
  local items = vim.fn.getqflist()
  Has(vim.api.nvim_buf_get_name(items[1].bufnr), 'mods/helper/init.lua')
  Eq(4, items[1].lnum)
  Ok(vim.iter(items):any(function(item) return vim.api.nvim_buf_get_name(item.bufnr):match 'broken/init.lua$' and item.lnum == 5 end), 'the caller is in the trace: ' .. vim.inspect(items))

  Wait(function() return table.concat(Lines(view), '\n'):find 'attempt to index' end, 'the log follows')
  vim.api.nvim_set_current_win(vim.fn.win_findbuf(view)[1])
  vim.cmd.normal 'f'
  Ok(not table.concat(Lines(view), '\n'):find 'hello from broken', 'only errors are left')
  vim.fn.search 'helper/init.lua:4'
  vim.cmd.normal { vim.keycode '<CR>' }
  Has(vim.api.nvim_buf_get_name(0), 'helper/init.lua')
  Eq(4, vim.api.nvim_win_get_cursor(0)[1])
end)

Test('stops, and starts again with changed code', function()
  Files('mods/broken', { ['init.lua'] = 'core.after(0, function() core.log("action", "all good") end)\n' })
  vim.cmd('edit! ' .. mod .. '/init.lua')
  run.start { server = true }
  Wait(function() return (Read(run.last_log()) or ''):find 'all good' end, 'the server', 30000)
  Eq(true, run.is_running())
  local world = vim.fs.dirname(run.last_log())
  local function starts() return #vim.tbl_filter(function(note) return note.msg:match 'started broken' end, Notes) end
  local before = starts()
  run.restart()
  Wait(function() return starts() > before and run.is_running() and (Read(world .. '/debug.txt') or ''):find 'all good' end, 'the second start', 30000)
  local stopped
  run.stop(function() stopped = true end)
  Wait(function() return stopped end, 'the stop', 15000)
  Eq(false, run.is_running())
  Eq({}, vim.fn.getqflist())
end)
