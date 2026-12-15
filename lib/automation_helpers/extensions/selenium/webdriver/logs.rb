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
      # never write them, they will keep accumulating in memory. The type can be given as a String or Symbol
      def get(type)
        new_logs = @bridge.log(type)
        (cached_logs[type.to_sym] ||= []).concat(new_logs)
        new_logs
      end

      # @return [Integer]
      #
      # Write everything accumulated for this type (See #get) to a filepath (If provided), or the default file path
      # (Derived from the configured AutomationHelpers.chrome_log_path, with the type added to the filename e.g.
      # chrome.log -> chrome_browser.log). This does not fetch any logs itself, so call #get first to capture them.
      # If the file already has content, the logs are appended on a new line rather than overwriting it. Written logs
      # are cleared, so are never written twice. If writing fails, the logs are retained so that nothing is lost
      # (When writing to a path, anything partially written is removed again, so a retry never duplicates it). A file
      # passed in explicitly is used as-is (No type is added to its name), and can be a filepath or any IO (e.g.
      # $stdout). A File or Tempfile object is treated as a path (It is opened separately in append mode, not written
      # to through its own handle, so flush any buffered writes of your own first). Every write to an IO ends in a
      # newline, so repeated writes are always on separate lines. Returns the number of bytes written as per the
      # regular Ruby Filesystem method (0 if there is nothing to write)
      def write_log_to_file(type, file = log_path_for(type))
        write_cached_logs(type, file)
      end

      # @return [Hash]
      #
      # Fetches then writes the logs for each type (Browser and Driver by default) to its own file, derived from the base
      # path (Defaults to AutomationHelpers.chrome_log_path) so that types are never mixed in a file. When the base path
      # is an IO (e.g. $stdout), each type is preceded by a [type] header line instead. Returns the result of
      # #write_log_to_file for each type. A File or Tempfile object is treated as a path (Not written to through its
      # handle), so the type is added to its filename like any other path. Every type is fetched before any are written,
      # so a failed write never leaves logs unfetched. Types are then written one after another, so if one fails the
      # earlier types will already have been written (And cleared), whilst the failed type and any after it are retained
      # (Cached) to be retried with #write_log_to_file
      def write_all_logs_to_file(base_path = default_file_path, types: %i[browser driver])
        types.each { |type| get(type) }
        types.to_h { |type| [type, write_type(type, base_path)] }
      end

      # @return [nil]
      #
      # Discard the accumulated logs without writing them, for the type given (Or for every type if none is given)
      def clear_logs(type = nil)
        type.nil? ? cached_logs.clear : cached_logs.delete(type.to_sym)
        nil
      end

      private

      def write_type(type, base_path)
        target = log_path_for(type, base_path)
        write_cached_logs(type, target, labelled: io?(target))
      end

      # Writes (then clears) the cached logs for the type. When labelled, the header, logs and a trailing newline are
      # written in one go, so a failure can never leave a header behind without its logs
      def write_cached_logs(type, file, labelled: false)
        content = cached_logs.fetch(type.to_sym, []).join("\n")
        return 0 if content.empty?

        bytes = write_content(labelled ? "[#{type}]\n#{content}" : content, file)
        cached_logs.delete(type.to_sym)
        bytes
      end

      def write_content(content, file)
        return file.write("#{content}\n") if io?(file)

        append_to_path(content, file)
      end

      # Appends on a new line if the file already has content not ending in a newline. Uses a single handle, so the
      # check and the write cannot be separated by another writer, and removes any partial write if it fails
      def append_to_path(content, path)
        File.open(path, 'a+') do |handle|
          size = handle.size
          content = "\n#{content}" if needs_newline?(handle, size)
          write_or_rollback(handle, content, size)
        end
      end

      def write_or_rollback(handle, content, size)
        bytes = handle.write(content)
        handle.flush
        bytes
      rescue StandardError
        handle.truncate(size)
        raise
      end

      # True when the file has content that does not already end in a newline
      def needs_newline?(handle, size)
        return false if size.zero?

        handle.seek(size - 1)
        handle.read(1) != "\n"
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
