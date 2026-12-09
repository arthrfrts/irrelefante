require "jekyll-webmention_io"

# The syndication ledger stores the whole Bridgy/Mastodon response for every
# target, but only the fields named in `response_mapping` are ever read back
# (plus the id/url identifiers). Everything else is dropped before the cache
# is written: `QueueWebmentions#process_syndication` resolves `page.syndication`
# from the mapped fields, and a Hash response alone means "already sent".
module WebmentionOutgoingTrim
  ALWAYS_KEPT = %w(id url).freeze

  def cache_webmentions(which, webmentions)
    return super if which.to_s != "outgoing"

    super(which, WebmentionOutgoingTrim.trim(webmentions, config))
  end

  def self.trim(webmentions, config)
    keep = mapped_fields(config)

    webmentions.to_h do |source, targets|
      next [source, targets] unless targets.is_a?(Hash)

      [source, targets.to_h do |target, response|
        next [target, response] unless response.is_a?(Hash)

        [target, response.slice(*keep)]
      end]
    end
  end

  def self.mapped_fields(config)
    fields = ALWAYS_KEPT.dup
    syndication = (config || {}).fetch("syndication", {})

    syndication.each_value do |target|
      next unless target.is_a?(Hash)

      (target["response_mapping"] || {}).each_value do |pattern|
        name = pattern.to_s[/\A\$\.([^.\[\]]+)/, 1]
        fields << name if name
      end
    end

    fields.uniq
  end
end

Jekyll::WebmentionIO.singleton_class.prepend(WebmentionOutgoingTrim)
