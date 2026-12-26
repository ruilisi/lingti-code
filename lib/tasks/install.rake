# frozen_string_literal: true

# Install order is "terminal-first": whatever a new user needs to see a
# usable, pretty terminal within the first minute runs ahead of everything
# else. Homebrew → iTerm2 → font → color theme → shell/editor configs →
# dev tooling → ruby-ecosystem leftovers.
INSTALL_STEPS = [
  { name: 'homebrew',      desc: 'Homebrew packages',              platform: :macos },
  { name: 'iterm2',        desc: 'iTerm2 (macOS terminal)',        platform: :macos },
  { name: 'fonts',         desc: 'JetBrainsMono Nerd Font / Powerline fallback' },
  { name: 'term_theme',    desc: 'iTerm2 solarized theme',         platform: :macos },
  { name: 'iterm_font',    desc: 'Bind iTerm2 profiles to Nerd Font (if not already)', platform: :macos },
  { name: 'link_files',    desc: 'Symlink config files' },
  { name: 'ohmyzsh',       desc: 'ZSH / oh-my-zsh setup' },
  { name: 'spacevim',      desc: 'SpaceVim (Neovim) setup' },
  { name: 'submodules',    desc: 'Git submodules' },
  { name: 'asdf',          desc: 'ASDF version manager' },
  { name: 'claude',        desc: 'Claude CLI config' },
  { name: 'gemini',        desc: 'Gemini CLI' },
  { name: 'qshell',        desc: 'Qshell (Qiniu Cloud CLI)' },
  { name: 'rvm_binstubs',  desc: 'RVM Bundler support' },
  { name: 'bundle_config', desc: 'Bundler config' },
].freeze

NERD_FONT_CASK = 'font-jetbrains-mono-nerd-font'
NERD_FONT_FAMILY = 'JetBrainsMono Nerd Font'

def run_step(name)
  case name
  when 'submodules'
    run 'git submodule update --init --recursive' unless ENV['SKIP_SUBMODULES']
  when 'homebrew'      then install_homebrew
  when 'iterm2'        then install_iterm2
  when 'rvm_binstubs'  then install_rvm_binstubs
  when 'link_files'    then Rake::Task['link_files'].execute
  when 'ohmyzsh'       then Rake::Task['install_ohmyzsh'].execute
  when 'spacevim'      then Rake::Task['install_spacevim'].execute
  when 'asdf'          then Rake::Task['install_asdf'].execute
  when 'claude'        then Rake::Task['install_claude'].execute
  when 'gemini'        then Rake::Task['install_gemini'].execute
  when 'qshell'        then Rake::Task['install_qshell'].execute unless File.executable?(File.expand_path('~/bin/qshell'))
  when 'fonts'         then install_fonts
  when 'term_theme'    then install_term_theme
  when 'iterm_font'    then install_iterm_font
  when 'bundle_config' then run_bundle_config
  end
end

def run_install(from_beginning:)
  puts
  puts '======================================================'
  puts 'Welcome to Lingti Installation.'
  puts '======================================================'
  puts

  clear_install_progress if from_beginning
  completed = completed_steps

  if !from_beginning && completed.any?
    puts "Resuming install (#{completed.size}/#{INSTALL_STEPS.size} steps completed)"
    puts
  end

  INSTALL_STEPS.each do |step|
    name = step[:name]
    desc = step[:desc]

    if completed.include?(name)
      puts "Skipping (already completed): #{desc}"
      next
    end

    if step[:platform] && !send("#{step[:platform]}?")
      puts "Skipping (not on #{step[:platform]}): #{desc}"
      mark_step_completed(name)
      next
    end

    puts
    puts '======================================================'
    puts "Step: #{desc}"
    puts '======================================================'

    run_step(name)
    mark_step_completed(name)
  end

  success_msg('installed')
end

desc 'Hook our dotfiles into system-standard positions.'
task :install do
  run_install(from_beginning: true)
end

namespace :install do
  desc 'Resume installation from last completed step.'
  task :continue do
    run_install(from_beginning: false)
  end
end

desc 'Install terminal fonts for the shell prompt.'
task :install_fonts do
  install_fonts if want_to_install?('terminal fonts for the shell prompt')
end

task :link_files do
  install_files(Dir.glob('SpaceVim.d')) if want_to_install?('Spacevim config dir')
  install_files(Dir.glob('git/*')) if want_to_install?('git configs (color, aliases)')
  install_files(Dir.glob('irb/*')) if want_to_install?('irb/pry configs (more colorful)')
  install_files(Dir.glob('ruby/*')) if want_to_install?('rubygems config (faster/no docs)')
  install_files(Dir.glob('ctags/*')) if want_to_install?('ctags config (better js/ruby support)')
  install_files(Dir.glob('tmux/*')) if want_to_install?('tmux config')
  install_files(Dir.glob('vimify/*')) if want_to_install?('vimification of command line tools')
  if want_to_install?('zsh config files')
    install_files(Dir.glob('zsh/zshrc'), :symlink)
    install_files(Dir.glob('zsh/zshenv'), :symlink)
    install_files(Dir.glob('zsh/zprofile'), :symlink)
    install_files(Dir.glob('zsh/zlogin'), :symlink)
    install_files(Dir.glob('zsh/zlogout'), :symlink)
    # Remove old prezto symlinks if present
    %w[~/.zprezto ~/.zpreztorc].each do |f|
      path = File.expand_path(f)
      File.unlink(path) if File.symlink?(path)
    end
  end
  clone_unless_installed('tmux-plugins/tpm', '~/.tmux/plugins/tpm', 'tpm')
end

task :update do
  Rake::Task['vundle_migration'].execute if needs_migration_to_vundle?
  Rake::Task['install'].execute
end

task :sync do
  vundle_path = File.join('vim', 'bundle', 'vundle')
  unless File.exist?(vundle_path)
    run %(
      cd $HOME/.lingti
      git clone https://github.com/gmarik/vundle.git #{vundle_path}
    )
  end
end

task :submodule_init do
  run %( git submodule update --init --recursive ) unless ENV['SKIP_SUBMODULES']
end

desc 'Init and update submodules.'
task :submodules do
  unless ENV['SKIP_SUBMODULES']
    puts '======================================================'
    puts 'Downloading Lingti submodules...please wait'
    puts '======================================================'

    run %(
      cd $HOME/.lingti
      git submodule update --recursive
    )
    puts
  end
end

task default: 'install'

def run_bundle_config
  return unless command_exists?('bundle')

  bundler_jobs = number_of_cores - 1
  puts '======================================================'
  puts 'Configuring Bundlers for parallel gem installation'
  puts '======================================================'
  run %( bundle config --global jobs #{bundler_jobs} )
  puts
end

def install_rvm_binstubs
  # Only applies to machines that have RVM. Without this guard, `$rvm_path`
  # expands to empty and the chmod blows up with "chmod: /hooks/after_cd_bundler:
  # No such file or directory" on every lingti-code install — RVM isn't a
  # prerequisite for anything else here, so skip silently when it's missing.
  hook = File.expand_path('~/.rvm/hooks/after_cd_bundler')
  unless File.exist?(hook)
    puts 'RVM not installed — skipping RVM Bundler hook.'
    return
  end
  puts '======================================================'
  puts 'Installing RVM Bundler support. Never have to type'
  puts 'bundle exec again! Please use bundle --binstubs and RVM'
  puts "will automatically use those bins after cd'ing into dir."
  puts '======================================================'
  run %( chmod +x "#{hook}" )
  puts
end

def install_homebrew
  unless command_exists?('brew')
    # Homebrew is Apple Silicon only since 2026-09; its installer aborts elsewhere.
    unless `uname -m`.strip == 'arm64'
      puts 'Homebrew does not install on Intel Macs any more — skipping Homebrew packages.'
      puts
      return
    end
    puts '======================================================'
    puts 'Installing Homebrew, the macOS package manager.'
    puts '======================================================'
    run %{/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"}
    ENV['PATH'] = "/opt/homebrew/bin:/opt/homebrew/sbin:#{ENV['PATH']}"
  end

  # Homebrew's installer needs to be able to prompt for sudo before this.
  ENV['NONINTERACTIVE'] ||= '1'
  puts
  puts
  puts '======================================================'
  puts 'Updating Homebrew.'
  puts '======================================================'
  run %(brew update)
  puts
  puts
  puts '======================================================'
  puts 'Installing Homebrew packages...There may be some warnings.'
  puts '======================================================'
  run %(brew install zsh ctags git hub tmux reattach-to-user-namespace ripgrep ghi)
  puts
  puts
end

def install_iterm2
  return unless macos?
  if File.exist?('/Applications/iTerm.app')
    puts 'iTerm2 already installed — skipping.'
    return
  end
  unless command_exists?('brew')
    puts 'Homebrew missing; skipping iTerm2 (install manually from https://iterm2.com).'
    return
  end
  puts '======================================================'
  puts 'Installing iTerm2 via Homebrew cask.'
  puts '======================================================'
  run %( brew install --cask iterm2 )
  puts
end

def install_fonts
  puts '======================================================'
  puts 'Installing terminal fonts for the shell prompt.'
  puts '======================================================'

  if macos?
    if command_exists?('brew')
      puts "Installing #{NERD_FONT_FAMILY} via Homebrew cask."
      run %( brew install --cask #{NERD_FONT_CASK} )
      puts "Set your terminal font to '#{NERD_FONT_FAMILY}' or '#{NERD_FONT_FAMILY} Mono' after install."
    else
      puts 'Homebrew not found; falling back to bundled Powerline fonts.'
      run %( cp -f $HOME/.lingti/fonts/* $HOME/Library/Fonts )
    end
  end

  install_fonts_linux if linux?
  puts
end

def install_fonts_linux
  # Always ship the bundled Powerline fallback — tiny, offline, lets agnoster
  # render its arrows even if the Nerd Font download below fails.
  run %( mkdir -p ~/.fonts && cp -f $HOME/.lingti/fonts/* ~/.fonts )

  nerd_dir = File.expand_path("~/.fonts/#{NERD_FONT_FAMILY.gsub(' ', '')}")
  if File.directory?(nerd_dir) && !Dir.empty?(nerd_dir)
    puts "Nerd Font already present at #{nerd_dir} — skipping download."
  elsif ENV['SSH_CONNECTION']
    puts 'SSH renders fonts on the client. Using bundled Powerline fonts on the server.'
  elsif !command_exists?('curl') || !command_exists?('unzip')
    puts 'curl and/or unzip missing — install them to pull the Nerd Font (apt install curl unzip).'
  else
    puts "Downloading JetBrainsMono Nerd Font from Nerd Fonts releases."
    downloaded = run %(
      set -e
      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      curl -fsSL --connect-timeout 8 --max-time 60 -o "$tmp/font.zip" \\
        https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
      mkdir -p "#{nerd_dir}"
      unzip -oq "$tmp/font.zip" -d "#{nerd_dir}"
    )
    if downloaded
      puts "Set your terminal font to '#{NERD_FONT_FAMILY} Mono' after install."
    else
      warn 'Nerd Font download failed. Using bundled Powerline fonts.'
    end
  end

  run %( fc-cache -fv ~/.fonts > /dev/null )
end

def needs_migration_to_vundle?
  File.exist? File.join('vim', 'bundle', 'tpope-vim-pathogen')
end
