# frozen_string_literal: true

module Selenium
  module WebDriver
    #
    # Additional useful methods to extend the Selenium::WebDriver::Logs class with
    #
    class Logs
      # @return [Array]
      #
      # Identical to the regular log fetch from Selenium (Returns only the entries logged since the previous fetch),
      # but also accumulates them per type (Stored in a Hash) to be writable later. Each call adds to what is already
      # stored, so earlier fetches are never lost and entries are never duplicated
      def get(type)
        new_logs = @bridge.log(type)
        (cached_logs[type] ||= []).concat(new_logs)
        new_logs
      end

      # @return [Integer]
      #
      # Write everything accumulated for this type (See #get) to a filepath (If provided), or the default file path
      # (Derived from the configured AutomationHelpers.chrome_log_path, with the type added to the filename e.g.
      # chrome.log -> chrome_browser.log). This does not fetch any logs itself, so call #get first to capture them.
      # If the file already has content, the logs are appended on a new line rather than overwriting it. Written logs
      # are cleared, so are never written twice. If writing fails, the logs are retained so that nothing is lost.
      # A file passed in explicitly is used as-is (No type is added to its name). Returns the number of bytes written
      # as per the regular Ruby Filesystem method (0 if there is nothing to write)
      def write_log_to_file(type, file = log_path_for(type))
        content = cached_logs.fetch(type, []).join("\n")
        return 0 if content.empty?

        bytes = write_content(content, file)
        cached_logs.delete(type)
        bytes
      end

      # @return [Hash]
      #
      # Fetches then writes the logs for each type (Browser and Driver by default) to its own file, derived from the base path
      # (Defaults to AutomationHelpers.chrome_log_path) so that types are never mixed in a file. Returns the result
      # of #write_log_to_file for each type
      def write_all_logs_to_file(base_path = default_file_path, types: %i[browser driver])
        types.to_h do |type|
          get(type)
          [type, write_log_to_file(type, log_path_for(type, base_path))]
        end
      end

      private

      def write_content(content, file)
        return file.write(content) if file == $stdout

        content = "\n#{content}" if File.size?(file)
        File.write(file, content, mode: 'a')
      end

      def log_path_for(type, base_path = default_file_path)
        return base_path if base_path == $stdout

        extension = File.extname(base_path)
        "#{base_path.to_s.delete_suffix(extension)}_#{type}#{extension}"
      end

      def default_file_path
        AutomationHelpers.chrome_log_path || raise(missing_file_path_error)
      end

      def cached_logs
        @cached_logs ||= {}
      end

      def missing_file_path_error
        'Set the path to store logs using AutomationHelpers.chrome_log_path= or pass in a filepath directly to #write_log_to_file'
      end
    end
  end
end
