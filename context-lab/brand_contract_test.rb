require "minitest/autorun"
require_relative "brand_contract"

class BrandContractTest < Minitest::Test
  IMAGE = "https://media.brand.dev/85492c61-8e41-4f40-b64c-ea3c65fe9d7a.png"
  def setup
    @calls = []
    @subject = BrandContract.new(public_domain: ->(domain) { domain == "linear.app" })
  end

  def profile(url = IMAGE)
    { partial: false, brand: { domain: "linear.app", icon: { light: { url: url } } } }
  end

  def lookup(response = profile.to_json, status: 200, **args)
    params = { domain: "LINEAR.APP", confirmed: true, eligible: true, key_configured: true }
    @subject.lookup(**params.merge(args)) do |payload|
      @calls << JSON.parse(payload)
      [status, response]
    end
  end

  def test_request_contains_only_domain_and_lookup_type
    assert_equal IMAGE, lookup
    assert_equal [{ "domain" => "linear.app", "type" => "by_domain" }], @calls
  end

  def test_skip_lookup_if_missing_consent_access_or_key
    [:confirmed, :eligible, :key_configured].each do |field|
      [false, nil, "false", 1].each { |flag| assert_nil lookup(**{ field => flag }) }
    end
    assert_empty @calls
  end

  def test_private_or_invalid_domains_never_leave_the_app
    [nil, 5, "localhost", "bank.internal", "host.local", "10.0.0.2", "linear.app.",
     "https://linear.app", "linear.app/path", "linear.app?account=123", "linear.app#frag",
     "p@linear.app", "linear.app:443", "linear.app\n", "linéar.app", "a" * 64 + ".app",
     "unknown.example", "foo..com", "-foo.com", "foo-.com"].each do |domain|
      assert_nil lookup(domain: domain)
    end
    assert_empty @calls
  end

  def test_errors_and_redirects_are_not_accepted
    [201, 301, 302, 401, 403, 404, 429, 500, 503].each { |status| assert_nil lookup(status: status) }
  end

  def test_unusable_response
    [nil, "", "{", "[]", "null", "0", "{}",
     " " * BrandContract::MAX_BYTES + profile.to_json, profile.merge(partial: true).to_json,
     profile.merge(brand: []).to_json, profile.merge(brand: { domain: "other.app", icon: profile[:brand][:icon] }).to_json,
     profile(nil).to_json, profile(1).to_json, profile({}).to_json].each { |body| assert_nil lookup(body) }
  end

  def test_untrusted_or_unsuitable_images_are_discarded
    [IMAGE.sub("https", "http"), IMAGE.sub(".dev", ".dev.example"), IMAGE.sub(".png", ".svg"),
     IMAGE + "?token=secret", IMAGE + "#url", IMAGE + "\n", "data:image/png;base64,AAA",
     "http://localhost", "https://media.brand.dev/../logo.png"].each { |image| assert_nil lookup(profile(image).to_json) }
  end

  def test_dark_icon_if_light_is_absent
    data = profile
    data[:brand][:icon][:dark] = data[:brand][:icon].delete(:light)
    assert_equal IMAGE, lookup(data.to_json)
  end
end
