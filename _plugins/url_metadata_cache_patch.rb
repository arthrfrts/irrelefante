require "jekyll-url-metadata"
require "date"

module URLMetadataCachePatch
  def metadata(input)
    return if !is_input_valid(input) || !is_config_valid()

    site = @context.registers[:site]
    store = (site.data["url_metadata"] ||= {})
    return store[input] if store.key?(input)
    return nil unless fetch_enabled?(site)

    failures = (site.data["url_metadata_failures"] ||= {})
    failure = failures[input]
    return nil if failure && !retry_due?(failure, site)

    result = generate_hashmap(input)

    if result
      store[input] = result
      failures.delete(input)
    else
      failures[input] = {
        "last_attempt" => Date.today.to_s,
        "attempts" => failure ? failure["attempts"].to_i + 1 : 1,
      }
    end

    result
  end

  private

  def retry_due?(failure, site)
    retry_after_days = site.config.dig("url_metadata", "retry_after_days") || 1
    (Date.today - Date.parse(failure["last_attempt"])).to_i >= retry_after_days
  rescue ArgumentError, TypeError
    true
  end

  def fetch_enabled?(site)
    site.config.dig("url_metadata", "fetch") != false
  end
end

Jekyll::URLMetadata.prepend(URLMetadataCachePatch)

# The cache is written by `rake metadata` only, never by a plain build or
# serve, so a build cannot feed its own file watcher.
module URLMetadataCache
  # Fields `_includes/link-preview.html` reads. Whatever else a page head
  # advertises is dropped before the cache is persisted.
  FIELDS = [
    "title",
    "canonical",
    "og:title",
    "og:url",
    "og:image",
    "og:site_name",
    "article:author",
    "article:published_time",
    "author",
    "icon",
    "shortcut icon",
    "apple-touch-icon",
  ].freeze

  FILE_NAMES = {
    "url_metadata"          => "url_metadata.yml",
    "url_metadata_failures" => "url_metadata_failures.yml",
  }.freeze

  def self.dump(site)
    data_dir = site.in_source_dir("_data")
    FileUtils.mkdir_p(data_dir)

    FILE_NAMES.each do |key, filename|
      next unless site.data.key?(key)

      payload = site.data[key]
      payload = slim(payload) if key == "url_metadata"
      write(File.join(data_dir, filename), payload)
    end
  end

  def self.slim(store)
    store.sort.to_h do |url, fields|
      [url, fields.is_a?(Hash) ? fields.slice(*FIELDS) : fields]
    end
  end

  def self.write(path, payload)
    yaml = YAML.dump(payload.sort.to_h, line_width: -1)
    existing = File.exist?(path) ? File.read(path).gsub("\r\n", "\n") : nil
    return if existing == yaml

    File.write(path, yaml)
  end
end

Jekyll::Hooks.register :site, :post_write do |site|
  next unless site.config.dig("url_metadata", "persist")

  URLMetadataCache.dump(site)
end
