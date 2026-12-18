# frozen_string_literal: true

describe Selenium::WebDriver::Logs do
  # The Bridge is considered API Private, but we need to mock it!
  let(:bridge) { logs.instance_variable_get(:@bridge) }
  let(:logs) { capybara_session.driver.browser.logs }
  let(:dir) { Dir.mktmpdir }
  let(:path) { File.join(dir, 'chrome.log') }

  def stub_entry(message)
    instance_double(Selenium::WebDriver::LogEntry, to_s: message)
  end

  def read_log(name)
    File.read(File.join(dir, name))
  end

  def cached(type)
    logs.send(:cached_logs)[type]
  end

  def attempt_write(target)
    logs.write_all_logs_to_file(target, types: [:browser])
  rescue SystemCallError
    nil
  end

  def attempt_invalid_write
    logs.write_all_logs_to_file(path, types: %i[browser performance])
  rescue ArgumentError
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
    allow(bridge).to receive(:log).with(:browser).and_return([stub_entry('Browser message')])
    allow(bridge).to receive(:log).with(:driver).and_return([stub_entry('Driver message')])
  end

  after do
    AutomationHelpers.chrome_log_path = nil
    FileUtils.remove_entry(dir)
  end

  describe '#get' do
    %i[browser driver].each do |type|
      it "stores the response from #{type} logs" do
        expect { logs.get(type) }.to change(logs, :cached_logs).from({}).to(a_hash_including(type))
      end
    end

    it 'accumulates the logs from every call' do
      allow(bridge).to receive(:log).with(:browser).and_return(%w[First], %w[Second])

      2.times { logs.get(:browser) }

      expect(cached(:browser)).to eq(%w[First Second])
    end

    it 'returns only the new logs from each call' do
      allow(bridge).to receive(:log).with(:browser).and_return(%w[First], %w[Second])

      expect(Array.new(2) { logs.get(:browser) }).to eq([%w[First], %w[Second]])
    end

    it 'treats String and Symbol types as the same' do
      allow(bridge).to receive(:log).with('browser').and_return(%w[First])

      logs.get('browser')

      expect(cached(:browser)).to eq(%w[First])
    end
  end

  describe '#write_all_logs_to_file' do
    context 'when writing to a filepath' do
      it 'prefixes filenames that do not have a directory' do
        expect(logs.send(:log_path_for, :browser, 'chrome.log')).to eq('browser_chrome.log')
      end

      it 'writes the browser and driver logs to separate files, with the type as a prefix' do
        logs.write_all_logs_to_file(path)

        expect(Dir.children(dir)).to contain_exactly('browser_chrome.log', 'driver_chrome.log')
      end

      it 'writes the logs of each type to its own file' do
        logs.write_all_logs_to_file(path)

        contents = %w[browser driver].to_h { |type| [type, read_log("#{type}_chrome.log")] }
        expect(contents).to eq('browser' => 'Browser message', 'driver' => 'Driver message')
      end

      it 'only writes the requested types' do
        logs.write_all_logs_to_file(path, types: [:driver])

        expect(Dir.children(dir)).to eq(['driver_chrome.log'])
      end

      it 'returns the number of bytes written for each type' do
        expect(logs.write_all_logs_to_file(path)).to eq(browser: 'Browser message'.bytesize, driver: 'Driver message'.bytesize)
      end

      it 'writes nothing for a type that has no logs' do
        allow(bridge).to receive(:log).with(:driver).and_return([])

        expect(logs.write_all_logs_to_file(path)).to include(driver: 0)
      end

      it 'does not create a file for a type that has no logs' do
        allow(bridge).to receive(:log).with(:driver).and_return([])

        logs.write_all_logs_to_file(path)

        expect(Dir.children(dir)).to eq(['browser_chrome.log'])
      end

      it 'appends to a file that already has content' do
        File.write(File.join(dir, 'browser_chrome.log'), 'Existing line')

        logs.write_all_logs_to_file(path)

        expect(read_log('browser_chrome.log')).to eq("Existing line\nBrowser message")
      end

      it 'does not add a blank line when appending to a file that ends in a newline' do
        File.write(File.join(dir, 'browser_chrome.log'), "Existing line\n")

        logs.write_all_logs_to_file(path)

        expect(read_log('browser_chrome.log')).to eq("Existing line\nBrowser message")
      end

      it 'writes every accumulated log message, one per line' do
        allow(bridge).to receive(:log).with(:browser).and_return(%w[First], %w[Second])

        logs.get(:browser)
        logs.write_all_logs_to_file(path, types: [:browser])

        expect(read_log('browser_chrome.log')).to eq("First\nSecond")
      end

      it 'does not write the same logs twice' do
        allow(bridge).to receive(:log).with(:browser).and_return(%w[First], [])

        2.times { logs.write_all_logs_to_file(path, types: [:browser]) }

        expect(read_log('browser_chrome.log')).to eq('First')
      end

      it 'clears the cache once written' do
        logs.write_all_logs_to_file(path)

        expect(cached(:browser)).to be_nil
      end

      it 'retains the logs when writing fails, so they can be written later' do
        allow(bridge).to receive(:log).with(:browser).and_return(%w[First], [])

        attempt_write('/nonexistent_dir/chrome.log')
        logs.write_all_logs_to_file(path, types: [:browser])

        expect(read_log('browser_chrome.log')).to eq('First')
      end

      it 'removes any partial write when writing fails, so a retry does not duplicate it' do
        File.write(File.join(dir, 'browser_chrome.log'), 'Existing line')
        fail_after_partial_write

        attempt_write(path)

        expect(read_log('browser_chrome.log')).to eq('Existing line')
      end

      it 'accepts a file object as the filename' do
        File.open(path, 'w') { |file| logs.write_all_logs_to_file(file, types: [:browser]) }

        expect(read_log('browser_chrome.log')).to eq('Browser message')
      end

      it 'accepts a Pathname as the filename' do
        logs.write_all_logs_to_file(Pathname.new(path), types: [:browser])

        expect(read_log('browser_chrome.log')).to eq('Browser message')
      end

      it 'uses the configured filepath from chrome_log_path' do
        AutomationHelpers.chrome_log_path = path

        logs.write_all_logs_to_file

        expect(Dir.children(dir)).to contain_exactly('browser_chrome.log', 'driver_chrome.log')
      end

      it 'raises an ArgumentError for a type that is not browser or driver' do
        expect { logs.write_all_logs_to_file(path, types: %i[browser performance]) }.to raise_error(ArgumentError, /performance/)
      end

      it 'does not fetch anything when a type is invalid' do
        expect(bridge).not_to receive(:log)

        attempt_invalid_write
      end

      it 'raises an error when there is no configured filepath' do
        expect { logs.write_all_logs_to_file }.to raise_error(RuntimeError)
      end
    end

    context 'when writing to an IO' do
      let(:io) { StringIO.new }

      it 'writes each type to the IO, preceded by a header' do
        logs.write_all_logs_to_file(io)

        expect(io.string).to eq("[browser]\nBrowser message\n[driver]\nDriver message\n")
      end

      it 'writes the logs to $stdout' do
        console_output = capture_stdout { logs.write_all_logs_to_file($stdout) }

        expect(console_output).to eq("[browser]\nBrowser message\n[driver]\nDriver message\n")
      end

      it 'returns the number of bytes written for each type, including the header and newline' do
        expect(logs.write_all_logs_to_file(io, types: [:browser])).to eq(browser: "[browser]\nBrowser message\n".bytesize)
      end

      it 'separates repeated writes onto new lines' do
        allow(bridge).to receive(:log).with(:browser).and_return(%w[First], %w[Second])

        2.times { logs.write_all_logs_to_file(io, types: [:browser]) }

        expect(io.string).to eq("[browser]\nFirst\n[browser]\nSecond\n")
      end

      it 'writes the header and logs in a single write' do
        expect(io).to receive(:write).once.and_call_original

        logs.write_all_logs_to_file(io, types: [:browser])
      end

      it 'fetches and retains the logs of every type after a failed write so they can be retried', :aggregate_failures do
        failing_io = StringIO.new.tap { |stub| allow(stub).to receive(:write).and_raise(IOError) }

        expect { logs.write_all_logs_to_file(failing_io) }.to raise_error(IOError)
        expect(cached(:driver).map(&:to_s)).to eq(['Driver message'])
      end
    end
  end
end
