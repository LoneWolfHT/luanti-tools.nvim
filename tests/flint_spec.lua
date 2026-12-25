local config = require 'luanti-tools.config'
local flint = require 'luanti-tools.flint'
local staged = require 'luanti-tools.staged'
config.setup { flint = { bin = Tool 'FLINT' } }

Test('reads lints', function()
  local lints = flint.parse(
    table.concat({
      '::warning file=init.lua,line=4,endLine=4,col=19,endColumn=27,title=luanti_minetest_global::use `core` instead of `minetest`%0Afixable with `flint lint --write`',
      'warning[luanti_minetest_global]: use `core` instead of `minetest`',
      '  ┌─ ./init.lua:4:19',
      '::error file=a%2Cb%3A 100%25.lua,line=2,endLine=5,title=x::one%0Atwo 100%25',
      '0 errors',
    }, '\n'),
    '/mod'
  )
  Eq(2, #lints)
  Eq({ path = '/mod/init.lua', line = 4, end_line = 4, col = 19, end_col = 27, level = 'warning', code = 'luanti_minetest_global', message = 'use `core` instead of `minetest`', fixable = true }, lints[1])
  Eq('/mod/a,b: 100%.lua', lints[2].path)
  Eq('one\ntwo 100%', lints[2].message)
  Eq(nil, lints[2].col)
end)

if not Tool 'FLINT' then return Skip('everything that runs flint', 'no flint') end

local game = Files('game', {
  ['game.conf'] = 'title = Test\n',
  ['mods/a/mod.conf'] = 'name = a\n',
  ['mods/a/init.lua'] = 'local unused = 1\nlocal s = "ü" .. minetest.get_modpath("a")\nprint(s)\nb.x()\n',
  ['mods/a/depends.txt'] = '',
  ['mods/b/mod.conf'] = 'name = b\n',
  ['mods/b/init.lua'] = 'b = {}\nfunction b.x()   return 1 end\n',
})
local init = game .. '/mods/a/init.lua'
flint.setup()

local function diagnostics(buf) return vim.diagnostic.get(buf, { namespace = flint.ns }) end

Test('lints a mod when a file is opened, and again when it is saved', function()
  vim.cmd.edit(init)
  local buf = vim.api.nvim_get_current_buf()
  Wait(function() return #diagnostics(buf) > 0 end, 'diagnostics')
  local by_code = {}
  for _, item in ipairs(diagnostics(buf)) do
    by_code[item.code] = item
  end
  local global = Ok(by_code.luanti_minetest_global, 'the minetest lint')
  Eq(vim.diagnostic.severity.HINT, global.severity)
  -- Flint counts characters, Neovim bytes.
  Eq('minetest', Lines(buf)[2]:sub(global.col + 1, global.end_col))
  Has(by_code.undefined_variable.message, 'b')

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'core.log("fine")' })
  vim.cmd 'silent write'
  Wait(function() return #vim.tbl_filter(function(item) return item.lnum > 0 or item.code == 'unused_variable' end, diagnostics(buf)) == 0 end, 'no diagnostics')
end)

Test('a hidden lint is not shown', function()
  config.options.flint.severity.unused_variable = false
  Files('game', { ['mods/b/init.lua'] = 'local unused = 1\nlocal t = minetest\nprint(t)\n' })
  vim.cmd.edit(game .. '/mods/b/init.lua')
  local buf = vim.api.nvim_get_current_buf()
  Wait(function() return #diagnostics(buf) > 0 end, 'diagnostics')
  for _, item in ipairs(diagnostics(buf)) do
    Ok(item.code ~= 'unused_variable', 'unused_variable is hidden')
  end
end)

Test('uses the folder that has the flint.toml', function()
  local projects = require 'luanti-tools.project'
  Eq(game .. '/mods/a', flint.root_for(projects.find(init)))
  Files('game', { ['flint.toml'] = '[formatter]\nindent_type = "Spaces"\nindent_width = 2\n' })
  Eq(game, flint.root_for(projects.find(init)))
end)

Test('formats code with the project\'s options', function()
  local err, text = Await(function(done) flint.format(init, "if x then\ny 'a'\nend\n", done) end, 'format')
  Eq(nil, err)
  Eq('if x then\n  y("a")\nend\n', text)
end)

Test('reports code it cannot format and leaves nothing behind', function()
  local err, text = Await(function(done) flint.format(init, 'if x then\n', done) end, 'format')
  Ok(err, 'an error')
  Eq(nil, text)
  Eq({}, vim.fn.readdir(vim.fn.stdpath 'data' .. '/luanti-tools/tmp'))
end)

Test('formats a buffer without touching other lines', function()
  vim.cmd.edit(init)
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { 'local a = 1', 'local  b  =  2', 'print(a, b)', "print 'x'" })
  local ns = vim.api.nvim_create_namespace 'test'
  local mark = vim.api.nvim_buf_set_extmark(buf, ns, 2, 3, {})
  flint.format_buffer()
  Wait(function() return Lines(buf)[4] == 'print("x")' end, 'formatted')
  Eq({ 'local a = 1', 'local b = 2', 'print(a, b)', 'print("x")' }, Lines(buf))
  Eq({ 2, 3 }, vim.api.nvim_buf_get_extmark_by_id(buf, ns, mark, {}))
  vim.cmd 'silent write'
end)

local function open_preview(args, opts)
  local ready
  staged.run(args, opts or {}, function() ready = true end)
  Wait(function() return ready end, 'preview: ' .. vim.inspect(Notes[#Notes]))
end

Test('previews changes and only makes them when asked', function()
  Files('game', { ['mods/a/init.lua'] = 'minetest.log("x")\n', ['mods/b/init.lua'] = 'minetest.log("y")\n' })
  vim.cmd 'silent! checktime'
  vim.cmd('edit! ' .. init)
  open_preview({ 'modernize' }, { whole = true })
  local text = table.concat(Lines(), '\n')
  Has(text, '-minetest.log("x")')
  Has(text, '+core.log("x")')
  Has(text, 'b/mods/b/init.lua')
  Eq('minetest.log("x")\n', Read(init))

  -- One file, then the rest.
  vim.fn.search 'b/mods/b/init.lua'
  vim.cmd.normal { vim.keycode '<CR>' }
  Eq('core.log("y")\n', Read(game .. '/mods/b/init.lua'))
  Eq('minetest.log("x")\n', Read(init))
  vim.cmd.normal 'a'
  Eq('core.log("x")\n', Read(init))
  Eq({}, vim.fn.readdir(vim.fn.stdpath 'data' .. '/luanti-tools/tmp'))
end)

Test('does not overwrite files that changed after the preview', function()
  Files('game', { ['mods/a/init.lua'] = 'minetest.log("x")\n' })
  vim.cmd('edit! ' .. init)
  open_preview { 'modernize' }
  Files('game', { ['mods/a/init.lua'] = 'minetest.log("changed by someone else")\n' })
  vim.cmd.normal 'a'
  Eq('minetest.log("changed by someone else")\n', Read(init))
  Has(Notes[#Notes].msg, 'it changed on disk meanwhile')
  vim.cmd.normal 'q'
  Eq({}, vim.fn.readdir(vim.fn.stdpath 'data' .. '/luanti-tools/tmp'))
end)

Test('leaves no copy behind when Neovim quits', function()
  vim.cmd('edit! ' .. init)
  open_preview { 'modernize' }
  local tmp = vim.fn.stdpath 'data' .. '/luanti-tools/tmp'
  Eq(1, #vim.fn.readdir(tmp))
  vim.api.nvim_exec_autocmds('VimLeavePre', {})
  Eq({}, vim.fn.readdir(tmp))
  vim.cmd.normal 'q'
end)

Test('wants unsaved changes to be saved first', function()
  vim.cmd('edit! ' .. init)
  vim.api.nvim_buf_set_lines(0, 0, 0, false, { '-- more' })
  staged.run({ 'modernize' }, {})
  Has(Notes[#Notes].msg, 'save mods/a/init.lua first')
  vim.cmd 'edit!'
end)

Test('lints the whole project into the quickfix list', function()
  flint.lint_project()
  Wait(function() return vim.fn.getqflist({ title = 0 }).title == 'flint lint game' end, 'quickfix')
  local items = vim.fn.getqflist()
  Ok(#items > 0, 'items')
  Has(vim.fn.bufname(items[1].bufnr), 'game/')
  vim.cmd.cclose()
end)

Test('converts files', function()
  Files('conv', { ['box.obj'] = 'o a\nv 0 0 0\nv 1 0 0\nv 1 1 0\nv 0 1 0\nv 0 0 1\nv 1 0 1\nv 1 1 1\nv 0 1 1\nf 1 2 3 4\nf 5 6 7 8\n' })
  local err = Await(function(done) flint.convert(Work .. '/conv/box.obj', Work .. '/conv/box.lua', {}, done) end, 'convert')
  Eq(nil, err)
  Ok(Read(Work .. '/conv/box.lua'), 'output')
  err = Await(function(done) flint.convert(Work .. '/conv/none.obj', Work .. '/conv/none.lua', {}, done) end, 'convert')
  Ok(err, 'an error for a missing file')
end)
