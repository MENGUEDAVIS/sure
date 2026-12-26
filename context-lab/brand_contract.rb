# Frozen local experiment for Sure. No network or Rails dependency.
require "json"

class BrandContract
  MAX_BYTES = 512 * 1024
  HOST_LABEL = /\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z/
  IMAGE = %r{\Ahttps://media\.brand\.dev/[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}\.(?:png|jpg|jpeg|webp)\z}i

  # Require an explicit public-domain policy. Syntactic validity alone is insufficient.
  def initialize(public_domain:)
    @public_domain = public_domain
  end

  def lookup(domain:, confirmed:, eligible:, key_configured:)
    return unless confirmed == true && eligible == true && key_configured == true
    return unless domain.is_a?(String) && domain.ascii_only? && domain.bytesize.between?(4, 253)

    domain = domain.downcase
    labels = domain.split(".", -1)
    return unless labels.size >= 2 && labels.all? { |label| HOST_LABEL.match?(label) }
    return unless /\A[a-z]{2,63}\z/.match?(labels.last) && @public_domain.call(domain)

    status, response = yield JSON.generate(type: "by_domain", domain: domain)
    return unless status == 200 && response.is_a?(String) && response.bytesize <= MAX_BYTES

    data = JSON.parse(response, max_nesting: 32)
    return unless data.is_a?(Hash) && data["partial"] == false

    brand = data["brand"]
    return unless brand.is_a?(Hash) && brand["domain"] == domain && brand["icon"].is_a?(Hash)

    %w[light dark].each do |mode|
      image = brand["icon"][mode]
      next unless image.is_a?(Hash)
      url = image["url"]
      return url if url.is_a?(String) && url.ascii_only? && IMAGE.match?(url)
    end
    nil
  rescue JSON::ParserError, EncodingError
    nil
  end
end
