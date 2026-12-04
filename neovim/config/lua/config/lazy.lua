-- Ondara's LazyVim setup: lazy.nvim, LazyVim, the extras for Ondara's
-- languages, the AI tools turned on in Ondara's installer, then your plugins.
-- Extras you turn on with :LazyExtras load as well (LazyVim keeps those in
-- lazyvim.json).

local config = vim.fn.stdpath("config")
local data = vim.fn.stdpath("data") .. "/ondara"
local uv = vim.uv or vim.loop
local function read_json(path)
  return vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
end

local pins = read_json(config .. "/ondara-lock.json")
local lazy_pin = pins["lazy.nvim"]
local lazypath = data .. "/lazy.nvim-" .. lazy_pin.commit
if not uv.fs_stat(lazypath) then
  vim.fn.mkdir(data, "p", 448)
  local stage = assert(uv.fs_mkdtemp(data .. "/.lazy.nvim.XXXXXX"))
  local function git(...)
    local args = { "git", "-C", stage, "-c", "core.hooksPath=/dev/null", ... }
    local output = vim.fn.system(args)
    if vim.v.shell_error ~= 0 then error(output, 0) end
    return vim.trim(output)
  end
  local ok, err = pcall(function()
    git("init", "--quiet", "--template=")
    git("remote", "add", "origin", "https://github.com/" .. lazy_pin.repository .. ".git")
    git("fetch", "--quiet", "--depth=1", "--no-tags", "--no-recurse-submodules", "origin", lazy_pin.commit)
    git("checkout", "--quiet", "--detach", lazy_pin.commit)
    assert(git("rev-parse", "HEAD") == lazy_pin.commit, "lazy.nvim commit mismatch")
    local moved, move_error = uv.fs_rename(stage, lazypath)
    assert(moved or uv.fs_stat(lazypath), move_error)
  end)
  vim.fn.delete(stage, "rf")
  if not ok then error("Could not install pinned lazy.nvim: " .. tostring(err), 0) end
end
vim.opt.rtp:prepend(lazypath)

local spec = {
  { "LazyVim/LazyVim", import = "lazyvim.plugins" },

  -- Java: jdtls with debugging and tests (needs a JDK 21 or later to run)
  { import = "lazyvim.plugins.extras.lang.java" },
  -- JavaScript, TypeScript, and Node: vtsls, plus Node debugging
  { import = "lazyvim.plugins.extras.lang.typescript" },
  { import = "lazyvim.plugins.extras.linting.eslint" },
  { import = "lazyvim.plugins.extras.formatting.prettier" },
  -- AWS and config files: JSON and YAML with SchemaStore's schemas,
  -- Dockerfiles; lua/plugins/ondara-aws.lua adds CloudFormation
  { import = "lazyvim.plugins.extras.lang.json" },
  { import = "lazyvim.plugins.extras.lang.yaml" },
  { import = "lazyvim.plugins.extras.lang.docker" },
  { import = "lazyvim.plugins.extras.lang.markdown" },
  -- Debugging and test running for every language above
  { import = "lazyvim.plugins.extras.dap.core" },
  { import = "lazyvim.plugins.extras.test.core" },
  -- Editing: add, change, and delete surrounding quotes and brackets (gsa, gsd, gsr)
  { import = "lazyvim.plugins.extras.coding.mini-surround" },
}

-- The AI tools picked in Ondara's installer, from ondara-ai.lua, which the
-- installer writes and removes: GitHub Copilot and Claude Code.
local ok, ai = pcall(dofile, config .. "/ondara-ai.lua")
if ok and type(ai) == "table" then
  if ai.copilot then
    table.insert(spec, { import = "lazyvim.plugins.extras.ai.copilot" })
  end
  if ai.claude_code then
    table.insert(spec, { import = "lazyvim.plugins.extras.ai.claudecode" })
  end
end

-- Last: Ondara's tweaks (lua/plugins/ondara-*.lua), your plugins, and the
-- theme manager's lua/plugins/theme.lua, which picks the theme's colors.
table.insert(spec, { import = "plugins" })

-- Lazy reads its working lockfile before installing missing plugins. Seed it
-- with Ondara's pins while keeping entries for user-added plugins.
local lockfile = config .. "/lazy-lock.json"
local lock = vim.fn.filereadable(lockfile) == 1 and read_json(lockfile) or {}
local changed = false
for name, pin in pairs(pins) do
  local current = lock[name]
  if not current or current.commit ~= pin.commit or current.branch ~= pin.branch then
    lock[name] = { branch = pin.branch, commit = pin.commit }
    changed = true
  end
  local pinned = { pin.repository, name = name, commit = pin.commit, optional = true }
  if name == "lazy.nvim" then
    pinned.branch = pin.branch
    pinned.pin = true
  end
  table.insert(spec, pinned)
end
if changed then
  local temporary = lockfile .. "." .. vim.fn.getpid() .. ".tmp"
  assert(vim.fn.writefile({ vim.json.encode(lock) }, temporary) == 0)
  assert(uv.fs_rename(temporary, lockfile))
end

require("lazy").setup({
  spec = spec,
  root = data .. "/plugins",
  lockfile = lockfile,
  defaults = { lazy = false, version = false },
  install = { colorscheme = { "ondara", "tokyonight", "habamax" } },
  checker = { enabled = true, notify = false },
  performance = {
    rtp = {
      disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin" },
    },
  },
})
