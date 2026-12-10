# An optional piece's lines install only on a machine machines/ turns it on for, asked through
# src/machine.sh, its one reader. A line switched off is only not installed, never removed.
def on?(key)
  system(File.join(__dir__, "src", "machine.sh"), "on", key.to_s)
end

# Terminal tools
brew "duti"
brew "git"
brew "gh"
brew "stow"
brew "tmux" if on?(:tmux)
brew "tpm" if on?(:tmux)
brew "neovim"
brew "zoxide"
brew "atuin"
brew "eza"
brew "bat"
brew "fzf"
brew "fd"
brew "ripgrep"
brew "jq"
brew "lf"
brew "trash"
brew "lazygit"
brew "chafa"
brew "displayplacer"
brew "ffmpeg"
brew "libqalculate"
brew "lua"
brew "mise" if on?(:mise)
brew "mole" if on?(:mole)
# Pinned by src/setup-kanata.sh, which is the only thing that moves it, together with its driver
brew "kanata" if on?(:kanata)

# Third party taps, for a tool with no formula in core
tap "schappim/ocr"
brew "schappim/ocr/ocr"
tap "qu8n/tap"
brew "qu8n/tap/mddog"

# Shell
brew "powerlevel10k"

# Fonts
cask "font-meslo-lg-nerd-font"

# Apps
cask "docker-desktop" if on?(:docker)
cask "ghostty" if on?(:ghostty)
cask "hammerspoon" if on?(:hammerspoon)
cask "obsidian"
cask "rex-app" if on?(:rex)
