require "test_helper"

class EnvFlagTest < ActiveSupport::TestCase
  test "reads the usual spellings of on and off, whatever their case or spacing" do
    %w[ true TRUE True 1 yes on ].push(" true ").each do |value|
      assert_equal true, flag(value, default: false), "#{value.inspect} should be on"
    end

    %w[ false FALSE False 0 no No off OFF ].push(" false\n").each do |value|
      assert_equal false, flag(value, default: true), "#{value.inspect} should be off"
    end
  end

  test "an unset or empty variable gives the default" do
    assert_equal true, EnvFlag.fetch("ALLOW_SIGNUPS", default: true, env: {})
    assert_equal true, flag("", default: true)
    assert_equal false, flag("  ", default: false)
  end

  test "a value it does not understand is refused, not guessed" do
    error = assert_raises(EnvFlag::InvalidValue) { flag("disabled", default: true) }

    assert_match(/ALLOW_SIGNUPS="disabled"/, error.message)
  end

  private
    def flag(value, default:)
      EnvFlag.fetch("ALLOW_SIGNUPS", default: default, env: { "ALLOW_SIGNUPS" => value })
    end
end
