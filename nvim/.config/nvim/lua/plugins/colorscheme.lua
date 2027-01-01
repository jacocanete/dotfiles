-- Follows the desktop's Omarchy theme. `home-dev theme` on the desktop writes its
-- colors to this file whenever the theme changes; without it, plain Tokyo Night.
local colors_dir = vim.fn.expand "~/.local/share/home-dev-client"

local function omarchy_colors()
  local file = io.open(colors_dir .. "/colors.json", "r")
  if not file then
    return nil
  end
  local ok, colors = pcall(vim.json.decode, file:read "*a")
  file:close()
  return ok and type(colors) == "table" and colors.background and colors.foreground and colors or nil
end

-- Tokyo Night's palette, filled in from an Omarchy theme's colors.toml.
local function palette(c)
  local blend = require("tokyonight.util").blend
  local bg, fg = c.background, c.foreground
  local function mix(color, amount)
    return blend(color, amount, bg)
  end
  local orange = c.orange or c.bright_yellow
  return {
    bg = bg,
    bg_dark = c.dark_background,
    bg_dark1 = c.darker_background,
    bg_highlight = mix(fg, 0.08),
    fg = fg,
    fg_dark = mix(fg, 0.85),
    fg_gutter = mix(fg, 0.25),
    comment = mix(fg, 0.5),
    dark3 = mix(fg, 0.4),
    dark5 = mix(fg, 0.55),
    terminal_black = mix(fg, 0.35),
    blue = c.blue,
    blue0 = mix(c.accent, 0.5),
    blue1 = c.cyan,
    blue2 = c.cyan,
    blue5 = mix(fg, 0.75),
    blue6 = c.bright_foreground,
    blue7 = mix(c.blue, 0.4),
    cyan = c.cyan,
    teal = c.cyan,
    green = c.green,
    green1 = c.green,
    green2 = c.green,
    magenta = c.magenta,
    magenta2 = c.bright_magenta,
    purple = c.magenta,
    orange = orange,
    red = c.red,
    red1 = c.bright_red,
    yellow = c.yellow,
    git = { add = c.green, change = c.blue, delete = c.bright_red },
  }
end

local function apply()
  local colors = omarchy_colors()
  local styles = require("tokyonight.colors").styles
  rawset(styles, "night", nil)
  rawset(styles, "day", nil)
  local style = "night"
  if colors then
    style = colors.mode == "light" and "day" or "night"
    rawset(styles, style, function()
      return palette(colors)
    end)
  end
  -- Set first: changing it later would reload the old colorscheme.
  vim.g.colors_name = nil
  vim.o.background = style == "day" and "light" or "dark"
  vim.cmd.colorscheme("tokyonight-" .. style)
end

-- Recolor running editors when the desktop's theme changes.
local function watch()
  local watcher = vim.uv.new_fs_event()
  if not watcher or vim.fn.isdirectory(colors_dir) == 0 then
    return
  end
  watcher:start(colors_dir, {}, function(err, name)
    if not err and name == "colors.json" then
      vim.schedule(apply)
    end
  end)
end

return {
  "folke/tokyonight.nvim",
  priority = 1000,
  config = function()
    ---@diagnostic disable-next-line: missing-fields
    require("tokyonight").setup {
      styles = {
        comments = { italic = false },
      },
    }

    apply()
    watch()
  end,
}
