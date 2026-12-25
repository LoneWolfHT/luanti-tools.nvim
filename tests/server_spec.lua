dofile(vim.env.LT_ROOT .. '/tests/fixture.lua') '5.18.1'
require('luanti-tools').setup { flint = { lint = false } }
local formspec = require 'luanti-tools.formspec'
local index = require 'luanti-tools.index'

local png = vim.base64.decode 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='
local game = Files('game', {
  ['game.conf'] = 'title = T\n',
  ['mods/a/mod.conf'] = 'name = a\ndepends = b\n',
  ['mods/a/settingtypes.txt'] = '# Whether it is on.\na_on (On) bool true\n',
  ['mods/a/init.lua'] = [[
local modname = core.get_current_modname()
core.register_node("a:stone", { tiles = {"a_stone.png"}, groups = { cracky = 3, my_group = 1 } })
core.register_craftitem(modname .. ":gem", {})
core.register_tool(':b:pick', {})
core.register_node("a:wool_" .. color, {})
dofile(core.get_modpath("a") .. "/other.lua")
]],
  ['mods/a/other.lua'] = '',
  ['mods/a/textures/a_stone.png'] = png,
  ['mods/a/sounds/a_dig.1.ogg'] = '',
  ['mods/a/models/a_chair.obj'] = '',
  ['mods/b/mod.conf'] = 'name = b\n',
  ['mods/b/init.lua'] = '',
  ['luanti.conf'] = 'movement_speed = 50\nmode = slow\nfly = maybe\ncount = 2.5\nunknown = x\n',
})

Test('indexes a project', function()
  local got = index.get(Ok(require('luanti-tools.project').find(game)))
  Eq({ 'a:gem', 'a:stone', 'b:pick' }, vim.fn.sort(vim.tbl_keys(got.items)))
  Eq(2, got.items['a:stone'].line)
  Eq(4, got.items['b:pick'].line)
  Ok(got.textures['a_stone.png'] and got.sounds.a_dig and got.models['a_chair.obj'] and got.groups.my_group, 'media and groups')
  Eq('Whether it is on.', got.settings.a_on.text)
end)

---Ask the server with the cursor at `|`.
local function at(method, text, file)
  local lines = vim.split(text, '\n')
  local position
  for i, line in ipairs(lines) do
    local bar = line:find('|', 1, true)
    if bar then
      lines[i] = line:sub(1, bar - 1) .. line:sub(bar + 1)
      position = { line = i - 1, character = bar - 1 }
    end
  end
  vim.cmd('silent edit! ' .. game .. '/' .. (file or 'mods/a/test.lua'))
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  Wait(function() return #vim.lsp.get_clients { name = 'luanti-tools', bufnr = buf } > 0 end, 'the server')
  local client = vim.lsp.get_clients({ name = 'luanti-tools', bufnr = buf })[1]
  local response = Ok(client:request_sync('textDocument/' .. method, { textDocument = { uri = vim.uri_from_bufnr(buf) }, position = position }, 5000, buf))
  Eq(nil, response.err)
  vim.bo[buf].modified = false
  return response.result, lines
end

local function labels(...)
  local result = at('completion', ...)
  return vim.fn.sort(vim.tbl_map(function(item) return item.label end, result and result.items or {}))
end

Test('completes names by what is expected', function()
  Eq({ 'a:gem', 'a:stone', 'b:pick' }, labels 'core.set_node(pos, {name = "a:|"})')
  Eq({ 'a:gem', 'a:stone', 'b:pick' }, labels 'local r = {\n  output = "|",\n}')
  Eq({ 'a_stone.png' }, labels 'core.register_node("a:x", {\n  tiles = {\n    "x.png",\n    "a_|",\n  },\n})')
  Eq({ 'a_stone.png' }, labels 'core.register_craftitem("a:x", { description = "y", inventory_image = "x.png^|" })')
  Eq({ 'a_dig' }, labels 'core.sound_play("|", {})')
  Eq({ 'a_chair.obj' }, labels 'x = { mesh = "|" }')
  Eq({ 'a', 'b' }, labels 'core.get_modpath("|")')
  Eq({ 'a_on' }, labels 'core.settings:get_bool("|")')
  Eq({ 'cracky', 'my_group' }, labels 'core.get_item_group(name, "|")')
  Eq({ 'cracky', 'my_group' }, labels 'recipe = {"group:|"}')
  Eq({ 'colorize' }, labels 'x = { tiles = {"a.png^[|"} }')
  Eq({ 'button', 'label' }, labels 'local fs = "size[8,8]la|"')
  Eq({ 'a_stone.png' }, labels 'local fs = "size[8,8]image[0,0;1,1;a_|]"')
end)

Test('stays quiet in other strings and in comments', function()
  Eq({}, labels 'print("hello |")')
  Eq({}, labels '-- "a:|"')
  Eq({}, labels 'local x = |')
end)

Test('replaces only the name being typed', function()
  local result = at('completion', 'x = { tiles = {"ü.png^a_st|"} }')
  Eq({ line = 0, character = 23 }, result.items[1].textEdit.range.start)
end)

Test('goes to definitions', function()
  local result = at('definition', 'core.set_node(pos, {name = "a:sto|ne"})')
  Eq(vim.uri_from_fname(game .. '/mods/a/init.lua'), result.uri)
  Eq(1, result.range.start.line)
  Eq(vim.uri_from_fname(game .. '/mods/a/textures/a_stone.png'), at('definition', 'x = { tiles = {"a_sto|ne.png^[invert:rgb"} }').uri)
  Eq(vim.uri_from_fname(game .. '/mods/a/other.lua'), at('definition', 'dofile(core.get_modpath("a") .. "/oth|er.lua")').uri)
  Eq(vim.uri_from_fname(game .. '/mods/a/settingtypes.txt'), at('definition', 'core.settings:get("a_|on")').uri)
  Eq(vim.uri_from_fname(game .. '/mods/b/mod.conf'), at('definition', 'name = a\ndepends = |b', 'mods/a/mod.conf').uri)
end)

Test('explains names', function()
  Has(at('hover', 'local fs = "size[8,8]lab|el[0,0;x]"').contents.value, 'Shows a label')
  Has(at('hover', 'x = { tiles = {"a_sto|ne.png"} }').contents.value, '1×1 pixels')
  Has(at('hover', 'min_mine|test_version = 5.4', 'mods/a/mod.conf').contents.value, 'Oldest version')
end)

Test('completes configuration files', function()
  Ok(vim.list_contains(labels('na|', 'mods/a/mod.conf'), 'depends'), 'keys')
  Eq({ 'a', 'b' }, labels('depends = a, |', 'mods/a/mod.conf'))
  Eq({ 'fast', 'slow' }, labels('mode = |', 'minetest.conf'))
  Ok(vim.list_contains(labels('mo|', 'minetest.conf'), 'movement_speed'), 'settings')
  Ok(vim.list_contains(labels('x (Title (nested)) |', 'mods/a/settingtypes.txt'), 'enum'), 'types')
end)

Test('checks the values of a minetest.conf', function()
  vim.cmd('silent edit! ' .. game .. '/luanti.conf')
  local buf = vim.api.nvim_get_current_buf()
  Eq('luanticonf', vim.bo[buf].filetype)
  vim.wait(3000, function() return #vim.diagnostic.get(buf) == 3 end)
  local by_line = {}
  for _, item in ipairs(vim.diagnostic.get(buf)) do
    by_line[item.lnum] = item.message
  end
  Eq({ [0] = '`movement_speed` should be at most 10.0', [2] = '`fly` should be true or false', [3] = '`count` should be a whole number' }, by_line)
end)

local function kinds(text, inside)
  return vim.tbl_map(function(token) return token[1] .. ':' .. text:sub(token[2] + 1, token[3]) end, (formspec.lex(text, inside or false)))
end

Test('splits formspecs', function()
  Eq({ 'element:label', 'bracket:[', 'number:0', 'delimiter:,', 'number:1.5', 'delimiter:;', 'text:a', 'text:b', 'bracket:]' }, kinds 'label[0,1.5;a\\\\;b]')
  Eq({ 'unknown:lable', 'bracket:[', 'bracket:]' }, kinds 'lable[]')
  Eq({ 'text:x', 'bracket:]', 'element:label', 'bracket:[' }, kinds('x]label[', true))
end)

Test('highlights formspecs over several strings', function()
  vim.cmd('silent edit! ' .. game .. '/mods/a/fs.lua')
  local buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, {
    'local a = "label[0," .. y .. ";" .. text .. "]" ..',
    '  "button[1,2;3,4;ok;OK]"',
    'local b = { "size[8,8]", "real_coordinates[true]", other = "not[this]" }',
    'local c = "just [text] here"',
    'local d = [[size[1,1]',
    '  label[0,0;x] ]]',
  })
  local got = {}
  for _, token in ipairs(formspec.tokens(buf, 0, 6)) do
    got[#got + 1] = ('%d %s %s'):format(token.row, token.kind, vim.api.nvim_buf_get_text(buf, token.row, token.col, token.end_row, token.end_col, {})[1])
  end
  for _, want in ipairs { '0 element label', '0 delimiter ;', '0 bracket ]', '1 element button', '1 number 4', '2 element size', '2 element real_coordinates', '4 element size', '5 element label', '5 text x' } do
    Ok(vim.list_contains(got, want), want .. ' is missing in ' .. vim.inspect(got))
  end
  for _, token in ipairs(got) do
    Ok(not token:match '^3' and not token:match 'not$' and not token:match 'unknown', token)
  end
  vim.bo[buf].modified = false
end)
