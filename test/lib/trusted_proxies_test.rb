require "test_helper"

class TrustedProxiesTest < ActiveSupport::TestCase
  test "a device on the home network cannot pick its own address" do
    # Thruster passes the client's header on and adds the address the request really came from.
    assert_equal "192.168.1.50", remote_ip(forwarded_for: "203.0.113.7, 192.168.1.50")
  end

  test "a proxy on a Docker network passes on the visitor's address" do
    assert_equal "203.0.113.7", remote_ip(forwarded_for: "203.0.113.7, 172.18.0.5")
  end

  test "TRUSTED_PROXIES adds a proxy on another machine" do
    assert_equal "192.168.1.10", remote_ip(forwarded_for: "203.0.113.7, 192.168.1.10")
    assert_equal "203.0.113.7", remote_ip(forwarded_for: "203.0.113.7, 192.168.1.10", env: { "TRUSTED_PROXIES" => " 192.168.1.10 , 10.0.0.0/8" })
  end

  test "a value it does not understand is refused, naming the setting" do
    error = assert_raises(TrustedProxies::InvalidValue) { TrustedProxies.fetch({ "TRUSTED_PROXIES" => "my-proxy" }) }

    assert_match "TRUSTED_PROXIES", error.message
  end

  private
    # The address Rails' RemoteIp middleware works out for a request that reached Thruster, inside
    # the container, with this X-Forwarded-For header.
    def remote_ip(forwarded_for:, env: {})
      request_env = Rack::MockRequest.env_for("/", "REMOTE_ADDR" => "127.0.0.1", "HTTP_X_FORWARDED_FOR" => forwarded_for)
      ActionDispatch::RemoteIp.new(->(e) { [ 200, {}, [ ActionDispatch::Request.new(e).remote_ip ] ] }, true, TrustedProxies.fetch(env))
        .call(request_env).last.first
    end
end
