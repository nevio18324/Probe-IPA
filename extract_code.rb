#!/usr/bin/env ruby

require 'open3'
require 'optparse'

LANGUAGE_MAP = {
  'rb'   => 'ruby', 'erb' => 'rhtml', 'js' => 'javascript', 'ts' => 'typescript',
  'py'   => 'python', 'tex' => 'tex', 'html' => 'html', 'css' => 'css',
  'scss' => 'scss', 'haml' => 'haml', 'json' => 'json', 'yml' => 'yaml',
  'yaml' => 'yaml', 'c' => 'c', 'cpp' => 'cpp', 'go' => 'go', 'rs' => 'rust'
}

def run_command(cmd)
  stdout, stderr, status = Open3.capture3(cmd)
  unless status.success?
    puts "Error running command: #{cmd}"
    puts stderr
    exit 1
  end
  stdout
end

def escape_latex(string)
  string.gsub("_", "\\_")
end

def detect_language(filename)
  ext = File.extname(filename).delete('.').downcase
  LANGUAGE_MAP[ext] || 'text'
end

options = {}
OptionParser.new do |opts|
  opts.banner = "Usage: script.rb [options]"
  opts.on("-c", "--compare [COMMIT]", "Compare to a specific commit/branch (default: 'master')") { |c| options[:compare] = c || "master" }
  opts.on("-d", "--directory DIRECTORY", "Directory of the Git repository") { |d| options[:directory] = d }
end.parse!

if options[:directory]
  begin
    Dir.chdir(options[:directory])
    puts "Running in: #{options[:directory]}"
  rescue Errno::ENOENT
    puts "Error: Directory '#{options[:directory]}' not found."
    exit 1
  end
end

comparison_target = options[:compare] || "master"
puts "Generating diff against: #{comparison_target}"

diff_output = run_command("git diff #{comparison_target}")

parsed_output = ""
in_metadata = false 
old_line = 0
new_line = 0

diff_output.each_line do |line|
  if line.start_with?('diff --git')
    parsed_output += "\\end{codediff}\n\n" unless parsed_output.empty?

    match = line.match(/^diff --git a\/(.+?) b\/(.+?)$/)
    if match
      raw_filename = match[2]
      display_filename = escape_latex(raw_filename)
      language = detect_language(raw_filename)
      parsed_output += "\\begin{codediff}{#{language}}{#{display_filename}}\n"
    end
    in_metadata = true

  elsif match = line.match(/^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@/)
    # Catch hunk header, print it, and reset our line counters!
    parsed_output += line
    old_line = match[1].to_i
    new_line = match[2].to_i
    in_metadata = false

  elsif in_metadata
    next

  elsif line.start_with?('\\ No newline')
    parsed_output += line

  # --- INJECTING THE LINE NUMBERS ---
  elsif line.start_with?('+')
    parsed_output += "+ %4s %4s | %s" % ["", new_line, line[1..-1]]
    new_line += 1
  elsif line.start_with?('-')
    parsed_output += "- %4s %4s | %s" % [old_line, "", line[1..-1]]
    old_line += 1
  elsif line.start_with?(' ')
    parsed_output += "  %4s %4s | %s" % [old_line, new_line, line[1..-1]]
    old_line += 1
    new_line += 1
  else
    parsed_output += line
  end
end

parsed_output += "\\end{codediff}\n" unless parsed_output.empty?

File.open("code.txt", "w") do |file|
  file.write(parsed_output)
end

puts "Success! LaTeX code written to code.txt"