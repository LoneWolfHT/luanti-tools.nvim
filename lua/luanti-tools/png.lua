-- A PNG decoder, so previews need no other program.
local bit = require 'bit'
local util = require 'luanti-tools.util'

local M = {}

local signature = '\137PNG\r\n\26\n'

local function u32(data, at)
  local a, b, c, d = data:byte(at, at + 3)
  if not d then error 'the file is cut off' end
  return a * 16777216 + b * 65536 + c * 256 + d
end

---Size of a PNG without decoding it.
---@param path string
---@return {width: integer, height: integer}?
function M.size(path)
  local fd = vim.uv.fs_open(path, 'r', 420)
  if not fd then return nil end
  local head = vim.uv.fs_read(fd, 24, 0)
  vim.uv.fs_close(fd)
  if not head or #head < 24 or head:sub(1, 8) ~= signature then return nil end
  return { width = u32(head, 17), height = u32(head, 21) }
end

local length_base = { 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258 }
local length_extra = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0 }
local distance_base =
  { 1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577 }
local distance_extra = { 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13 }
local code_order = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

---Huffman table: symbols by code length and code.
local function huffman(lengths, count)
  local per_length, next_code, symbols = {}, {}, {}
  for i = 0, 15 do
    per_length[i] = 0
  end
  for i = 0, count - 1 do
    per_length[lengths[i] or 0] = per_length[lengths[i] or 0] + 1
  end
  per_length[0] = 0
  local code = 0
  for i = 1, 15 do
    code = (code + per_length[i - 1]) * 2
    next_code[i] = code
  end
  for i = 0, count - 1 do
    local length = lengths[i] or 0
    if length > 0 then
      symbols[length * 65536 + next_code[length]] = i
      next_code[length] = next_code[length] + 1
    end
  end
  return symbols
end

---Decompress raw deflate data into an array of bytes.
---@param data string
---@param at integer
---@param limit integer the most bytes that may come out
local function inflate(data, at, limit)
  local out, size = {}, 0
  local hold, held = 0, 0
  local function bits(count)
    while held < count do
      local byte = data:byte(at)
      if not byte then error 'the picture data is cut off' end
      hold = hold + bit.lshift(byte, held)
      at, held = at + 1, held + 8
    end
    local value = bit.band(hold, bit.lshift(1, count) - 1)
    hold, held = bit.rshift(hold, count), held - count
    return value
  end
  local function symbol(symbols)
    local code = 0
    for length = 1, 15 do
      code = code * 2 + bits(1)
      local found = symbols[length * 65536 + code]
      if found then return found end
    end
    error 'the picture data is damaged'
  end
  local fixed_literals, fixed_distances
  repeat
    local last, kind = bits(1), bits(2)
    if kind == 0 then
      hold, held = 0, 0
      local low, high = data:byte(at, at + 1)
      if not high then error 'the picture data is cut off' end
      local count = low + high * 256
      at = at + 4
      if at + count - 1 > #data or size + count > limit then error 'the picture data is damaged' end
      for i = at, at + count - 1 do
        size = size + 1
        out[size] = data:byte(i)
      end
      at = at + count
    elseif kind == 3 then
      error 'the picture data is damaged'
    else
      local literals, distances
      if kind == 1 then
        if not fixed_literals then
          local lengths = {}
          for i = 0, 287 do
            lengths[i] = i < 144 and 8 or i < 256 and 9 or i < 280 and 7 or 8
          end
          fixed_literals = huffman(lengths, 288)
          local five = {}
          for i = 0, 29 do
            five[i] = 5
          end
          fixed_distances = huffman(five, 30)
        end
        literals, distances = fixed_literals, fixed_distances
      else
        local literal_count, distance_count, code_count = bits(5) + 257, bits(5) + 1, bits(4) + 4
        local lengths = {}
        for i = 1, code_count do
          lengths[code_order[i]] = bits(3)
        end
        local codes = huffman(lengths, 19)
        local all, count = {}, 0
        while count < literal_count + distance_count do
          local code = symbol(codes)
          local value, times = code, 1
          if code == 16 then
            value, times = all[count - 1], 3 + bits(2)
          elseif code == 17 then
            value, times = 0, 3 + bits(3)
          elseif code == 18 then
            value, times = 0, 11 + bits(7)
          end
          for _ = 1, times do
            all[count] = value
            count = count + 1
          end
        end
        literals = huffman(all, literal_count)
        local rest = {}
        for i = 0, distance_count - 1 do
          rest[i] = all[literal_count + i]
        end
        distances = huffman(rest, distance_count)
      end
      while true do
        local code = symbol(literals)
        if code < 256 then
          size = size + 1
          out[size] = code
        elseif code == 256 then
          break
        else
          local i = code - 256
          if not length_base[i] then error 'the picture data is damaged' end
          local length = length_base[i] + bits(length_extra[i])
          local d = symbol(distances) + 1
          if not distance_base[d] then error 'the picture data is damaged' end
          local distance = distance_base[d] + bits(distance_extra[d])
          if distance > size then error 'the picture data is damaged' end
          for _ = 1, length do
            size = size + 1
            out[size] = out[size - distance]
          end
        end
        if size > limit then error 'the picture data is damaged' end
      end
    end
  until last == 1
  return out, size
end

local channels = { [0] = 1, [2] = 3, [3] = 1, [4] = 2, [6] = 4 }

---@class luanti-tools.Image
---@field width integer
---@field height integer
---@field pixels integer[] red, green, blue and alpha of each pixel, by rows

---@param data string
---@return luanti-tools.Image
local function decode(data)
  if data:sub(1, 8) ~= signature then error 'this is not a PNG file' end
  local at, parts = 9, {}
  local width, height, depth, color, interlaced, palette, transparency
  while at < #data do
    local length, kind = u32(data, at), data:sub(at + 4, at + 7)
    local body = data:sub(at + 8, at + 7 + length)
    if #body < length then error 'the file is cut off' end
    if kind == 'IHDR' then
      width, height = u32(body, 1), u32(body, 5)
      depth, color, interlaced = body:byte(9), body:byte(10), body:byte(13)
    elseif kind == 'PLTE' then
      palette = body
    elseif kind == 'tRNS' then
      transparency = body
    elseif kind == 'IDAT' then
      parts[#parts + 1] = body
    elseif kind == 'IEND' then
      break
    end
    at = at + length + 12
  end
  if not width or not channels[color] or width == 0 or height == 0 then error 'the file is damaged' end
  if interlaced ~= 0 then error 'interlaced PNG files are not supported' end
  if width * height > 1048576 then error 'the picture is too big for a preview' end

  local per_pixel = channels[color] * depth
  local row_size = math.ceil(width * per_pixel / 8)
  local step = math.max(1, per_pixel / 8)
  local raw, size = inflate(table.concat(parts), 3, (row_size + 1) * height + 1024)
  if size < (row_size + 1) * height then error 'the picture data is cut off' end

  local pixels, n = {}, 0
  local previous, row = {}, {}
  for i = 1, row_size do
    previous[i] = 0
  end
  local key = {}
  if transparency and (color == 0 or color == 2) then
    for i = 1, #transparency, 2 do
      key[#key + 1] = transparency:byte(i) * 256 + transparency:byte(i + 1)
    end
  end
  local top = 2 ^ depth - 1
  for y = 0, height - 1 do
    local start = y * (row_size + 1) + 1
    local filter = raw[start]
    for i = 1, row_size do
      local value = raw[start + i]
      local left = i > step and row[i - step] or 0
      local up = previous[i]
      if filter == 1 then
        value = value + left
      elseif filter == 2 then
        value = value + up
      elseif filter == 3 then
        value = value + math.floor((left + up) / 2)
      elseif filter == 4 then
        local corner = i > step and previous[i - step] or 0
        local a, b, c = math.abs(up - corner), math.abs(left - corner), math.abs(left + up - 2 * corner)
        value = value + ((a <= b and a <= c) and left or b <= c and up or corner)
      end
      row[i] = value % 256
    end
    for x = 0, width - 1 do
      local function sample(channel)
        if depth == 8 then return row[x * channels[color] + channel] end
        if depth == 16 then
          local i = (x * channels[color] + channel - 1) * 2
          return row[i + 1] * 256 + row[i + 2]
        end
        local position = x * depth
        local byte = row[math.floor(position / 8) + 1]
        return bit.band(bit.rshift(byte, 8 - depth - position % 8), top)
      end
      local r, g, b, a
      if color == 3 then
        local i = sample(1)
        r, g, b = (palette or ''):byte(i * 3 + 1, i * 3 + 3)
        if not b then error 'the palette is damaged' end
        a = transparency and transparency:byte(i + 1) or 255
      else
        r = sample(1)
        g, b = r, r
        if color == 2 or color == 6 then
          g, b = sample(2), sample(3)
        end
        a = color == 4 and sample(2) or color == 6 and sample(4) or top
        if key[1] == r and (color == 0 or (key[2] == g and key[3] == b)) then a = 0 end
        if depth ~= 8 then
          local scale = 255 / top
          r, g, b, a = math.floor(r * scale + 0.5), math.floor(g * scale + 0.5), math.floor(b * scale + 0.5), math.floor(a * scale + 0.5)
        end
      end
      pixels[n + 1], pixels[n + 2], pixels[n + 3], pixels[n + 4] = r, g, b, a
      n = n + 4
    end
    previous, row = row, previous
  end
  return { width = width, height = height, pixels = pixels }
end

---@param data string
---@return luanti-tools.Image? image
---@return string? err
function M.decode(data)
  local ok, result = pcall(decode, data)
  if ok then return result end
  return nil, (tostring(result):gsub('^.-:%d+: ', ''))
end

---@param path string
---@return luanti-tools.Image? image
---@return string? err
function M.read(path)
  local data = util.read(path)
  if not data then return nil, 'cannot read ' .. path end
  return M.decode(data)
end

return M
