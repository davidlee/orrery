-- A paged rows source writes a snapshot into a private directory. Host calls
-- are supplied by the panel so the load, including late replies, can be tested.
local M = {}
local MAX_BYTES = 256 * 1024
local MAX_ROWS = 512

function M.fetch(host, rows, argv, before, awaited, take, done)
  local directory
  local function finish(value, problem)
    if directory then
      host.runAsync({ "rm", "-rf", "--", directory })
    end
    if awaited() then
      take(value, problem)
    end
    done()
  end

  local function run(args, success)
    if not host.runAsync(args, function(result)
      local problem = rows.replyProblem(result)
      if problem then
        finish(nil, problem)
      else
        success(result.stdout or "")
      end
    end) then
      finish(nil, "could not start: " .. args[1])
    end
  end

  if not awaited() then
    finish()
    return
  end
  run({ "mktemp", "-d", "/tmp/orrery-picker.XXXXXXXXXX" }, function(stdout)
    directory = string.match(stdout, "^(/tmp/orrery%-picker%.[%w]+)\n?$")
    if not directory then
      finish(nil, "could not make page directory")
      return
    end
    if not awaited() then
      finish()
      return
    end
    local source = table.clone(argv)
    table.insert(source, directory)
    run(source, function(manifest)
      local pages = tonumber(string.match(manifest, "^%s*(%d+)%s*$") or "")
      if not pages or pages >= math.huge then
        finish(nil, "bad page count")
        return
      end
      local items, seen, same = {}, {}, before ~= nil
      local function read(index)
        if not awaited() then
          finish()
        elseif index > pages then
          finish(same and #before == #items and before or items)
        elseif not host.readFileAsync(directory .. "/" .. index .. ".json", function(raw, err)
          if not awaited() then
            finish()
            return
          end
          if not raw or #raw > MAX_BYTES then
            finish(nil, "page " .. index .. ": " .. (err or "too large"))
            return
          end
          local first = #items + 1
          local value, problem = rows.sourceItems(raw, host.json.decode, items, seen, MAX_ROWS)
          if not value then
            finish(nil, "page " .. index .. ": " .. problem)
            return
          end
          same = same and rows.same(before, items, first, #items)
          read(index + 1)
        end) then
          finish(nil, "could not read page " .. index)
        end
      end
      read(1)
    end)
  end)
end

return M
