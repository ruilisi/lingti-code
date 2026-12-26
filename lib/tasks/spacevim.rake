# frozen_string_literal: true

task :install_spacevim do
  unless command_exists?('nvim')
    puts 'Installing neovim...'
    if macos?
      run 'brew install neovim'
    elsif linux?
      run 'sudo apt-get update && sudo apt-get install -y neovim'
    end
  end

  clone_unless_installed('SpaceVim/SpaceVim', '~/.SpaceVim', 'init.vim')
  target = File.expand_path('~/.config/nvim')
  unless File.exist?(target) || File.symlink?(target) || ENV['DEBUG']
    FileUtils.mkdir_p(File.dirname(target))
    File.symlink(File.expand_path('~/.SpaceVim'), target)
  end
end

task :update_spacevim do
  run %(
    cd ~/.SpaceVim
    git remote set-url origin https://github.com/SpaceVim/SpaceVim.git
    git pull --rebase
  )
end

desc 'Prepare necessary components for spacevim/typescript'
task :prepare_spacevim_typescript do
  run %(
    pip install neovim
    npm install -g neovim typescript
  )
end
