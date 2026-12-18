#!/usr/bin/env ruby
require "yaml"

root = File.expand_path("..", __dir__)
packages = YAML.safe_load(File.read(File.join(root, "group_vars/all.yml")))
lines = ["# Generated from group_vars/all.yml by scripts/generate-brewfile.rb."]
packages.fetch("base_cli_packages").each { |name| lines << "brew #{name.dump}" }
lines << ""
packages.fetch("workstation_desktop_casks").each do |name, minimum|
  lines << "cask #{name.dump} if MacOS.version.to_s.to_i >= #{Integer(minimum)}"
end

devops = [lines.first]
packages.fetch("cli_tools_taps").each { |tap| devops << "tap #{tap.dump}" }
packages.fetch("cli_tools_packages").each do |name|
  trust = name.include?("/") ? ", trusted: true" : ""
  devops << "brew #{name.dump}#{trust}"
end
devops << 'cask "1password-cli"' if packages.fetch("onepassword_enabled")

kubernetes = [lines.first]
packages.fetch("kubernetes_tools_packages").each { |name| kubernetes << "brew #{name.dump}" }

abort "Usage: ruby scripts/generate-brewfile.rb [--check]" unless [[], ["--check"]].include?(ARGV)
{ "Brewfile" => lines, "Brewfile.devops" => devops, "Brewfile.kubernetes" => kubernetes }.each do |name, entries|
  path = File.join(root, name)
  output = entries.join("\n") + "\n"
  if ARGV.empty?
    File.write(path, output)
  elsif !File.exist?(path) || File.read(path) != output
    abort "#{name} is stale. Run ruby scripts/generate-brewfile.rb."
  end
end
