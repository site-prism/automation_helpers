# frozen_string_literal: true

module Selenium
  module WebDriver
    #
    # Additional useful methods to extend the Selenium::WebDriver::Logs class with
    #
    class Logs
      # @return [Array]
      #
      # Identical to the regular log fetch from Selenium (Only the entries since the previous fetch), but also caches
      # them per type so they can be written later. Entries stay cached until written (See #write_all_logs_to_file), so
      # if you never write them they will keep accumulating in memory. The type can be a String or Symbol
      def get(type)
        new_logs = @bridge.log(type)
        (cached_logs[type.to_sym] ||= []).concat(new_logs)
        new_logs
      end

      # @return [Hash]
      #
      # Fetches then writes the cached logs for each type (:browser and/or :driver, both by default) to its own file,
      # then clears them. The filename (Defaults to AutomationHelpers.chrome_log_path) is a suffix, with the type added
      # as a prefix to the file name (logs/chrome.log -> logs/browser_chrome.log), and logs are appended on a new line to
      # any existing content. Any IO (e.g. $stdout) can be given instead, with each type preceded by a [type] header.
      # If a write fails the logs stay cached for the next call, and any partial write to a file is removed.
      # Returns the number of bytes written for each type. Raises an ArgumentError for any other type
      def write_all_logs_to_file(filename = default_file_path, types: log_types)
        invalid_types = types - log_types
        raise ArgumentError, "Invalid log types #{invalid_types}, must be any of #{log_types}" unless invalid_types.empty?

        types.each { |type| get(type) }
        types.to_h { |type| [type, write_type(type, filename)] }
      end

      private

      # Appends on a new line if the file has content that does not end in one, using a single handle
      def append_to_path(content, path)
        File.open(path, 'a+') do |handle|
          size = handle.size
          content = "\n#{content}" if needs_newline?(handle, size)
          write_or_rollback(handle, content, size)
        end
      end

      def cached_logs
        @cached_logs ||= {}
      end

      def default_file_path
        AutomationHelpers.chrome_log_path ||
          raise('Set the path to store logs using AutomationHelpers.chrome_log_path= or pass in a filename directly')
      end

      # Any IO-like target (e.g. $stdout, StringIO), as opposed to a path (String, Pathname, File)
      def io?(target)
        !target.respond_to?(:to_path) && target.respond_to?(:write)
      end

      # Prefixes the file name (Not the directory) with the type, e.g. logs/chrome.log -> logs/browser_chrome.log
      def log_path_for(type, filename)
        return filename if io?(filename)

        path = filename.respond_to?(:to_path) ? filename.to_path : filename.to_s
        directory, separator, name = path.rpartition('/')
        "#{directory}#{separator}#{type}_#{name}"
      end

      def log_types = %i[browser driver]

      def needs_newline?(handle, size)
        return false if size.zero?

        handle.seek(size - 1)
        handle.read(1) != "\n"
      end

      # Removes any partial write if it fails, so that a retry never duplicates it
      def write_or_rollback(handle, content, size)
        bytes = handle.write(content)
        handle.flush
        bytes
      rescue StandardError
        handle.truncate(size)
        raise
      end

      # Writes then clears the cached logs. An IO gets its header, logs and newline in one write, so a failure cannot
      # leave a header behind
      def write_type(type, filename)
        target = log_path_for(type, filename)
        content = cached_logs.fetch(type, []).join("\n")
        return 0 if content.empty?

        bytes = io?(target) ? target.write("[#{type}]\n#{content}\n") : append_to_path(content, target)
        cached_logs.delete(type)
        bytes
      end
    end
  end
end
