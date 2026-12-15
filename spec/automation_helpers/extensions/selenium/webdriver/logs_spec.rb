# frozen_string_literal: true

describe Selenium::WebDriver::Logs do
  # The Bridge is considered API Private, but we need to mock it!
  let(:bridge) { logs.instance_variable_get(:@bridge) }
  let(:log_entry) { instance_double(Selenium::WebDriver::LogEntry, to_s: 'Time - SEV - Browser or Driver Message') }
  let(:logs) { capybara_session.driver.browser.logs }
  let(:file) { Tempfile.new('foo') }

  def stub_entry(message)
    instance_double(Selenium::WebDriver::LogEntry, to_s: message)
  end

  def attempt_write(type, path)
    logs.write_log_to_file(type, path)
  rescue SystemCallError
    nil
  end

  # Opens files as normal, but every write puts a few bytes in the file and then fails (e.g. a disk filling up)
  def fail_after_partial_write
    allow(File).to receive(:open).and_wrap_original do |original, *args, &block|
      original.call(*args) do |handle|
        allow(handle).to(receive(:write)) { |content| handle.syswrite(content[0, 3]) && raise(Errno::ENOSPC) }
        block.call(handle)
      end
    end
  end

  before do
    allow(bridge).to receive(:log).with(type).and_return([log_entry])
  end

  context 'when logging browser messages' do
    let(:type) { :browser }

    describe '#get' do
      it 'stores the response from browser logs' do
        expect { logs.get(type) }.to change(logs, :cached_logs).from({}).to(a_hash_including(type))
      end
    end

    describe '#write_log_to_file' do
      before { logs.get(type) }

      after do
        AutomationHelpers.chrome_log_path = nil
        file.close!
      end

      it 'writes the log messages to a filepath' do
        logs.write_log_to_file(type, file.path)

        expect(file.read).to eq(log_entry.to_s)
      end

      it 'creates the file when it does not exist' do
        Dir.mktmpdir do |dir|
          path = File.join(dir, 'new_log.txt')

          logs.write_log_to_file(type, path)

          expect(File.read(path)).to eq(log_entry.to_s)
        end
      end

      it 'appends the log messages to a file that already has content' do
        File.write(file.path, 'Existing line')

        logs.write_log_to_file(type, file.path)

        expect(file.read).to eq("Existing line\n#{log_entry}")
      end

      it 'does not add a blank line when appending to a file that ends in a newline' do
        File.write(file.path, "Existing line\n")

        logs.write_log_to_file(type, file.path)

        expect(file.read).to eq("Existing line\n#{log_entry}")
      end

      it 'writes the log messages to any IO target' do
        io = StringIO.new

        logs.write_log_to_file(type, io)

        expect(io.string).to eq("#{log_entry}\n")
      end

      it 'separates repeated writes to an IO onto new lines' do
        io = StringIO.new
        logs.write_log_to_file(type, io)
        logs.get(type)
        logs.write_log_to_file(type, io)

        expect(io.string).to eq("#{log_entry}\n#{log_entry}\n")
      end

      it 'removes any partial write when writing to a path fails, so a retry does not duplicate it' do
        File.write(file.path, 'Existing line')
        fail_after_partial_write

        attempt_write(type, file.path)

        expect(File.read(file.path)).to eq('Existing line')
      end

      it 'writes every accumulated log message to a filepath, one per line' do
        logs.get(type)
        logs.write_log_to_file(type, file.path)

        expect(file.read).to eq("#{log_entry}\n#{log_entry}")
      end

      it 'writes the log messages to $stdout' do
        console_output = capture_stdout do
          logs.write_log_to_file(type, $stdout)
        end

        expect(console_output).to eq("#{log_entry}\n")
      end

      it 'returns the number of bytes written to $stdout' do
        bytes = nil
        capture_stdout { bytes = logs.write_log_to_file(type, $stdout) }

        expect(bytes).to eq("#{log_entry}\n".bytesize)
      end

      it 'retains the logs when writing fails, so they can be written later' do
        attempt_write(type, '/nonexistent_dir/log.txt')
        logs.write_log_to_file(type, file.path)

        expect(file.read).to eq(log_entry.to_s)
      end

      it 'uses a filepath derived from chrome_log_path, including the log type' do
        Dir.mktmpdir do |dir|
          AutomationHelpers.chrome_log_path = File.join(dir, 'chrome.log')

          logs.write_log_to_file(type)

          expect(File.read(File.join(dir, "chrome_#{type}.log"))).to eq(log_entry.to_s)
        end
      end

      it 'raises an error when there is no configured filepath' do
        expect { logs.write_log_to_file(type) }.to raise_error(RuntimeError)
      end
    end
  end

  context 'when logging driver messages' do
    let(:type) { :driver }

    describe '#get' do
      it 'stores the response from browser logs' do
        expect { logs.get(type) }.to change(logs, :cached_logs).from({}).to(a_hash_including(type))
      end
    end

    describe '#write_log_to_file' do
      before { logs.get(type) }

      after do
        AutomationHelpers.chrome_log_path = nil
        file.close!
      end

      it 'writes the log messages to a filepath' do
        logs.write_log_to_file(type, file.path)

        expect(file.read).to eq(log_entry.to_s)
      end

      it 'creates the file when it does not exist' do
        Dir.mktmpdir do |dir|
          path = File.join(dir, 'new_log.txt')

          logs.write_log_to_file(type, path)

          expect(File.read(path)).to eq(log_entry.to_s)
        end
      end

      it 'appends the log messages to a file that already has content' do
        File.write(file.path, 'Existing line')

        logs.write_log_to_file(type, file.path)

        expect(file.read).to eq("Existing line\n#{log_entry}")
      end

      it 'writes every accumulated log message to a filepath, one per line' do
        logs.get(type)
        logs.write_log_to_file(type, file.path)

        expect(file.read).to eq("#{log_entry}\n#{log_entry}")
      end

      it 'writes the log messages to $stdout' do
        console_output = capture_stdout do
          logs.write_log_to_file(type, $stdout)
        end

        expect(console_output).to eq("#{log_entry}\n")
      end

      it 'uses a filepath derived from chrome_log_path, including the log type' do
        Dir.mktmpdir do |dir|
          AutomationHelpers.chrome_log_path = File.join(dir, 'chrome.log')

          logs.write_log_to_file(type)

          expect(File.read(File.join(dir, "chrome_#{type}.log"))).to eq(log_entry.to_s)
        end
      end

      it 'raises an error when there is no configured filepath' do
        expect { logs.write_log_to_file(type) }.to raise_error(RuntimeError)
      end
    end
  end

  context 'when logs are captured across multiple fetches' do
    let(:type) { :browser }

    # Plain values (Rather than a memoized let), as only their string form matters when writing
    def batches
      [%w[First], %w[Second]]
    end

    after { file.close! }

    it 'accumulates the logs from every #get call' do
      allow(bridge).to receive(:log).with(type).and_return(*batches)

      2.times { logs.get(type) }

      expect(logs.send(:cached_logs)[type]).to eq(batches.flatten)
    end

    it 'returns only the new logs from each #get call' do
      allow(bridge).to receive(:log).with(type).and_return(*batches)

      expect(Array.new(2) { logs.get(type) }).to eq(batches)
    end

    it 'writes all of the accumulated logs' do
      allow(bridge).to receive(:log).with(type).and_return(*batches)

      2.times { logs.get(type) }
      logs.write_log_to_file(type, file.path)

      expect(File.read(file.path)).to eq("First\nSecond")
    end

    it 'does not write the same logs twice' do
      allow(bridge).to receive(:log).with(type).and_return(*batches)

      logs.get(type)
      2.times { logs.write_log_to_file(type, file.path) }

      expect(File.read(file.path)).to eq('First')
    end

    it 'treats String and Symbol types as the same' do
      allow(bridge).to receive(:log).with('browser').and_return([log_entry])
      logs.get('browser')

      expect(logs.write_log_to_file(:browser, file.path)).to eq(log_entry.to_s.bytesize)
    end

    it 'discards the logs of the given type with #clear_logs' do
      logs.get(type)
      logs.clear_logs(type)

      expect(logs.write_log_to_file(type, file.path)).to eq(0)
    end

    it 'discards the logs of every type with #clear_logs' do
      allow(bridge).to receive(:log).with(:driver).and_return([log_entry])
      %i[browser driver].each { |t| logs.get(t) }
      logs.clear_logs

      expect(logs.send(:cached_logs)).to be_empty
    end

    it 'does not fetch outstanding logs' do
      expect(bridge).not_to receive(:log)

      logs.write_log_to_file(type, file.path)
    end

    it 'writes nothing when there are no logs' do
      allow(bridge).to receive(:log).with(type).and_return([])
      logs.get(type)

      expect(logs.write_log_to_file(type, file.path)).to eq(0)
    end
  end

  describe '#write_all_logs_to_file' do
    let(:type) { :browser }

    before do
      allow(bridge).to receive(:log).with(:browser).and_return([stub_entry('Browser message')])
      allow(bridge).to receive(:log).with(:driver).and_return([stub_entry('Driver message')])
    end

    after do
      AutomationHelpers.chrome_log_path = nil
      FileUtils.rm_f(["#{file.path}_browser", "#{file.path}_driver"])
      file.close!
    end

    it 'writes the browser and driver logs to separate files' do
      Dir.mktmpdir do |dir|
        logs.write_all_logs_to_file(File.join(dir, 'chrome.log'))

        contents = %w[browser driver].to_h { |type| [type, File.read(File.join(dir, "chrome_#{type}.log"))] }
        expect(contents).to eq('browser' => 'Browser message', 'driver' => 'Driver message')
      end
    end

    it 'appends to files that already have content' do
      Dir.mktmpdir do |dir|
        File.write(File.join(dir, 'chrome_browser.log'), 'Existing line')

        logs.write_all_logs_to_file(File.join(dir, 'chrome.log'))

        expect(File.read(File.join(dir, 'chrome_browser.log'))).to eq("Existing line\nBrowser message")
      end
    end

    it 'only writes the requested types' do
      Dir.mktmpdir do |dir|
        logs.write_all_logs_to_file(File.join(dir, 'chrome.log'), types: [:driver])

        expect(Dir.children(dir)).to eq(['chrome_driver.log'])
      end
    end

    it 'writes the logs to $stdout' do
      console_output = capture_stdout { logs.write_all_logs_to_file($stdout) }

      expect(console_output).to eq("[browser]\nBrowser message\n[driver]\nDriver message\n")
    end

    it 'writes the header and logs to an IO in a single write' do
      io = StringIO.new
      expect(io).to receive(:write).once.and_call_original

      logs.write_all_logs_to_file(io, types: [:browser])
    end

    it 'fetches and retains the logs of every type after a failed write so they can be retried', :aggregate_failures do
      io = StringIO.new.tap { |stub| allow(stub).to receive(:write).and_raise(IOError) }

      expect { logs.write_all_logs_to_file(io) }.to raise_error(IOError)
      expect(logs.write_log_to_file(:driver, file.path)).to eq('Driver message'.bytesize)
    end

    it 'accepts a file object as the base path' do
      logs.write_all_logs_to_file(file)

      expect(File.read("#{file.path}_browser")).to eq('Browser message')
    end

    it 'uses the configured filepath from chrome_log_path' do
      Dir.mktmpdir do |dir|
        AutomationHelpers.chrome_log_path = File.join(dir, 'chrome.log')

        logs.write_all_logs_to_file

        expect(Dir.children(dir)).to contain_exactly('chrome_browser.log', 'chrome_driver.log')
      end
    end

    it 'raises an error when there is no configured filepath' do
      expect { logs.write_all_logs_to_file }.to raise_error(RuntimeError)
    end
  end
end
