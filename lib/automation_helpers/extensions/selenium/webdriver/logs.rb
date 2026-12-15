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
      # stored, so earlier fetches are never lost and entries are never duplicated. Entries are only released from the
      # cache once written (See #write_log_to_file) or discarded (See #clear_logs), so if you only ever fetch logs and
      # never write them, they will keep accumulating in memory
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
      # are cleared, so are never written twice. If writing fails, the logs are retained so that nothing is lost
      # (Note that if a write fails part way through, e.g. the disk fills up, the part that was written may be
      # written again by a later retry). A file passed in explicitly is used as-is (No type is added to its name), and
      # can be a filepath or any IO (e.g. $stdout). Returns the number of bytes written as per the regular Ruby
      # Filesystem method (0 if there is nothing to write)
      def write_log_to_file(type, file = log_path_for(type))
        content = cached_logs.fetch(type, []).join("\n")
        return 0 if content.empty?

        bytes = write_content(content, file)
        cached_logs.delete(type)
        bytes
      end

      # @return [Hash]
      #
      # Fetches then writes the logs for each type (Browser and Driver by default) to its own file, derived from the base
      # path (Defaults to AutomationHelpers.chrome_log_path) so that types are never mixed in a file. When the base path
      # is an IO (e.g. $stdout), each type is preceded by a [type] header line instead. Returns the result of
      # #write_log_to_file for each type. Types are written one after another, so if one fails the earlier types will
      # already have been written (And cleared), but the failed type (And any after it) are retained to be retried
      def write_all_logs_to_file(base_path = default_file_path, types: %i[browser driver])
        types.to_h do |type|
          get(type)
          [type, write_type(type, base_path)]
        end
      end

      # @return [nil]
      #
      # Discard the accumulated logs without writing them, for the type given (Or for every type if none is given)
      def clear_logs(type = nil)
        type.nil? ? cached_logs.clear : cached_logs.delete(type)
        nil
      end

      private

      def write_type(type, base_path)
        target = log_path_for(type, base_path)
        return write_log_to_file(type, target) unless io?(target) && cached_logs.fetch(type, []).any?

        target.write("[#{type}]\n")
        write_log_to_file(type, target).tap { target.write("\n") }
      end

      def write_content(content, file)
        return file.write(content) if io?(file)

        content = "\n#{content}" if needs_newline?(file)
        File.write(file, content, mode: 'a')
      end

      # True when the file has content that does not already end in a newline
      def needs_newline?(file)
        size = File.size?(file)
        size && File.binread(file, 1, size - 1) != "\n"
      end

      # Any IO-like target (e.g. $stdout, StringIO), as opposed to something that is a path (String, Pathname, File)
      def io?(target)
        !target.respond_to?(:to_path) && target.respond_to?(:write)
      end

      def log_path_for(type, base_path = default_file_path)
        return base_path if io?(base_path)

        path = base_path.respond_to?(:to_path) ? base_path.to_path : base_path.to_s
        extension = File.extname(path)
        "#{path.delete_suffix(extension)}_#{type}#{extension}"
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
