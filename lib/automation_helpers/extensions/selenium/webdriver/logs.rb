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
      # cache once written (See #write_all_logs_to_file), so if you only ever fetch logs and never write them, they will keep
      # accumulating in memory. The type can be given as a String or Symbol
      def get(type)
        new_logs = @bridge.log(type)
        (cached_logs[type.to_sym] ||= []).concat(new_logs)
        new_logs
      end

      # @return [Hash]
      #
      # Fetches then writes the logs for each type (Browser and Driver by default) to its own file. The filename given
      # (Defaults to AutomationHelpers.chrome_log_path) is used as a suffix, with the type added as a prefix to the file
      # name, so that types are never mixed in a file (e.g. logs/chrome.log -> logs/browser_chrome.log and
      # logs/driver_chrome.log). Only the file name is changed, not the directory. If the file already has content, the
      # logs are appended on a new line rather than overwriting it. When an IO is given instead (e.g. $stdout), each type
      # is preceded by a [type] header line, and every write ends in a newline so that repeated writes are always on
      # separate lines. A File or Tempfile object is treated as a path (It is opened separately in append mode, not
      # written to through its own handle, so flush any buffered writes of your own first).
      #
      # Everything accumulated for each type (See #get) is written, then cleared, so logs are never written twice. If
      # writing fails, the logs are retained so that nothing is lost, and anything partially written to a path is
      # removed again, so a retry never duplicates it. Every type is fetched before any are written, so a failed write
      # never leaves logs unfetched. Types are then written one after another, so if one fails the earlier types will
      # already have been written (And cleared), whilst the failed type and any after it are retained (Cached) to be
      # written by the next call. Returns the number of bytes written for each type, as per the regular Ruby Filesystem
      # method (0 if there is nothing to write)
      def write_all_logs_to_file(filename = default_file_path, types: %i[browser driver])
        types.each { |type| get(type) }
        types.to_h { |type| [type, write_type(type, filename)] }
      end

      private

      # Appends on a new line if the file already has content not ending in a newline. Uses a single handle, so the
      # check and the write cannot be separated by another writer, and removes any partial write if it fails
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
        AutomationHelpers.chrome_log_path || raise(missing_file_path_error)
      end

      # Any IO-like target (e.g. $stdout, StringIO), as opposed to something that is a path (String, Pathname, File)
      def io?(target)
        !target.respond_to?(:to_path) && target.respond_to?(:write)
      end

      # Adds the type as a prefix to the file name (Not the directory), e.g. logs/chrome.log -> logs/browser_chrome.log
      def log_path_for(type, filename)
        return filename if io?(filename)

        path = filename.respond_to?(:to_path) ? filename.to_path : filename.to_s
        path.sub(%r{[^/]*\z}) { |name| "#{type}_#{name}" }
      end

      def missing_file_path_error
        'Set the path to store logs using AutomationHelpers.chrome_log_path= or pass in a filepath directly to #write_all_logs_to_file'
      end

      # True when the file has content that does not already end in a newline
      def needs_newline?(handle, size)
        return false if size.zero?

        handle.seek(size - 1)
        handle.read(1) != "\n"
      end

      # Yields the cached logs for the type (Joined one per line), then clears them once the block has succeeded.
      # Returns 0 without yielding if there is nothing to write
      def with_cached_logs(type)
        content = cached_logs.fetch(type.to_sym, []).join("\n")
        return 0 if content.empty?

        bytes = yield content
        cached_logs.delete(type.to_sym)
        bytes
      end

      def write_content(content, file)
        return file.write("#{content}\n") if io?(file)

        append_to_path(content, file)
      end

      def write_or_rollback(handle, content, size)
        bytes = handle.write(content)
        handle.flush
        bytes
      rescue StandardError
        handle.truncate(size)
        raise
      end

      # For an IO, the header, logs and trailing newline are written in one go, so a failure can never leave a header
      # behind without its logs
      def write_type(type, filename)
        target = log_path_for(type, filename)
        with_cached_logs(type) { |content| write_content(io?(target) ? "[#{type}]\n#{content}" : content, target) }
      end
    end
  end
end
