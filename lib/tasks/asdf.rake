# frozen_string_literal: true

desc 'Install asdf version manager'
task :install_asdf do
  unless file_exists?('~/.asdf/asdf.sh') || command_exists?('asdf')
    run 'git clone --depth=1 https://github.com/asdf-vm/asdf.git ~/.asdf --branch v0.8.1'
  end
  install_files(Dir.glob('asdf/*')) if want_to_install?('tool version manager asdf')
  run %(bash -c '
    if [ -f "$HOME/.asdf/asdf.sh" ]; then . "$HOME/.asdf/asdf.sh"; fi
    asdf plugin list | grep -qx kubetail || asdf plugin-add kubetail https://github.com/janpieper/asdf-kubetail.git
    asdf install
  ')
end
