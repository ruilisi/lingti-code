# frozen_string_literal: true

task :install_ohmyzsh do
  install_ohmyzsh if want_to_install?('zsh enhancements & oh-my-zsh')
end

def install_ohmyzsh
  puts
  puts 'Installing oh-my-zsh...'

  clone_unless_installed('ohmyzsh/ohmyzsh', '~/.oh-my-zsh', 'oh-my-zsh.sh')
  %w[zsh-syntax-highlighting zsh-history-substring-search].each do |name|
    clone_unless_installed("zsh-users/#{name}", "~/.oh-my-zsh/custom/plugins/#{name}", "#{name}.zsh")
  end

  %w[~/.zsh.before ~/.zsh.after ~/.zsh.prompts].each { |d| FileUtils.mkdir_p(File.expand_path(d)) }

  set_default_shell_to_zsh
end

desc 'Set zsh as the default login shell (idempotent; safe to re-run).'
task :set_default_shell do
  set_default_shell_to_zsh
end

# Pick the best zsh on PATH, register it in /etc/shells, run chsh.
# Reads the *login* shell via dscl/getent — not ENV['SHELL'], which lies
# when invoked from inside a zsh subshell during install.
def set_default_shell_to_zsh
  zsh_path = %w[/opt/homebrew/bin/zsh /usr/local/bin/zsh /bin/zsh].find { |p| File.executable?(p) }
  unless zsh_path
    puts 'No zsh binary found. Install one first (e.g. `brew install zsh`).'
    return
  end

  current_login_shell =
    if macos?
      `dscl . -read ~/ UserShell 2>/dev/null`.split.last
    else
      `getent passwd "$USER" 2>/dev/null`.chomp.split(':').last
    end

  if current_login_shell == zsh_path
    puts "Login shell is already #{zsh_path}."
    return
  end

  if linux? && !ENV['DEBUG']
    if File.readlines('/etc/shells', chomp: true).include?(zsh_path) &&
       (Process.uid.zero? || system('sudo -n true 2>/dev/null'))
      cmd = Process.uid.zero? ? [] : %w[sudo -n]
      return if system(*cmd, 'chsh', '-s', zsh_path, `id -un`.strip)
    end
    unless STDIN.tty?
      if ENV['SSH_CONNECTION'] && File.basename(current_login_shell.to_s) == 'bash'
        install_ssh_zsh_login
      end
      puts "System login shell unchanged. Run chsh -s #{zsh_path} to change it."
      return
    end
  end

  shells_file = '/etc/shells'
  unless File.read(shells_file).split("\n").map(&:strip).include?(zsh_path)
    puts "Adding #{zsh_path} to #{shells_file} (sudo required)"
    run %( echo "#{zsh_path}" | sudo tee -a #{shells_file} > /dev/null )
  end

  puts "Setting login shell to #{zsh_path} (chsh may prompt for password)"
  warn "Login shell unchanged." unless run %( chsh -s "#{zsh_path}" )
end

# Passwordless SSH cannot answer chsh's PAM prompt. Preserve Bash's existing
# login files and only switch interactive SSH sessions, never remote commands.
def install_ssh_zsh_login
  %w[.bash_profile .bash_login].each do |name|
    path = File.join(Dir.home, name)
    return if File.exist?(path) || File.symlink?(path)
  end

  File.open(File.join(Dir.home, '.bash_profile'), 'wx') do |file|
    file.write <<~'BASH'
      [ -r "$HOME/.profile" ] && . "$HOME/.profile"
      if [[ $- == *i* && -n "$SSH_TTY" && -x /bin/zsh && -s "$HOME/.zshrc" ]]; then
        export SHELL=/bin/zsh
        exec /bin/zsh -l
      fi
    BASH
  end
  puts 'Interactive SSH logins will start zsh via ~/.bash_profile.'
end
