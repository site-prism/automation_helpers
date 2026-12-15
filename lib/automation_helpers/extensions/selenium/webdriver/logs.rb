# frozen_string_literal: true

module Selenium
  module WebDriver
    #
    # Additional useful methods to extend the Selenium::WebDriver::Logs class with
    #
    class Logs
      # @return [Array]
      #
      # Identical to the regular log fetch from Selenium, but accumulates the logs inside a Hash to be writable later.
      # Selenium only returns entries logged since the previous fetch, so each call adds to what is already stored
      def get(type)
        (cached_logs[type] ||= []).concat(@bridge.log(type))
      end

      # @return [Integer]
      #
      # Fetch any outstanding logs, then write everything accumulated for this type to a filepath (If provided),
      # or the default file path (Derived from the configured AutomationHelpers.chrome_log_path, with the type
      # added to the filename e.g. chrome.log -> chrome_browser.log). If the file already has content, the logs
      # are appended on a new line rather than overwriting it. Written logs are cleared, so are never written twice.
      # Returns the number of bytes written as per the regular Ruby Filesystem method
      def write_log_to_file(type, file = log_path_for(type))
        get(type)
        content = cached_logs.delete(type).join("\n")
        return 0 if content.empty?
        return file << content if file == $stdout

        content = "\n#{content}" if File.size?(file)
        File.write(file, content, mode: 'a')
      end

      # @return [Hash]
      #
      # Writes the logs for each type (Browser and Driver by default) to its own file, derived from the base path
      # (Defaults to AutomationHelpers.chrome_log_path) so that types are never mixed in a file. Returns the result
      # of #write_log_to_file for each type
      def write_all_logs_to_file(base_path = default_file_path, types: %i[browser driver])
        types.to_h { |type| [type, write_log_to_file(type, log_path_for(type, base_path))] }
      end

      private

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
