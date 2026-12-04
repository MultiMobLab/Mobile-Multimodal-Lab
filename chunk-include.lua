-- chunk-include.lua
-- Usage (works for .py, .R, ... and .ipynb):
--   ```{.python include-chunk="path/to/file.ipynb" chunk="video-lsl-push"}
--   ```
-- Without chunk=, includes the whole file (all code cells for notebooks),
-- with chunk markers and Quarto "#|" option lines removed.

local function escape(s)
  return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

local function read_file(path)
  local fh = io.open(path, "r")
  if not fh then return nil end
  local s = fh:read("a")
  fh:close()
  return s
end

local function notebook_code(content)
  local nb = pandoc.json.decode(content, false)
  local parts = {}
  for _, cell in ipairs(nb.cells or {}) do
    if cell.cell_type == "code" then
      local src = cell.source
      if type(src) == "table" then src = table.concat(src) end
      table.insert(parts, src)
    end
  end
  return table.concat(parts, "\n")
end

function CodeBlock(cb)
  local path = cb.attributes["include-chunk"]
  if not path then return nil end
  local name = cb.attributes["chunk"]

  local content = read_file(path)
  if not content then
    io.stderr:write("chunk-include: cannot open " .. path .. "\n")
    return nil
  end
  if path:match("%.ipynb$") then
    content = notebook_code(content)
  end

  local start_pat = name and ("^%s*#%s*<chunk:%s*" .. escape(name) .. "%s*>") or nil
  local lines, inside, found = {}, (name == nil), false

  for line in (content .. "\n"):gmatch("(.-)\r?\n") do
    if start_pat and line:match(start_pat) then
      inside, found = true, true
    elseif line:match("^%s*#%s*</chunk>") then
      if name and inside then break end
    elseif line:match("^%s*#%s*<chunk:") or line:match("^%s*#|") then
      -- skip other chunk markers and Quarto cell options
    elseif inside then
      table.insert(lines, line)
    end
  end

  if name and not found then
    io.stderr:write("chunk-include: chunk '" .. name .. "' not found in " .. path .. "\n")
  end

  cb.text = table.concat(lines, "\n")
  cb.attributes["include-chunk"] = nil
  cb.attributes["chunk"] = nil
  return cb
end