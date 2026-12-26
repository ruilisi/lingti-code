# frozen_string_literal: true

require 'fileutils'

module Lingti
  module Helpers
    # Platform detection
    def macos?
      RUBY_PLATFORM.downcase.include?('darwin')
    end

    def linux?
      RUBY_PLATFORM.downcase.include?('linux')
    end

    def command_exists?(cmd)
      system("which #{cmd} > /dev/null 2>&1")
    end

    def file_exists?(path)
      File.exist?(File.expand_path(path))
    end

    # Command execution
    def run(cmd)
      puts "[Running] #{cmd}"
      system(cmd) unless ENV['DEBUG']
    end

    def number_of_cores
      if macos?
        `sysctl -n hw.ncpu`.to_i
      else
        `nproc`.to_i
      end
    end

    # User interaction
    def want_to_install?(section)
      if ENV['ASK'] == 'true'
        puts "Would you like to install configuration files for: #{section}? [y]es, [n]o"
        response = STDIN.gets
        return false if response.nil?

        response.chomp == 'y'
      else
        true
      end
    end

    def ask(message, values, default: nil)
      puts message
      default = values.include?(default) ? default : values.first

      unless STDIN.tty?
        puts "Non-interactive input detected, defaulting to: #{default}"
        return default
      end

      while true
        values.each_with_index { |val, idx| puts " #{idx + 1}. #{val}" }
        input = STDIN.gets
        return default if input.nil?

        selection = input.chomp
        if (begin
          Float(selection).nil?
        rescue StandardError
          true
        end) || selection.to_i < 0 || selection.to_i > values.size + 1
          puts "ERROR: Invalid selection.\n\n"
        else
          break
        end
      end
      selection = selection.to_i - 1
      values[selection]
    end

    # File linking utilities
    def link_dir_files(source_dir, target_dir)
      unless File.exist?(target_dir)
        puts "Creating directory: #{target_dir}"
        FileUtils.mkdir_p(target_dir)
      end

      Dir.glob(File.join(source_dir, '*')).each do |source|
        file = File.basename(source)
        target = File.join(target_dir, file)

        if File.directory?(source)
          if File.symlink?(target) && File.readlink(target) == source
            puts "Skipping (already linked): #{target}"
          elsif File.exist?(target) && !File.symlink?(target)
            puts "Skipping (directory exists): #{target}"
          else
            puts "Linking directory: #{source} -> #{target}"
            FileUtils.rm_f(target)
            run %( ln -nfs "#{source}" "#{target}" )
          end
        elsif !File.exist?(target)
          puts "Linking: #{source} -> #{target}"
          run %( ln -nfs "#{source}" "#{target}" )
        else
          puts "Skipping (already exists): #{target}"
        end
      end
    end

    def install_files(files, method = :symlink)
      files.each do |file|
        source = File.expand_path(file)
        target = File.join(Dir.home, ".#{File.basename(file)}")
        next if File.symlink?(target) && File.identical?(source, target)

        if File.exist?(target) || File.symlink?(target)
          backup = "#{target}.backup"
          backup += '.bak' while File.exist?(backup) || File.symlink?(backup)
          puts "Backing up #{target} to #{backup}"
          File.rename(target, backup) unless ENV['DEBUG']
        end

        puts "Installing #{target}"
        next if ENV['DEBUG']

        method == :symlink ? File.symlink(source, target) : FileUtils.cp(source, target)
      end
    end

    def clone_unless_installed(repo, path, entry)
      dir = File.expand_path(path)
      return if File.exist?(File.join(dir, entry)) || ENV['DEBUG']

      if File.exist?(dir) || File.symlink?(dir)
        abort "Incomplete installation in #{dir}. Move it aside and retry."
      end

      FileUtils.mkdir_p(File.dirname(dir))
      sh 'git', 'clone', '--depth=1', "https://github.com/#{repo}.git", dir
    end

    # Install progress tracking
    def install_progress_file
      File.join(File.expand_path('~/.lingti'), '.install-progress')
    end

    def completed_steps
      return [] unless File.exist?(install_progress_file)

      File.readlines(install_progress_file).map(&:strip).reject(&:empty?)
    end

    def mark_step_completed(name)
      File.open(install_progress_file, 'a') { |f| f.puts(name) }
    end

    def clear_install_progress
      FileUtils.rm_f(install_progress_file)
    end

    # Output helpers
    def success_msg(action)
      puts ''
      puts '  _     _             _   _ '
      puts ' | |   (_)_ __   __ _| |_(_)'
      puts " | |   | | '_ \\ / _` | __| |"
      puts ' | |___| | | | | (_| | |_| |'
      puts ' |_____|_|_| |_|\\__, |\\__|_|'
      puts '                 |___/       '
      puts ''
      puts '       / \\__'
      puts '      (    @\\___'
      puts '      /         O'
      puts '     /   (_____/'
      puts '    /_____/   U'
      puts ''
      puts "Lingti has been #{action}. Please restart your terminal and vim."
    end
  end
end

# Make helpers available at top level for Rake tasks
include Lingti::Helpers
