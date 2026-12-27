-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

vim.g.mapleader = " "
vim.g.maplocalleader = " "

vim.g.lazyvim_lua_lsp = "emmylua_ls"

vim.opt.clipboard = "unnamedplus"
vim.opt.termguicolors = true

local function has_native_clipboard()
  if vim.fn.has("mac") == 1 then
    return vim.fn.executable("pbcopy") == 1 and vim.fn.executable("pbpaste") == 1
  end
  if vim.fn.has("win32") == 1 then
    return true
  end
  if vim.env.WAYLAND_DISPLAY and vim.fn.executable("wl-copy") == 1 then
    return true
  end
  if vim.env.DISPLAY and (vim.fn.executable("xclip") == 1 or vim.fn.executable("xsel") == 1) then
    return true
  end
  return false
end

if not has_native_clipboard() then
  local osc52 = require("vim.ui.clipboard.osc52")
  local cache = {
    ["+"] = { {}, "v" },
    ["*"] = { {}, "v" },
  }

  local function make_copy(reg)
    local send = osc52.copy(reg)
    return function(lines, regtype)
      cache[reg] = { lines, regtype or "v" }
      send(lines)
    end
  end

  vim.g.clipboard = {
    name = "osc52-copy-only",
    copy = {
      ["+"] = make_copy("+"),
      ["*"] = make_copy("*"),
    },
    paste = {
      ["+"] = function()
        return cache["+"]
      end,
      ["*"] = function()
        return cache["*"]
      end,
    },
    cache_enabled = 0,
  }
end
