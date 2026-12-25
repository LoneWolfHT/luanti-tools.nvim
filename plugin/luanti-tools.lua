if vim.g.loaded_luanti_tools then return end
vim.g.loaded_luanti_tools = true

---A debug.txt is only Luanti's if it looks like it.
local function log(_, buf)
  local line = vim.api.nvim_buf_get_lines(buf, 0, 6, false)
  local text = table.concat(line, '\n')
  if text:find 'Separator' or text:match '%d%d:%d%d:%d%d: %u+%[%w+%]:' then return 'luantilog' end
  return 'text'
end

vim.filetype.add {
  filename = {
    ['mod.conf'] = 'luanticonf',
    ['modpack.conf'] = 'luanticonf',
    ['game.conf'] = 'luanticonf',
    ['texture_pack.conf'] = 'luanticonf',
    ['minetest.conf'] = 'luanticonf',
    ['luanti.conf'] = 'luanticonf',
    ['minetest.conf.example'] = 'luanticonf',
    ['world.mt'] = 'luanticonf',
    ['settingtypes.txt'] = 'luantisettings',
    ['debug.txt'] = log,
  },
}
