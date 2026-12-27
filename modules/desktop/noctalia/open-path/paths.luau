local MAX_COMPLETIONS = 30

local paths = {}

-- 絶対パスにする。パスとして読めない入力は nil
local function parse(text)
  local path = text:match("^%s*(.-)%s*$")
  path = path:match("^'(.*)'$") or path:match('^"(.*)"$') or path

  local uriPath = path:match("^file://(/.*)$")
  if uriPath then
    path = uriPath:gsub("%%(%x%x)", function(hex)
      return string.char(tonumber(hex, 16))
    end)
  end

  if path == "~" or path:sub(1, 2) == "~/" then
    path = noctalia.expandPath(path)
  end
  return path:sub(1, 1) == "/" and path or nil
end

local function row(path, score)
  local info = noctalia.fileInfo(path)
  return {
    id = path,
    title = path:match("([^/]+)/*$") or path,
    subtitle = path,
    glyph = info and info.isDir and "folder" or "file",
    score = score,
  }
end

function paths.results(text)
  local path = parse(text)
  if path == nil then
    return {}
  end

  local rows = {}
  if noctalia.fileExists(path) then
    table.insert(rows, row(path, 2))
  end

  local dir, base = path:match("^(.*/)([^/]*)$")
  local names = {}
  for _, name in noctalia.listDir(dir) or {} do
    local hidden = name:sub(1, 1) == "." and base:sub(1, 1) ~= "."
    if name ~= base and not hidden and name:lower():sub(1, #base) == base:lower() then
      table.insert(names, name)
    end
  end
  table.sort(names)
  for i = 1, math.min(#names, MAX_COMPLETIONS) do
    table.insert(rows, row(dir .. names[i], 1))
  end
  return rows
end

function paths.open(path)
  -- noctalia.openPath は noctalia.service の中で起動するので、再起動にアプリを巻き込む
  noctalia.runAsync({
    "systemd-run",
    "--user",
    "--scope",
    "--collect",
    "--quiet",
    "--slice=app.slice",
    "--",
    "xdg-open",
    path,
  })
end

return paths
