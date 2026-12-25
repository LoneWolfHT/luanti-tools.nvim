local docs = require 'luanti-tools.docs'
local projects = require 'luanti-tools.project'
local types = require 'luanti-tools.types'
local api = dofile(vim.env.LT_ROOT .. '/tests/fixture.lua') '5.18.1'
require('luanti-tools').setup()

local game = Files('game', {
  ['game.conf'] = 'title = T\nmin_minetest_version = 5.4\n',
  ['mods/pack/modpack.conf'] = 'name = pack\n',
  ['mods/pack/a/mod.conf'] = 'name = a\nmin_minetest_version = 5.10\ndescription = """\nx = y\n"""\n',
  ['mods/pack/a/init.lua'] = 'core.get_node(pos)\nplayer:get_pos()\nx:set_hp(1)\n',
  ['mods/bare/init.lua'] = '',
  ['other/init.lua'] = '',
})

Test('finds packages', function()
  local project = Ok(projects.find(game .. '/mods/pack/a/init.lua'))
  Eq({ 'mod', 'modpack', 'game' }, vim.tbl_map(function(p) return p.kind end, project.packages))
  Eq(game, project.root)
  Eq('a', project.mod.name)
  Eq('5.10', projects.min_version(project))
  Eq('bare', projects.find(game .. '/mods/bare/init.lua').mod.name)
  Eq({ 'a', 'bare' }, (function(own)
    local names = vim.tbl_keys(own)
    table.sort(names)
    return names
  end)(projects.mods(project)))
  Files('plain', { ['init.lua'] = '' })
  Eq(nil, projects.find(Work .. '/plain/init.lua'))
end)

Test('reads conf blocks', function()
  Eq({ name = 'a', description = 'x = y\nz', b = '1' }, projects.parse_conf 'name = a\n# c = d\ndescription = """\nx = y\nz\n"""\nb=1')
end)

Test('parses the docs', function()
  local doc = Ok(docs.get '5.18.1')
  Has(doc.by_name['core.get_node'].text, 'Never returns')
  Eq('core.long_one(first, second)', doc.by_name['core.long_one'].sig)
  Ok(doc.by_name['core.get_inventory'], 'a function in a paragraph')
  Eq('element', doc.by_name.label.kind)
  Eq('modifier', doc.by_name.colorize.kind)
  Eq({ 'drawtype', 'visual_scale', 'on_rightclick' }, vim.tbl_map(function(f) return f.name end, doc.tables['Node definition']))
end)

Test('finds names as they stand in code', function()
  local doc = Ok(docs.get '5.18.1')
  Eq('core.get_node', docs.find(doc, 'minetest.get_node')[1].name)
  Eq('ObjectRef:set_hp', docs.find(doc, 'player:set_hp')[1].name)
  Eq(2, #docs.find(doc, 'player:get_pos'))
end)

Test('opens the docs for the name under the cursor, always in one window', function()
  vim.cmd.edit(game .. '/mods/pack/a/init.lua')
  vim.api.nvim_win_set_cursor(0, { 1, 8 })
  vim.cmd 'Luanti lookup'
  Has(vim.api.nvim_get_current_line(), 'core.get_node(pos)')
  Eq(false, vim.bo.modifiable)
  Eq('markdown', vim.bo.filetype)
  vim.cmd.wincmd 'p'
  vim.api.nvim_win_set_cursor(0, { 3, 3 })
  vim.cmd 'Luanti lookup'
  Has(vim.api.nvim_get_current_line(), 'set_hp')
  Eq(2, #vim.api.nvim_tabpage_list_wins(0))
  vim.cmd.only()
end)

Test('lets a project have its own version', function()
  dofile(vim.env.LT_ROOT .. '/tests/fixture.lua') '5.9.0'
  vim.cmd.edit(game .. '/mods/pack/a/init.lua')
  local project = projects.current()
  vim.cmd 'Luanti docs-version 5.9.0'
  Eq('5.9.0', docs.version(project))
  Eq('5.9.0', require('luanti-tools.util').state().docs[game])
  vim.cmd 'Luanti docs-version default'
  Eq('5.18.1', docs.version(project))
end)

Test('all signatures can be read', function() Ok(vim.tbl_count(types.signatures()) > 600) end)

Test('writes type definitions', function()
  local dir = Ok(types.ensure('5.18.1', api))
  local core = Read(dir .. '/core.lua')
  Has(core, '---@param pos luanti.Pos\n---@return luanti.MapNode\nfunction core.get_node(pos) end')
  Has(core, '---@deprecated\nfunction core.old_thing() end')
  Has(Read(dir .. '/classes.lua'), 'function ObjectRef:set_hp(hp, reason) end')
  Has(Read(dir .. '/definitions.lua'), '---@field drawtype? luanti.DrawType')
end)

if not Tool 'LUA_LS' then return Skip('lua_ls', 'no lua-language-server') end

Test('lua_ls gets the types, and loads the project only once', function()
  local settings_sent = 0
  vim.lsp.config('lua_ls', {
    cmd = { Tool 'LUA_LS', '--logpath=' .. Work .. '/log' },
    filetypes = { 'lua' },
    root_markers = { '.luarc.json', 'game.conf' },
    settings = { Lua = { workspace = { library = { vim.env.VIMRUNTIME, '/kept' } } } },
  })
  vim.lsp.enable 'lua_ls'
  vim.api.nvim_create_autocmd('LspNotify', { callback = function(args)
    if args.data.method == 'workspace/didChangeConfiguration' then settings_sent = settings_sent + 1 end
  end })
  Files('game', { ['mods/pack/a/typed.lua'] = 'local node = core.get_node({x = 1, y = 2, z = 3})\nlocal n = node.name\ncore.nonsense()\n' })
  vim.cmd.edit(game .. '/mods/pack/a/typed.lua')
  local buf = vim.api.nvim_get_current_buf()
  -- Before VimEnter, enabled servers do not start by themselves.
  if #vim.lsp.get_clients { name = 'lua_ls', bufnr = buf } == 0 then vim.cmd.doautoall 'nvim.lsp.enable FileType' end
  Wait(function() return #vim.lsp.get_clients { name = 'lua_ls', bufnr = buf } > 0 end, 'lua_ls')
  local client = vim.lsp.get_clients({ name = 'lua_ls', bufnr = buf })[1]
  Eq({ '/kept', vim.fn.stdpath 'data' .. '/luanti-tools/types/5.18.1' }, client.settings.Lua.workspace.library)
  Wait(function() return vim.iter(vim.diagnostic.get(buf)):any(function(d) return d.message:match 'nonsense' end) end, 'a diagnostic for an unknown function', 30000)
  local result = client:request_sync('textDocument/hover', { textDocument = { uri = vim.uri_from_bufnr(buf) }, position = { line = 1, character = 17 } }, 10000, buf)
  Has(vim.inspect(result.result), 'string')
  Ok(settings_sent <= 2, 'settings were sent ' .. settings_sent .. ' times')
  client:stop(true)
end)
