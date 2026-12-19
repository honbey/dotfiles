local wezterm = require("wezterm")
local act = wezterm.action
local config = wezterm.config_builder()

config.check_for_updates = false

if wezterm.target_triple == "x86_64-pc-windows-msvc" then
	config.default_prog = { "pwsh.exe", "-NoLogo" }
	config.allow_win32_input_mode = true
elseif wezterm.target_triple == "x86_64-unknown-linux-gnu" then
	config.default_prog = { "/bin/zsh", "-l" }
-- config.launch_menu = {}
elseif wezterm.target_triple == "aarch64-apple-darwin" then
	config.default_prog = { "/bin/zsh", "-l" }
	config.send_composed_key_when_left_alt_is_pressed = false
	config.send_composed_key_when_right_alt_is_pressed = true
	config.native_macos_fullscreen_mode = true
end

config.font_size = 16
config.font = wezterm.font_with_fallback({
	"ComicShannsMono Nerd Font Mono",
	"LXGW WenKai Mono",
	-- "Maple Mono NF CN", "Kaiti SC",
})
config.window_frame = {
	font = wezterm.font("ComicShannsMono Nerd Font Mono"),
	font_size = 12,
}
config.color_scheme = "Catppuccin Frappe"
config.initial_cols = 121
config.initial_rows = 33
config.use_resize_increments = true
config.adjust_window_size_when_changing_font_size = true
config.window_padding = { left = 0, right = 0, top = 0, bottom = 0 }
config.hide_tab_bar_if_only_one_tab = true
config.enable_tab_bar = true
config.show_tab_index_in_tab_bar = true
config.use_fancy_tab_bar = false
config.tab_bar_at_bottom = false
-- config.window_background_opacity = 0.9

config.unix_domains = {
	{ name = "unix" },
}
config.default_gui_startup_args = { "connect", "--position", "screen:0,600", "unix" }

config.enable_kitty_keyboard = true
config.enable_csi_u_key_encoding = false

config.bypass_mouse_reporting_modifiers = "SHIFT"
config.term = "wezterm"

config.disable_default_key_bindings = true
config.leader = { key = "z", mods = "CTRL", timeout_milliseconds = 1000 }
config.use_dead_keys = false

config.keys = {
	{ key = "z", mods = "LEADER", action = act.TogglePaneZoomState },
	-- New/close pane
	{ key = "c", mods = "LEADER", action = act.SpawnTab("CurrentPaneDomain") },
	{ key = "x", mods = "LEADER", action = act.CloseCurrentPane({ confirm = true }) },
	{ key = "X", mods = "LEADER", action = act.CloseCurrentTab({ confirm = true }) },
	-- Pane navigation
	{ key = "t", mods = "LEADER", action = act.ShowTabNavigator },
	{ key = "h", mods = "LEADER", action = act.ActivatePaneDirection("Left") },
	{ key = "j", mods = "LEADER", action = act.ActivatePaneDirection("Down") },
	{ key = "k", mods = "LEADER", action = act.ActivatePaneDirection("Up") },
	{ key = "l", mods = "LEADER", action = act.ActivatePaneDirection("Right") },
	{ key = "p", mods = "LEADER", action = act.ActivatePaneDirection("Prev") },
	{ key = "n", mods = "LEADER", action = act.ActivatePaneDirection("Next") },
	{ key = "0", mods = "LEADER", action = act.ActivateLastTab },
	-- Resize Pane
	{ key = "H", mods = "LEADER", action = act.AdjustPaneSize({ "Left", 5 }) },
	{ key = "J", mods = "LEADER", action = act.AdjustPaneSize({ "Down", 5 }) },
	{ key = "K", mods = "LEADER", action = act.AdjustPaneSize({ "Up", 5 }) },
	{ key = "L", mods = "LEADER", action = act.AdjustPaneSize({ "Right", 5 }) },
	-- Split Pane
	{ key = "-", mods = "LEADER", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) },
	{ key = "\\", mods = "LEADER", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
	-- Copy/paste buffer
	{ key = "y", mods = "LEADER", action = act.ActivateCopyMode },
	{ key = "v", mods = "LEADER", action = act.QuickSelect },
	{ key = "c", mods = "CMD", action = act.CopyTo("Clipboard") },
	{ key = "v", mods = "CMD", action = act.PasteFrom("Clipboard") },
	-- Command Palette
	{ key = "P", mods = "CTRL", action = act.ActivateCommandPalette },
	-- Debug Log
	{ key = "L", mods = "CTRL", action = act.ShowDebugOverlay },
	-- Detach Domain
	{ key = "d", mods = "LEADER", action = act.DetachDomain("CurrentPaneDomain") },
}

for i = 1, 9 do
	table.insert(config.keys, { key = "F" .. tostring(i), action = act.ActivateTab(i - 1) })
	table.insert(config.keys, { key = tostring(i), mods = "LEADER", action = act.ActivateTab(i - 1) })
	table.insert(config.keys, { key = tostring(i), mods = "LEADER|ALT", action = act.MoveTab(i - 1) })
end

config.mouse_bindings = {
	-- Left Click only select text
	{
		event = { Up = { streak = 1, button = "Left" } },
		mods = "NONE",
		action = act.CompleteSelection("PrimarySelection"),
	},
	-- CTRL-Click open hyperlinks
	{
		event = { Up = { streak = 1, button = "Left" } },
		mods = "CTRL",
		action = act.OpenLinkAtMouseCursor,
	},
}

local TAB_TITLE_WIDTH = 16
config.tab_max_width = TAB_TITLE_WIDTH

wezterm.on("format-tab-title", function(tab, _, _, _, _, max_width)
	local pane = tab.active_pane
	local vars = tab.active_pane.user_vars
	local domain = pane.domain_name or ""
	local is_local = vars.IS_SSH ~= "1" and (domain == "" or domain == "local" or domain == "unix")
	local icon = is_local and wezterm.nerdfonts.md_laptop or wezterm.nerdfonts.md_cloud

	local title = tab.tab_title
	if not title or title == "" then
		title = pane.title or ""
	end

	local text = " " .. icon .. " "
	if config.show_tab_index_in_tab_bar then
		text = text .. tostring(tab.tab_index + 1) .. ": "
	end
	text = text .. title

	local width = math.max(1, math.min(TAB_TITLE_WIDTH, max_width or TAB_TITLE_WIDTH))
	return wezterm.pad_right(wezterm.truncate_right(text, width), width)
end)

local domains = {}
domains[#domains + 1] = {
	name = "local_ssh",
	remote_address = "localhost",
	username = "zhang",
}
config.ssh_domains = domains

local private_config = wezterm.config_dir .. "/wezterm.local.lua"
local private_file = io.open(private_config, "r")
if private_file then
	private_file:close()
	wezterm.add_to_config_reload_watch_list(private_config)
	local overlay = dofile(private_config)
	if type(overlay) == "function" then
		overlay(config, wezterm)
	end
end

return config
