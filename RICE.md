# Rice

One palette in `home/.chezmoidata.toml` themes the terminal, TUIs, Neovim, GNOME, Hyprland and Zen. The readme's [Theme](readme.md#theme) section lists what each file generates.

## What's themed

| Area | Change |
| --- | --- |
| Palette | Kanagawa Dragon, with Gruvbox Material as the alternative; roles (`bg`, `surface`, `accent`, `warn`…) rather than hues |
| Ghostty | `themes/palette` from the palette; `window-theme = ghostty` so tabs match |
| Starship | Nerd Font glyphs, two lines, k3d contexts muted, any other kube context in `warn` |
| eza, k9s, lazygit, bottom, yazi, cava, fzf, bat | Palette colours; bat uses `ansi`, so it follows Ghostty |
| Neovim | `kanagawa.nvim`, transparent in Ghostty, solid in Neovide |
| motd | fastfetch above the box when the window is 80+ columns |
| GNOME | Just Perfection, Rounded Window Corners Reborn, Space Bar, Blur my Shell per-user; accent `slate`; gaps and corners 12 px |
| Hyprland | Accent borders, palette background, 12 px corners, `hyprlock` in the palette |
| Zen | `userChrome.css` from Zen's colour variables |
| Props | cava, cbonsai, pipes.sh and `rice` |

## Switch palette

```bash
# home/.chezmoidata.toml: theme.palette = "gruvbox-material"
chezmoi apply
```

Then reload Ghostty (Ctrl+Shift+,), restart Neovim and Zen. `60-neovim` won't install the new colourscheme plugin; Lazy installs it on the next start.

## Settings chezmoi doesn't undo

Removing a theme setting from the source doesn't reset these. Reset them by hand:

```bash
/usr/bin/gsettings reset org.gnome.desktop.interface accent-color
dconf reset -f /org/gnome/shell/extensions/just-perfection/
dconf reset -f /org/gnome/shell/extensions/space-bar/
dconf reset -f /org/gnome/shell/extensions/rounded-window-corners-reborn/
gnome-extensions uninstall just-perfection-desktop@just-perfection
gnome-extensions uninstall rounded-window-corners@fxgn
gnome-extensions uninstall space-bar@luchrioh
rm -f ~/.var/app/app.zen_browser.zen/.zen/*/chrome/userChrome.css
```

Blur my Shell keeps the few keys in `dconf/blur-my-shell.conf`; Tiling Shell's gaps go back to 8 by setting `inner-gaps` and `outer-gaps` in its preferences.

## Check on the desktop

| What | Why it can't be checked headless |
| --- | --- |
| Zen's toolbar, tabs and URL bar | Zen renames its CSS variables between releases; any that moved keep Zen's own colours |
| Space Bar colours against Blur my Shell's panel | the panel's darkness depends on the wallpaper under it |
| Rounded corners on Ghostty and Flatpak apps | libadwaita apps are skipped on purpose; others should match the 12 px gaps |
| Neovim floats and the gutter | transparent over Ghostty's blur, solid in Neovide |
| `rice` | opens three Ghostty windows; tile them with Super+Left/Up/Right |
