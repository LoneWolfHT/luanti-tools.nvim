-- Finds out which release added what: nvim -l scripts/since.lua <folder>
-- The folder has the lua_api.md of each release as <version>.md. Run this for a
-- new release, and commit the result.
local root = vim.fs.dirname(vim.fs.dirname(vim.fs.abspath(debug.getinfo(1, 'S').source:sub(2))))
vim.opt.rtp:prepend(root)
local apidoc, util = require 'luanti-tools.apidoc', require 'luanti-tools.util'

local versions = {}
for name in vim.fs.dir(arg[1]) do
  local version = name:match '^(%d+%.%d+%.%d+)%.md$'
  if version then versions[#versions + 1] = version end
end
table.sort(versions, function(a, b) return util.compare_versions(a, b) < 0 end)
assert(#versions > 1, 'no docs in ' .. tostring(arg[1]))

local since, first = {}, versions[1]
for _, version in ipairs(versions) do
  local doc = apidoc.parse(assert(util.read(arg[1] .. '/' .. version .. '.md')))
  local function mark(name) since[name] = since[name] or version end
  for _, entry in ipairs(doc.entries) do
    if entry.kind ~= 'section' then mark(entry.name) end
  end
  for title, fields in pairs(doc.tables) do
    for _, field in ipairs(fields) do
      mark(title .. '.' .. field.name)
    end
  end
end

local lines = {
  '-- Made by scripts/since.lua: the release that added each part of the API.',
  ('-- Anything older than %s is left out. Last release: %s.'):format(first, versions[#versions]),
  'return {',
}
for name, version in vim.spairs(since) do
  if version ~= first then lines[#lines + 1] = ('  [%q] = %q,'):format(name, (version:gsub('%.0$', ''))) end
end
lines[#lines + 1] = '}'
assert(util.write(root .. '/lua/luanti-tools/data/since.lua', table.concat(lines, '\n') .. '\n'))
print(#lines - 4 .. ' entries')
