-- Alt+O：在 C/C++ 源文件与头文件之间切换。
-- 适配 UE 风格布局：模块/Private/Foo.cpp ↔ 模块/Public/Foo.h（子目录尽量镜像）。
-- 查找顺序：同目录 → Private/Public 路径镜像 → 模块根 Public/Private 内同名文件。
-- 不依赖 LSP；找不到或候选过多时会提示/让用户选择。

local M = {}

local SOURCE_EXT = { "cpp", "cc", "cxx", "c", "c++" }
local HEADER_EXT = { "h", "hpp", "hh", "hxx", "inl" }

local function is_file(path)
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and stat.type == "file"
end

local function is_dir(path)
  local stat = vim.uv.fs_stat(path)
  return stat ~= nil and stat.type == "directory"
end

local function contains(list, value)
  for _, item in ipairs(list) do
    if item == value then
      return true
    end
  end
  return false
end

-- 当前扩展名对应的目标扩展名集合；不是 C/C++ 文件时返回 nil
local function alt_extensions(ext)
  ext = ext:lower()
  if contains(SOURCE_EXT, ext) then
    return HEADER_EXT
  end
  if contains(HEADER_EXT, ext) then
    return SOURCE_EXT
  end
end

-- 向上找最近的、同时包含 Public 和 Private 子目录的模块根
local function module_root(dir)
  local current = dir
  for _ = 1, 8 do
    if is_dir(current .. "/Public") and is_dir(current .. "/Private") then
      return current
    end
    local parent = vim.fs.dirname(current)
    if not parent or parent == current then
      break
    end
    current = parent
  end
end

-- Private/Public 路径镜像：只替换最靠右（最接近文件）的那一层，保留其余子路径
local function mirrored_dirs(dir)
  local parts = vim.split(dir, "/", { plain = true })
  local results = {}
  for i = #parts, 1, -1 do
    local lower = parts[i]:lower()
    if lower == "private" or lower == "public" then
      local copy = vim.deepcopy(parts)
      copy[i] = lower == "private" and "Public" or "Private"
      results[#results + 1] = table.concat(copy, "/")
    end
  end
  return results
end

-- 在指定目录列表中查找同名不同扩展名的文件，返回去重后的候选路径
local function find_in_dirs(dirs, base, extensions)
  local seen = {}
  local found = {}
  for _, dir in ipairs(dirs) do
    for _, ext in ipairs(extensions) do
      local candidate = dir .. "/" .. base .. "." .. ext
      if is_file(candidate) and not seen[candidate] then
        seen[candidate] = true
        found[#found + 1] = vim.fs.normalize(candidate)
      end
    end
  end
  return found
end

-- 在模块根下递归查找同名文件（仅作为兜底，避免每次按键都扫目录树）
local function search_module(module, base, extensions)
  local names = {}
  for _, ext in ipairs(extensions) do
    names[#names + 1] = base .. "." .. ext
  end

  local found = {}
  for _, sub in ipairs({ "Public", "Private" }) do
    local dir = module .. "/" .. sub
    if is_dir(dir) then
      vim.list_extend(found, vim.fs.find(names, { path = dir, type = "file", limit = 50 }))
    end
  end
  return found
end

local function same_path(a, b)
  a = vim.fs.normalize(a)
  b = vim.fs.normalize(b)
  if vim.fn.has("win32") == 1 then
    return a:lower() == b:lower()
  end
  return a == b
end

-- 目标文件已打开时直接切换过去（保留窗口与视图），否则用 :edit 打开
local function open_target(path)
  local current_buf = vim.api.nvim_get_current_buf()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if buf ~= current_buf and vim.api.nvim_buf_is_loaded(buf) then
      local name = vim.api.nvim_buf_get_name(buf)
      if name ~= "" and same_path(name, path) then
        local ok = pcall(vim.api.nvim_win_set_buf, 0, buf)
        if ok then
          return true
        end
        break
      end
    end
  end

  local ok, err = pcall(vim.cmd, "edit " .. vim.fn.fnameescape(path))
  if not ok then
    vim.notify("切换文件失败: " .. tostring(err), vim.log.levels.ERROR)
    return false
  end
  return true
end

local function find_candidates(path)
  local name = vim.fs.basename(path)
  local ext = name:match("%.([^%.]+)$")
  if not ext then
    return nil, "当前文件没有扩展名"
  end

  local extensions = alt_extensions(ext)
  if not extensions then
    return nil, "当前文件不是 C/C++ 源文件或头文件"
  end

  local base = name:sub(1, #name - #ext - 1)
  local dir = vim.fs.dirname(path)

  -- 1. 同目录换扩展名
  local candidates = find_in_dirs({ dir }, base, extensions)
  if #candidates > 0 then
    return candidates
  end

  -- 2. Private/Public 路径镜像
  candidates = find_in_dirs(mirrored_dirs(dir), base, extensions)
  if #candidates > 0 then
    return candidates
  end

  -- 3. 模块根 Public/Private 递归查找
  local module = module_root(dir)
  if module then
    candidates = search_module(module, base, extensions)
    if #candidates > 0 then
      return candidates
    end
  end

  return nil, "未找到对应的源文件/头文件"
end

function M.switch()
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" then
    vim.notify("当前缓冲区没有关联文件", vim.log.levels.WARN)
    return
  end

  path = vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
  local candidates, err = find_candidates(path)
  if not candidates then
    vim.notify(err, vim.log.levels.WARN)
    return
  end

  if #candidates == 1 then
    open_target(candidates[1])
    return
  end

  vim.ui.select(candidates, { prompt = "选择对应文件:" }, function(choice)
    if choice then
      open_target(choice)
    end
  end)
end

return M
