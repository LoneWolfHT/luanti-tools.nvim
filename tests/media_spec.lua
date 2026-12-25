local png = require 'luanti-tools.png'
local preview = require 'luanti-tools.preview'
require('luanti-tools').setup { flint = { bin = Tool 'FLINT', lint = false } }

if vim.fn.executable 'magick' == 1 then
  Test('decodes all kinds of PNG like ImageMagick', function()
    vim.fn.mkdir(Work .. '/png', 'p')
    local base = { 'magick', '-size', '13x9', 'gradient:red-blue', '-rotate', '30' }
    local jobs = {}
    for name, args in pairs {
      rgba = { 'PNG32:' }, rgb = { 'PNG24:' }, rgba16 = { 'PNG64:' }, rgb16 = { 'PNG48:' },
      gray = { '-colorspace', 'Gray', '-alpha', 'off', 'PNG:' },
      gray_alpha = { '-colorspace', 'Gray', '-define', 'png:color-type=4', 'PNG:' },
      palette = { '-colors', '12', 'PNG8:' },
      palette2 = { '-alpha', 'off', '-colors', '3', '-define', 'png:color-type=3', '-define', 'png:bit-depth=2', 'PNG:' },
      mono = { '-alpha', 'off', '-monochrome', '-define', 'png:color-type=0', '-define', 'png:bit-depth=1', 'PNG:' },
      stored = { '-define', 'png:compression-level=0', 'PNG32:' },
      fixed = { '-define', 'png:compression-strategy=4', 'PNG32:' },
    } do
      local path = ('%s/png/%s.png'):format(Work, name)
      args[#args] = args[#args] .. path
      jobs[name] = function()
        local made = vim.system(vim.list_extend(vim.list_extend({}, base), args)):wait()
        Eq(0, made.code, name)
        local want = vim.system({ 'magick', path, '-depth', '8', 'RGBA:-' }):wait().stdout
        local image, err = png.read(path)
        Ok(image, name .. ': ' .. tostring(err))
        Eq(#want, #image.pixels, name)
        for i = 1, #want do
          if math.abs(want:byte(i) - image.pixels[i]) > 1 then error(('%s: byte %d is %d instead of %d'):format(name, i, image.pixels[i], want:byte(i))) end
        end
      end
    end
    for _, job in vim.spairs(jobs) do job() end
  end)
else
  Skip('PNG decoding', 'no ImageMagick')
end

local dot = vim.base64.decode 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='
local mod = Files('m', { ['mod.conf'] = 'name = m\n', ['init.lua'] = 'x = { tiles = {"m_dot.png^[invert:rgb"} }\n', ['textures/m_dot.png'] = dot, ['textures/bad.png'] = dot:sub(1, 45) })

Test('refuses damaged files', function()
  Eq(nil, (png.decode(dot:sub(1, 45))))
  Eq(nil, (png.decode 'nonsense'))
  Eq(nil, (png.decode ''))
end)

Test('puts pictures on each other', function()
  local below = { width = 1, height = 1, pixels = { 255, 0, 0, 255 } }
  local above = { width = 2, height = 1, pixels = { 0, 255, 0, 255, 0, 0, 0, 0 } }
  Eq({ 0, 255, 0, 255, 255, 0, 0, 255 }, preview.overlay(below, above).pixels)
end)

Test('shows the texture under the cursor', function()
  vim.cmd.edit(mod .. '/init.lua')
  vim.api.nvim_win_set_cursor(0, { 1, 20 })
  vim.cmd 'Luanti preview'
  local floats = vim.tbl_filter(function(win) return vim.api.nvim_win_get_config(win).relative ~= '' end, vim.api.nvim_list_wins())
  Eq(1, #floats, vim.inspect(Notes[#Notes]))
  Eq({ '▀' }, Lines(vim.api.nvim_win_get_buf(floats[1])))
  vim.api.nvim_win_close(floats[1], true)
end)

Test('opens pictures as pictures and never writes them', function()
  local path = mod .. '/textures/m_dot.png'
  vim.cmd.edit(path)
  Eq({ '▀' }, Lines())
  Eq(false, vim.bo.modified)
  Eq(false, (pcall(vim.cmd, 'write')))
  pcall(vim.cmd, 'silent! write!')
  pcall(vim.cmd, 'silent! wall!')
  Eq(dot, Read(path))
end)

if not Tool 'FLINT' then return Skip('schematics', 'no flint') end
local flint = require 'luanti-tools.flint'

local we = '5:return {{["x"]=0,["y"]=0,["z"]=0,["name"]="m:a",["param2"]=3},{["x"]=1,["y"]=2,["z"]=0,["name"]="m:b"}}'
Files('m', { ['schems/s.we'] = we, ['schems/video.mts'] = 'not a schematic\n' })
local mts = mod .. '/schems/s.mts'
Eq(nil, (Await(function(done) flint.convert(mod .. '/schems/s.we', mts, {}, done) end)))

Test('edits a schematic as text', function()
  vim.cmd.edit(mts)
  Eq('lua', vim.bo.filetype)
  local before = Lines()
  Has(table.concat(before, '\n'), 'm:a')
  Eq(false, vim.bo.modified)
  -- Undo must not lead back to the binary text.
  pcall(vim.cmd, 'silent! undo')
  Eq(before, Lines())

  vim.cmd 'silent %s/m:a/m:changed/g'
  vim.cmd 'silent write'
  Eq(false, vim.bo.modified, vim.inspect(Notes[#Notes]))
  Eq('MTSM', Read(mts):sub(1, 4))
  local want = Lines()
  vim.cmd 'bwipeout!'
  vim.cmd.edit(mts)
  Eq(want, Lines())
end)

Test('keeps the file when the text is broken', function()
  local before = Read(mts)
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'nonsense' })
  vim.cmd 'silent! write'
  Has(Notes[#Notes].msg, 'not saved')
  Eq(true, vim.bo.modified)
  Eq(before, Read(mts))
  vim.cmd 'silent edit!'
  Eq('lua', vim.bo.filetype)
  Has(table.concat(Lines(), '\n'), 'm:changed')
end)

Test('does not overwrite a schematic that changed on disk', function()
  Files('m', { ['schems/s.mts'] = 'someone else' })
  vim.cmd 'silent! write'
  Has(Notes[#Notes].msg, 'changed on disk')
  Eq('someone else', Read(mts))
end)

Test('leaves other .mts files alone', function()
  vim.cmd('edit! ' .. mod .. '/schems/video.mts')
  Eq({ 'not a schematic' }, Lines())
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'changed' })
  vim.cmd 'silent write'
  Eq('changed\n', Read(mod .. '/schems/video.mts'))
end)

Test('does not turn big schematics into text', function()
  local err = Await(function(done) flint.convert(mod .. '/schems/s.we', mod .. '/schems/big.mts', {}, done) end)
  Eq(nil, err)
  require('luanti-tools.schematic').max_size = 10
  local before = Read(mod .. '/schems/big.mts')
  vim.cmd('edit! ' .. mod .. '/schems/big.mts')
  Eq('', vim.bo.buftype)
  Has(Notes[#Notes].msg, 'too big')
  Eq(before, Read(mod .. '/schems/big.mts'))
end)
