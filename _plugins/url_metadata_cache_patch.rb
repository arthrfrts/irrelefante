require "jekyll-url-metadata"
require "date"

module URLMetadataCachePatch
  def metadata(input)
    return if !is_input_valid(input) || !is_config_valid()

    site = @context.registers[:site]
    store = (site.data["url_metadata"] ||= {})
    return store[input] if store.key?(input)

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
end

Jekyll::URLMetadata.prepend(URLMetadataCachePatch)

Jekyll::Hooks.register :site, :post_write do |site|
  data_dir = site.in_source_dir("_data")
  FileUtils.mkdir_p(data_dir)

  {
    "url_metadata"          => "url_metadata.yml",
    "url_metadata_failures" => "url_metadata_failures.yml",
  }.each do |key, filename|
    next unless site.data.key?(key)

    path = File.join(data_dir, filename)
    yaml = site.data[key].to_yaml
    existing = File.exist?(path) ? File.read(path).gsub("\r\n", "\n") : nil
    next if existing == yaml

    File.write(path, yaml)
  end
end
