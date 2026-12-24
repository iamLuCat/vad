require 'digest'
require 'fileutils'
require 'json'

# Checks the bundled ONNX Runtime against the hashes in source.json and unpacks it.
# Raises (and so stops `pod install`) if anything differs from the record.
module VadOnnxRuntime
  def self.unpack(dir = File.dirname(File.expand_path(__FILE__)))
    source = JSON.parse(File.read(File.join(dir, 'source.json')))
    binaries = source['binaries_sha256']
    return if mismatch(dir, binaries).nil?

    zip = File.join(dir, source['archive']['file'])
    actual = Digest::SHA256.file(zip).hexdigest
    unless actual == source['archive']['sha256']
      raise "#{zip}: SHA-256 mismatch (expected #{source['archive']['sha256']}, got #{actual})"
    end

    FileUtils.rm_rf(File.join(dir, 'onnxruntime.xcframework'))
    raise "failed to unzip #{zip}" unless system('unzip', '-q', '-o', zip, '-d', dir)

    bad = mismatch(dir, binaries)
    raise "#{bad}: SHA-256 mismatch after unpacking" if bad
  end

  # Path of the first binary that is missing or has another hash, or nil when all match.
  def self.mismatch(dir, binaries)
    binaries.keys.find do |path|
      file = File.join(dir, path)
      !File.file?(file) || Digest::SHA256.file(file).hexdigest != binaries[path]
    end
  end
end
