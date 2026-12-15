## <sub>main</sub>
#### _Unreleased_

**Breaking Changes**
* `Selenium::WebDriver::Logs#write_log_to_file` no longer fetches logs itself, so it only writes what has already been captured by `Selenium::WebDriver::Logs#get`. Calling it without a prior `#get` now writes nothing (Returns 0). Call `#get(type)` first, or use `#write_all_logs_to_file` which fetches for you

**Removals**

**New**
* Added `Selenium::WebDriver::Logs#clear_logs` to discard the accumulated logs (For a type, or all types) without writing them
* Added `Selenium::WebDriver::Logs#write_all_logs_to_file` to write the Browser and Driver logs (Or the `types:` requested) in a single call (Fetching then writing each). Each type is written to its own file, derived from the base path (e.g. `chrome.log` -> `chrome_browser.log` and `chrome_driver.log`), so they are never mixed. When writing to an IO such as `$stdout`, each type is preceded by a `[type]` header line

**Changes**
* `Selenium::WebDriver::Logs#get` now accumulates logs across calls, rather than overwriting the previously stored logs. It still returns only the new entries from that fetch
* `Selenium::WebDriver::Logs#write_log_to_file` now writes everything accumulated by `#get`, then clears it (Logs are never written twice, and are retained if writing fails). Nothing is written when there are no logs
* `Selenium::WebDriver::Logs#write_log_to_file` now derives its default file from `AutomationHelpers.chrome_log_path` including the log type (e.g. `chrome.log` -> `chrome_browser.log`), so different log types are never mixed in one file
* `Selenium::WebDriver::Logs#write_log_to_file` now appends to a file that already has content (On a new line, unless it already ends in one), rather than overwriting it. Any IO-like target (e.g. `$stdout`, `StringIO`) can be written to. Every write to an IO ends in a newline so repeated writes are on separate lines, and if writing to a path fails part way, the partial write is removed so a retry never duplicates it. `Logs#get` and `Logs#clear_logs` accept the type as a String or Symbol

**Updates**

**Bugfixes**

**Security**

## <sub>v7.1.1</sub>
#### _Nov. 13, 2026_
**Changes**
* Add info about changes to the HTTP cookie patch and begin deprecation process

**Updates**
* Bumped development dependencies
  * `rubocop` to `~> 1.92.2`
  * `rubocop-performance` to `~> 1.27.0`

**Bugfixes**
* `Selenium::WebDriver::Logs#write_log_to_file` now writes every log entry (One per line), instead of overwriting the file with each entry

**Security**
* Use SHA pinning for GHA pipelines

## <sub>v7.1</sub>
#### _Jul. 22, 2026_
**New**
* A new `AutomationHelpers::Patches::HTTPCookie` patch has been added to fix an issue where datetime casting wasn't possible
* Added new HTTPCookie extensions
  * `HTTP::Cookie` now has a hashified response (`#to_h`), that responds with an object similar to a selenium cookie
  * `HTTP::CookieJar` now has a `#include?` method that returns whether a cookie is present in the jar
  * `HTTP::CookieJar` now has a `#cookie_named` method that requires a name and returns the cookie accordingly named in the jar
* Added a new extension for `Capybara::Node::Element` / `Selenium::WebDriver::Element` to scroll an element into view
  * This will always place it in the middle of the screen

**Changes**
* Added caveat note for `CapybaraWindow` patch, as it may cause issues with network interception
* Raise the minimum selenium support from `4.18` to `4.22`

**Bugfixes**
* Handle Selenium v4.45+ giving safari a slightly different name based on whether TP is used or not

## <sub>v7.0</sub>
#### _Mar. 6, 2026_
**Breaking Changes**
* Minimum ruby version is now `3.3`
* The `AutomationHelpers::Patches::Capybara` has been renamed to `AutomationHelpers::Patches::CapybaraSafariText` to be more descriptive of its purpose, and to allow for future Capybara patches to be added without confusion
  * This patch is still only for Safari, and the name change is purely for clarity
  * This patch is now marked as deprecated, and will be marked as prevented from use in 1 year

**New**
* A new `AutomationHelpers::Patches::CapybaraWindow` patch has been added to fix an issue where the first opened `window`
could not be closed due to a quirk in the way Capybara handles window handles. This patch ensures that all window handles are
properly tracked and can be closed as expected

**Updates**
* With the release of v7, all IE logic / code / behaviour is now in maintenance mode. It will all be removed in v8

## <sub>v6.0</sub>
#### _Jan. 6, 2026_
**Breaking Changes**
* Minimum ruby version is now `3.1`
* Removed support for iOS versions below 14, and android versions below 10
  * Corresponding bumps to appium versions used also made (Latest v1 usage for legacy systems, otherwise much more modern)

**Removals**
* Removed the `AutomationHelpers.logger` instance. Simplified all messages and output to `$stdout` by default

**Updates**
* Optimised some bits of patch code / tests to be slightly more efficient
* Internal changes to permit higher dev dependencies

## <sub>v5.2.0</sub>
#### _Dec. 3, 2024_
**Updates**
* Deprecated the `AutomationHelpers::Patches::SeleniumLogger` patch added in v0.4
  * This has been fixed on a combination of Ruby 3.2+ and a modern version of RubyMine (Where
  the primary problem was noticed), It will remain deprecated for 1 year

## <sub>v5.1.0</sub>
#### _Dec. 2, 2024_
**Changes**
* Removed redundant `spec` code

**Updates**
* Permit `Options` customisation within Local, Remote and Browserstack Drivers

* Newer versions used for selenium grid, IE driver and appium when using Browserstack drivers

* Miscellaneous CI updates to workflows / versions

## <sub>v5.0.1</sub>
#### _Jan. 29, 2024_
**Updates**
* CI workflow now tests Ruby 3.3. Low spec gemfiles bumped accordingly

**Bugfixes**

## <sub>v5.0</sub>
#### _Aug. 17, 2023_
**Breaking Changes**
* The v4 local driver is now instantiated completely differently, with a different key and payload
  * This is to facilitate the switch to SM and also tidying up some deprecation notices
  * Remote / Browserstack drivers are unaffected

* Minimum ruby version is now `3.0`

* The `AutomationHelpers.logger` has now been massively simplified. Everything logs at `INFO` level now
  * You can't alter/detect the level of the logger (It's always INFO)
  * You can't overwrite / pipe the logger to a different object
  * You are still able to switch the `log_path` and decide where to pipe the existing log to

**Removals**
* The logger can no longer be customised, other than the `log_path`

* Some legacy code that was supporting old pre v4.0 selenium is now removed in internal tests

* Removed 3 patches from gem
  * `AutomationHelpers::Patches::ParallelCucumber` - which helped fix CLI args for cucumber in parallel has
    been deprecated for over a year, and banned from usage for the previous 6 months
  * `AutomationHelpers::Patches::SeleniumOptions` - which fixed some options not being cased right for
    firefox and safari drivers has been deprecated for 18 months, and banned from usage for the previous 12 months
  * `AutomationHelpers::Patches::SeleniumManager` - which fixed the `httpOnly` property of cookies not being made
    available has been deprecated for over 2 years, and banned from usage for the previous 18 months

**New**
* Edge can now be used as a remote browser in a dockerized grid

**Changes**
* Safari Capabilities are now just a vanilla `{}` as the STP driver name is correctly determined and set
by the `Selenium::WebDriver::Safari::Options` instance

* The appium versions usable are now unlocked all up to the final `v1.x` revision.
  * In accordance with this, the minimum iOS version supported is now v12 (Was v11)

* The CI now runs on the latest LTS version of Ubuntu, and latest bundler

* Selenium Manager is now exclusively used for all testing of browsers, accordingly `webdrivers` is no longer a dev dependency

* The legacy `headless!` helper has now been removed. Chrome/Edge now accordingly use the new `--headless=new` flag

**Updates**
* Rubocop updates across the suite of gems

**Bugfixes**
* Some of the device specs were slightly incorrect and are now realistic

## <sub>v4.1.1</sub>
#### _Aug. 16, 2023_
**New**
* Run CI for Ruby `3.2`

* Add dependabot into repo

**Changes**
* All patches are now more unrestricted in the gemspec

**Bugfixes**
* `String.alphabet_char` was referencing `Array` extension 
  * Now runs of its own volition so you won't get a `NoMethodError`

* Fix missing configuration for Safari Capabilities when running in remote or browserstack
  * NB: For now remote execution isn't possible as there isn't a grid image for this

* CI config for both workflows and dependabot was slightly incorrect

## <sub>v4.1</sub>
#### _Nov. 1, 2022_
**New**
* Added extension for `String#to_bool`

* Added extensions for `Array.alphabet` and `String.alphabet_char`
  * These take a single argument for the casing of the alphabet (Defaults to upper case by default)

**Changes**
* Fixed up all outstanding cop offenses for rubocop (And bumped all rubocop gems)

* Fixed an issue where the CI flows weren't switching ruby correctly

## <sub>v4.0.1</sub>
#### _Aug. 22, 2022_
**New**
* Added in new rubocop subgems
  * Existing rubocop config has been slightly amended to avoid long arrays/hashes breaking the rules
  * TODO file re-generated (and partially fixed), to show what other cop offenses need tackling
  * Updated `rubocop` to a later version

**Changes**
* Updated testing matrix for CI
  * Removed selenium alpha testing, added ruby 3.1

* Removed all references to beta versions in `#deprecate_from` and `#prevent_usage_from` in patches

* `parallel_cucumber` now references a version instead of a date for `#deprecate_from` which is of a similar time

* Fixed some documentation in `SeleniumOptions` patch

## <sub>v4.0</sub>
#### _Nov. 19, 2021_
**Breaking Changes**
* Gem has been renamed to `automation_helpers` to facilitate move to fully OSS
  * All namespaces will need to be updated: **See 
    [HERE](https://github.com/site-prism/automation_helpers/blob/main/UPGRADING.md) for details**
  * Usage of all specs now reflects new name
  * New License (Moved to BSD-3-Clause in line with other SitePrism frameworks)
  * New style guide based on standard rubocop (Still some issues to fix)

**New**
* Added new extension to Selenium Logs to improve Console Logging
  * Console Logging is now non-destructive and all logs when fetched are cached (To be later written to a file)
  * Console Logging can piped to a file or `$stdout` Using `#write_log_to_file`

**Bugfixes**
* Fix `require` errors in Driver registration process
  * Some of the internal nested selenium code (Options / Capabilities e.t.c.), is not supported to be loaded
  individually and instead should be loaded as a full package

## <sub>v3.0.2</sub>
#### _Sep. 20, 2021_
**Removals**
* As we're using GHA we don't need rake tasks anymore
  * `rake` is no longer a dev dependency

**New**
* Added testing for a matrix of ruby / selenium versions
  * Initially we're testing alpha/beta/latest versions of selenium against ruby 2.7 and 3.0

* Added Local Edge driver tests
  * Previously, there weren't any tests for Edge driver

**Bugfixes**
* Fix Load error in Edge Options
  * Mac Edge was not properly processing the browser name by default
## <sub>v3.0.1</sub>
#### _Sep. 07, 2021_
**Bugfixes**
* Fixed load error in Selenium Webdriver Edge
  * This issue was due to Selenium changing their path for Edge Options during the V4 betas
  
## <sub>v3.0</sub>
#### _Sep. 02, 2021_
**Breaking Changes**
* Altered format / structure of patches to accept either...
  * `#deprecation_notice_date` (Time) or `#deprecate_from` (Gem version)
  * `#prevent_usage_date` (Time) or `#prevent_usage_from` (Gem version)

* Rewrote public API of Browserstack Drivers
  * Uses a similar `.for` notation to the remote API.
  * Removes the need to provide the custom capabilities class (where it can be directly determined)

* New (private), API for Capabilities which mirrors Options

**Removals**
* Removed all Docker/Jenkins code as we now use GHA as our CI pipeline

**New**
* Added **working** Browserstack-specific capabilities for Android driver (Previously were hard-coded and placeholder)

**Changes**
* Amalgamation / Standardisation down of tests and namespaces
  * The previous v3 internet explorer namespace has been moved to v4 because it was actually a v4 driver

## <sub>v2.2</sub>
#### _Aug. 12, 2021_
**New**
* Added Parallel Tests patch
  * The converted order of the command line options passed to cucumber was incorrect

## <sub>v2.1</sub>
#### _Jul. 26, 2021_
**New**
* Added extension for `Capybara::Node::Element#stale?`

* Added Browserstack Base driver (capabilities / options)

## <sub>v2.0.1</sub>
#### _Jun. 18, 2021_
**Bugfixes**
* Fixed iOS capabilities to accept a device name as well as an ios version

## <sub>v2.0</sub>
#### _Jun. 17, 2021_
**Breaking Changes**
* Options class refactors
  * Now is no longer directly instantiated -> `Options.new(browser)` becomes `Options.for(browser)`
  * Removed a few lines of redundant code that was duplicating some effort

**New**
* Added Browserstack-specific capabilities for drivers (Chrome, Android, Ios, Internet Explorer)

**Bugfixes**
  * Fixed an issue where requiring just the local v4 driver wouldn't work due to not `require`ing selenium capabilities

## <sub>v1.1</sub>
#### _May. 4, 2021_
**New**
* Added extensions for `Array#uniq?` and `Array#non_uniq`

## <sub>v1.0</sub>
#### _Mar. 24, 2021_
**Breaking Changes**
* Altered the Selenium Logger patch
  * No longer require an input logger object (Only operates on selenium logger)
  * Renamed the class to reflect the change

* Altered the dependency requirements of the gem
  * Selenium / Capybara are no longer required to make the gem work (They never were)
  * In order to perform the regular patching on selenium / capybara, you would still need them in that situation

**Removals**
* Removed sample patch code in preparation for first major release

**New**
* Added Selenium Cookie patch
  * The cookie converter algorithm inside Selenium wasn't bubbling up the `httpOnly` property

* Logging for this gem is now switched on by default (Level `:INFO`)

* Updated the gem to require Ruby 2.7+
  * This enables us to use the latest style guide changes from the `citizens-advice-style-ruby` gem

* Added extensions for `String#pascalize` and `String#snake_case`

* Added extensions for Cucumber
  * `Cucumber::Core::Test::Case#feature_file_name`
  * `Cucumber::Core::Test::Case#feature_file_path`

* Added extensions for Capybara
  * `Capybara::Node::Element#horizontal_position`
  * `Capybara::Node::Element#vertical_position`

**Updates**
* Updated gemspec
  * Don't expect feature files
  * Use latest rspec
  * Migrate all runtime dependencies to dev dependencies
    * Each of the patches / extensions are completely independent

**Bugfixes**
* Fixed Firefox log level to be the correct low-level one (`trace` not `info`)

## <sub>v0.4</sub>
#### _Feb. 22, 2021_
**New**
* Added sample code / specs for patches
  * This will now enable all future patches to conform to a sensible structure
  * Use shared examples to allow faster writing of new patch tests

* Added Logger patch
  * Selenium Webdriver Logger auto-writes when set to any level below `:WARN`. We need
  to ensure that when it writes it uses `binmode` to avoid encoding special characters

* Added Selenium Options patch
  * When using a Safari or Firefox driver, there was a bug where it didn't properly
  camelCase the `browserName` property when using both capabilities and options properties
  during driver creation

* Added Capybara Safari text patch
  * Due to Safari having lots of issues with their driver. The w3c standard endpoint
  that is used by driver consumers isn't returning correct text. This patches the already
  patched Capybara patch, to ensure all calls to `#text` return expected values

**Updates**
* The docker files are now slightly lighter

* LICENSE year update

## <sub>v0.3</sub>
#### _Jan. 15, 2021_
**New**
* Added remote (grid), driver creation

**Bugfixes**
* Add Local Safari driver tests
  * Previously these complained of an issue in missing browser / driver. This is now stubbed

## <sub>v0.2.1</sub>
#### _Jan. 11, 2021_
**New**
* Added CI pipeline to repo

* Added Logging functionality to gem. Currently set to de-activated (Unknown level by default)

**Bugfixes**
* Fixed Safari Capabilities creation on Local Driver
  * The v4 capabilities pass a 2-element array, but the STP usage was getting overwritten

* Fixed `.ruby-version` file forcing users to use `2.7.2` (When the gem supports v2.6 of ruby)

## <sub>v0.2</sub>
#### _Dec. 03, 2020_
**Breaking Changes**
* Rename of suite to `ca_testing`

**New**
* Added local driver creation

## <sub>v0.1</sub>
#### _Nov. 27, 2020_
**New**
* Added base changelog, versioning, and cut blank gem

* Made suite fully rubocop compliant with CA styles

* Dockerized suite
