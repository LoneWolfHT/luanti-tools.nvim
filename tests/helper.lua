-- Globals for the specs.
local failures, passed, skipped = {}, 0, 0
local function say(text) io.stdout:write(text .. '\n') end

function Test(name, fn)
  local ok, err = xpcall(fn, debug.traceback)
  if ok then
    passed = passed + 1
  else
    failures[#failures + 1] = name
    say(('FAIL %s\n  %s'):format(name, tostring(err):gsub('\n', '\n  ')))
  end
end

function Skip(name, why)
  skipped = skipped + 1
  say(('SKIPPED %s: %s'):format(name, why))
end

function Eq(expected, actual, what)
  if not vim.deep_equal(expected, actual) then
    error(('%sexpected %s\ngot %s'):format(what and what .. ': ' or '', vim.inspect(expected), vim.inspect(actual)), 2)
  end
end

function Ok(value, what)
  if not value then error(what or 'expected a true value', 2) end
  return value
end

function Has(text, part)
  if not tostring(text):find(part, 1, true) then error(('%s\nis missing in\n%s'):format(part, tostring(text)), 2) end
end

function Wait(fn, what, ms)
  if not vim.wait(ms or 10000, fn, 10) then error('timed out: ' .. (what or ''), 2) end
end

---Run something that calls back once, and return what it was called with.
function Await(fn, what)
  local result
  fn(function(...) result = { n = select('#', ...), ... } end)
  Wait(function() return result ~= nil end, what)
  return unpack(result, 1, result.n)
end

Work = vim.uv.fs_realpath(vim.env.LT_WORK)

---Write files below the test's folder: `Files('game', { ['mods/a/mod.conf'] = '...' })`.
function Files(dir, files)
  for name, text in pairs(files) do
    local path = ('%s/%s/%s'):format(Work, dir, name)
    vim.fn.mkdir(vim.fs.dirname(path), 'p')
    local fd = assert(io.open(path, 'wb'))
    fd:write(text)
    fd:close()
  end
  return Work .. '/' .. dir
end

function Read(path)
  local fd = io.open(path, 'rb')
  if not fd then return nil end
  local text = fd:read '*a'
  fd:close()
  return text
end

function Lines(buf) return vim.api.nvim_buf_get_lines(buf or 0, 0, -1, false) end

---Messages shown with vim.notify.
Notes = {}
vim.notify = function(msg, level) Notes[#Notes + 1] = { msg = msg, level = level or vim.log.levels.INFO } end

function Tool(name)
  local path = vim.env[name]
  return path and path ~= '' and path or nil
end

function Run(name)
  local ok, err = xpcall(dofile, debug.traceback, ('%s/tests/%s_spec.lua'):format(vim.env.LT_ROOT, name))
  if not ok then
    failures[#failures + 1] = name
    say('SPEC ERROR ' .. tostring(err))
  end
  if vim.v.errmsg ~= '' and #failures > 0 then say('v:errmsg: ' .. vim.v.errmsg) end
  say(('%d passed, %d failed, %d skipped'):format(passed, #failures, skipped))
  vim.cmd(#failures > 0 and 'cquit!' or 'qa!')
end
