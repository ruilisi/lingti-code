# frozen_string_literal: true

require 'rake'
require 'English'

# Suppress package prompts even when running rake directly.
ENV['HOMEBREW_ASK']               ||= ''
ENV['HOMEBREW_NO_ENV_HINTS']      ||= '1'
ENV['HOMEBREW_NO_INSTALL_CLEANUP']||= '1'
ENV['HOMEBREW_NO_AUTO_UPDATE']    ||= '1'

# Load helpers
require_relative 'lib/helpers.rb'

# Load all task files
Dir.glob('lib/tasks/*.rake').each { |r| load r }
