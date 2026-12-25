-- Shows textures as text: each character is two pixels, one above the other.
local config = require 'luanti-tools.config'
local indexes = require 'luanti-tools.index'
local png = require 'luanti-tools.png'
local projects = require 'luanti-tools.project'
local util = require 'luanti-tools.util'

local M = {}
local ns = vim.api.nvim_create_namespace 'luanti-tools-preview'

---@param image luanti-tools.Image
---@return luanti-tools.Image
local function shrink(image)
  local most = math.max(1, config.options.preview.max_width)
  local scale = math.max(1, image.width / most)
  if scale == 1 then return image end
  local out = { width = math.floor(image.width / scale), height = math.max(1, math.floor(image.height / scale)), pixels = {} }
  for y = 0, out.height - 1 do
    for x = 0, out.width - 1 do
      local from = (math.floor(y * scale) * image.width + math.floor(x * scale)) * 4
      for i = 1, 4 do
        out.pixels[#out.pixels + 1] = image.pixels[from + i]
      end
    end
  end
  return out
end

---Put one picture on another, like `^` does: the bigger size counts.
---@param below luanti-tools.Image
---@param above luanti-tools.Image
---@return luanti-tools.Image
function M.overlay(below, above)
  local out = { width = math.max(below.width, above.width), height = math.max(below.height, above.height), pixels = {} }
  local function at(image, x, y, i)
    local px, py = math.floor(x * image.width / out.width), math.floor(y * image.height / out.height)
    return image.pixels[(py * image.width + px) * 4 + i]
  end
  for y = 0, out.height - 1 do
    for x = 0, out.width - 1 do
      local a, b = at(above, x, y, 4) / 255, at(below, x, y, 4) / 255
      local alpha = a + b * (1 - a)
      for i = 1, 3 do
        out.pixels[#out.pixels + 1] = alpha == 0 and 0 or math.floor((at(above, x, y, i) * a + at(below, x, y, i) * b * (1 - a)) / alpha + 0.5)
      end
      out.pixels[#out.pixels + 1] = math.floor(alpha * 255 + 0.5)
    end
  end
  return out
end

local function highlight(top, bottom)
  local name = ('LuantiPixel_%06x_%06x'):format(top, bottom)
  vim.api.nvim_set_hl(0, name, { fg = top, bg = bottom, default = true })
  return name
end

---@param buf integer
---@param image luanti-tools.Image
function M.draw(buf, image)
  image = shrink(image)
  local function color(x, y)
    local at = (y * image.width + x) * 4
    local alpha = (image.pixels[at + 4] or 0) / 255
    -- Transparent parts show a checkerboard.
    local back = (math.floor(x / 4) + math.floor(y / 4)) % 2 == 0 and 0x66 or 0x99
    local value = 0
    for i = 1, 3 do
      value = value * 256 + math.floor((image.pixels[at + i] or 0) * alpha + back * (1 - alpha) + 0.5)
    end
    return value
  end
  local lines, marks = {}, {}
  for y = 0, image.height - 1, 2 do
    lines[#lines + 1] = ('▀'):rep(image.width)
    for x = 0, image.width - 1 do
      marks[#marks + 1] = { #lines - 1, x * 3, highlight(color(x, y), color(x, y + 1)) }
    end
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, mark in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, mark[1], mark[2], { end_col = mark[2] + 3, hl_group = mark[3] })
  end
  vim.bo[buf].modifiable = false
  return image.width, #lines
end

---The picture a texture string stands for. Overlays are drawn; other modifiers are
---left out and named.
---@param text string such as `a.png^b.png^[colorize:red`
---@param textures table<string, string>
---@return luanti-tools.Image? image
---@return string[] notes
function M.compose(text, textures)
  local image, notes = nil, {}
  for part in text:gmatch '[^%^]+' do
    part = part:gsub('[()]', '')
    if part:sub(1, 1) == '[' then
      notes[#notes + 1] = 'without ' .. part:match '^%[%l*'
    elseif textures[part] then
      local layer, err = png.read(textures[part])
      if layer then
        image = image and M.overlay(image, layer) or layer
      else
        notes[#notes + 1] = part .. ': ' .. err
      end
    elseif part ~= '' then
      notes[#notes + 1] = part .. ' not found'
    end
  end
  return image, notes
end

---Show the texture under the cursor in a floating window.
function M.show()
  local project = projects.current()
  if not project then return util.warn 'not in a Luanti project' end
  local line, col = vim.api.nvim_get_current_line(), vim.api.nvim_win_get_cursor(0)[2] + 1
  local str = require('luanti-tools.server').string_at(line, col)
  local text = str and str.text or vim.fn.expand '<cfile>'
  local textures = indexes.get(project).textures
  local word = text
  if str and not text:match '^[%w_.%-^%[%]():,#=]*$' or text:find '[;,]' then
    -- In a formspec only the name under the cursor counts.
    word = nil
    for from, name, to in line:gmatch '()([%w_.-]+)()' do
      if from <= col and col < to then word = name end
    end
  end
  local image, notes = M.compose(word or '', textures)
  if not image then return util.warn(#notes > 0 and table.concat(notes, ', ') or 'no texture here') end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  local width, height = M.draw(buf, image)
  local title = (' %s  %d×%d '):format(word, image.width, image.height)
  local win = vim.api.nvim_open_win(buf, false, {
    relative = 'cursor',
    row = 1,
    col = 0,
    width = math.max(width, math.min(vim.o.columns - 4, vim.api.nvim_strwidth(title))),
    height = height,
    style = 'minimal',
    border = 'rounded',
    title = title,
    footer = #notes > 0 and ' ' .. table.concat(notes, ', ') .. ' ' or nil,
  })
  vim.wo[win].wrap = false
  vim.schedule(function()
    vim.api.nvim_create_autocmd({ 'CursorMoved', 'InsertEnter', 'BufLeave' }, {
      once = true,
      callback = function()
        if vim.api.nvim_win_is_valid(win) then vim.api.nvim_win_close(win, true) end
      end,
    })
  end)
end

function M.setup()
  if not config.options.preview.images then return end
  vim.api.nvim_create_autocmd('BufReadPost', {
    group = vim.api.nvim_create_augroup('luanti-tools-preview', { clear = true }),
    pattern = '*.png',
    callback = function(args)
      local path = util.buf_path(args.buf)
      if not path or not projects.find(path) then return end
      local image, err = png.read(path)
      if not image then return util.notify('no preview: ' .. err) end
      -- Never written back: what is in the buffer is not the file any more.
      vim.bo[args.buf].undolevels = -1
      vim.bo[args.buf].buftype = 'nowrite'
      M.draw(args.buf, image)
      vim.bo[args.buf].modified = false
      vim.bo[args.buf].filetype = 'luantiimage'
      vim.wo[0][0].wrap = false
      vim.wo[0][0].winbar = (' %s  %d×%d'):format(vim.fs.basename(path):gsub('%%', '%%%%'), image.width, image.height)
    end,
  })
end

return M
