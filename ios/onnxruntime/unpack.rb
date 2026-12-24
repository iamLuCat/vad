require 'digest'
require 'fileutils'
require 'json'
require 'tmpdir'

# Checks the bundled ONNX Runtime against the hashes in source.json and unpacks it.
# Raises (and so stops `pod install`) if anything differs from the record.
module VadOnnxRuntime
  FRAMEWORK = 'onnxruntime.xcframework'.freeze

  def self.unpack(dir = File.dirname(File.expand_path(__FILE__)))
    source = JSON.parse(File.read(File.join(dir, 'source.json')))
    binaries = source['binaries_sha256']
    return if mismatch(dir, binaries).nil?

    zip = File.join(dir, source['archive']['file'])
    actual = Digest::SHA256.file(zip).hexdigest
    unless actual == source['archive']['sha256']
      raise "#{zip}: SHA-256 mismatch (expected #{source['archive']['sha256']}, got #{actual})"
    end

    # Unpack next to the target and move it into place only when it is complete, so
    # that an interrupted run never leaves a partly unpacked framework behind.
    Dir.mktmpdir('unpack-', dir) do |tmp|
      raise "failed to unzip #{zip}" unless system('unzip', '-q', zip, '-d', tmp)

      bad = mismatch(tmp, binaries)
      raise "#{bad}: SHA-256 mismatch after unpacking" if bad

      target = File.join(dir, FRAMEWORK)
      FileUtils.rm_rf(target)
      File.rename(File.join(tmp, FRAMEWORK), target)
    end
  end

  # Path of the first file that is missing or differs from the record, or nil when all
  # match. Info.plist has no recorded hash; CocoaPods cannot read the framework without it.
  def self.mismatch(dir, binaries)
    plist = File.join(FRAMEWORK, 'Info.plist')
    return plist unless File.file?(File.join(dir, plist))

    binaries.keys.find do |path|
      file = File.join(dir, path)
      !File.file?(file) || Digest::SHA256.file(file).hexdigest != binaries[path]
    end
  end
end
