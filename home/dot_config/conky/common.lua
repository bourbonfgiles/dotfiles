-- Shared by the Conky panels: Kanagawa Wave colours, fonts, the panel look.
-- The helpers (conky-*) are in ~/.local/bin; Hyprland starts the panels.
BIN = os.getenv('HOME') .. '/.local/bin/'
DATA = (os.getenv('XDG_RUNTIME_DIR') or '/tmp') .. '/conky/'
-- Full height under the bar: 1440 - 40 bar - 2 x 10 gaps - 2 x 28 margin.
PANEL_H = 1324
function panel(extra)
    local c = {
        out_to_wayland = true, out_to_x = false,
        own_window = true, own_window_type = 'desktop',
        own_window_colour = '#cc16161d', -- #AARRGGBB: 80% of bg_dim
        border_inner_margin = 28,
        gap_y = 10,
        minimum_width = 640, maximum_width = 640,
        minimum_height = PANEL_H,
        update_interval = 2,
        cpu_avg_samples = 2, net_avg_samples = 2, diskio_avg_samples = 2,
        top_cpu_separate = false,
        double_buffer = true,
        use_xft = true,
        font = 'JetBrainsMono Nerd Font:size=11',
        draw_shades = false, draw_outline = false, draw_borders = false,
        draw_graph_borders = false,
        default_bar_height = 4,
        default_gauge_width = 120, default_gauge_height = 64,
        default_color = 'dcd7ba', -- fg
        color1 = '7e9cd8', -- blue: headings, keys
        color2 = '727169', -- muted: labels, rules
        color3 = '957fb8', -- purple: bars
        color4 = '98bb6c', -- green: healthy
        color5 = 'e6c384', -- yellow: values, today
        color6 = 'e46876', -- red: unhealthy
        text_buffer_size = 8192,
    }
    for k, v in pairs(extra) do c[k] = v end
    return c
end
function heading(name, extra)
    return '${voffset 14}${color1}' .. name .. ' ${color2}' .. (extra or '') ..
        '${voffset -4}${hr 1}${color}${voffset 6}\n'
end
